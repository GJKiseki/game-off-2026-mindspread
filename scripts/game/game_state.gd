@tool
class_name GameState
extends RefCounted

enum Result {
	NONE,
	VICTORY,
	DEFEAT,
}

var rules_data: GameRulesData
var turn_number: int = 0
var current_phase: int = TurnManager.Phase.DRAW
var result: Result = Result.NONE
var wisdom: int = 0
var strength: int = 0
var ritual_progress: int = 0
var investigation_progress: int = 0
var last_investigation_breakdown: Dictionary = {}
var draw_pile: Array[PlayerCardInstance] = []
var hand: Array[PlayerCardInstance] = []
var played_cards: Array[PlayerCardInstance] = []
var discard_pile: Array[PlayerCardInstance] = []
var removed_cards: Array[PlayerCardInstance] = []
var _selection: Dictionary = {}
var _selection_id: int = 0
var _resolution_queue: Array[Callable] = []
var investigation := InvestigatorState.new()
var market := MarketState.new()
var _investigator_draw_turn: int = -1
var last_purchase: Dictionary = {}
var debug_log_enabled: bool = false


func log_event(message: String) -> void:
	if debug_log_enabled:
		print("[对局 第%d回合] %s" % [turn_number, message])


func log_resource_change(resource_name: String, before: int, after: int) -> void:
	if before != after:
		log_event("%s：%d → %d（%+d）" % [resource_name, before, after, after - before])


func log_card_name(name_key: StringName, card_id: StringName = &"") -> String:
	if name_key != &"":
		var translated := TranslationServer.translate(name_key)
		if translated != name_key or card_id == &"":
			return String(translated)
	return String(card_id) if card_id != &"" else "未命名卡牌"


func begin(new_rules_data: GameRulesData = null) -> void:
	rules_data = new_rules_data
	turn_number = 1
	current_phase = TurnManager.Phase.DRAW
	result = Result.NONE
	wisdom = 0
	strength = 0
	ritual_progress = 0
	investigation_progress = 0
	last_investigation_breakdown.clear()
	last_purchase.clear()
	draw_pile.clear()
	hand.clear()
	played_cards.clear()
	discard_pile.clear()
	removed_cards.clear()
	_selection.clear()
	_resolution_queue.clear()
	_investigator_draw_turn = -1
	investigation.begin(rules_data.investigation_deck if rules_data != null else null)
	market.begin(rules_data.market_slot_count if rules_data != null else 0, rules_data.market_pool if rules_data != null else null)
	if rules_data != null:
		wisdom = rules_data.initial_wisdom
		strength = rules_data.initial_strength
		_build_player_deck()


func draw_investigator_cards_for_turn(resolver: EffectResolver = null) -> bool:
	if is_finished() or has_pending_selection() or _investigator_draw_turn == turn_number:
		return false
	if resolver == null:
		resolver = EffectResolver.new()
	_investigator_draw_turn = turn_number
	investigation.reveal_and_resolve(self, resolver)
	return true


func draw_cards(requested_count: int) -> int:
	if is_finished() or has_pending_selection() or requested_count <= 0:
		return 0

	var drawn_count: int = 0
	while drawn_count < requested_count:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			_reshuffle_discard_into_draw_pile()
		hand.append(draw_pile.pop_back())
		drawn_count += 1
	log_event("玩家抽牌 %d/%d 张，手牌 %d 张，抽牌堆剩余 %d 张。" % [
		drawn_count, requested_count, hand.size(), draw_pile.size()
	])
	return drawn_count


func play_card(card_instance: PlayerCardInstance) -> bool:
	if is_finished() or has_pending_selection():
		return false
	var card_index: int = hand.find(card_instance)
	if card_index < 0:
		return false
	played_cards.append(hand.pop_at(card_index))
	if card_instance.card_data != null:
		log_event("玩家打出「%s」。" % log_card_name(card_instance.card_data.name_key, card_instance.card_data.card_id))
	return true


func discard_hand_and_played_cards() -> int:
	if is_finished() or has_pending_selection():
		return 0
	var discarded_count: int = hand.size() + played_cards.size()
	discard_pile.append_array(hand)
	discard_pile.append_array(played_cards)
	hand.clear()
	played_cards.clear()
	log_event("回合弃牌：将手牌和已打出牌共 %d 张移入玩家弃牌堆；弃牌堆共 %d 张。" % [
		discarded_count, discard_pile.size()
	])
	return discarded_count


func clear_turn_resources() -> void:
	if is_finished() or has_pending_selection():
		return
	log_resource_change("回合末清空智慧", wisdom, 0)
	log_resource_change("回合末清空力量", strength, 0)
	wisdom = 0
	strength = 0


func buy_market_card(index: int, expected_card: PlayerCardInstance) -> bool:
	if index < 0 or index >= market.slots.size() or expected_card == null:
		return false
	# 同时校验槽位和卡牌实例，拒绝旧界面发来的重复购买请求。
	if market.slots[index] != expected_card:
		return false
	var quote := get_market_quote(index)
	if not quote["can_buy"]:
		return false
	var actual_cost: int = quote["price"]
	var definition: PlayerCardData = expected_card.card_data
	var wisdom_before: int = wisdom
	wisdom -= actual_cost
	discard_pile.append(expected_card)
	market.slots[index] = null
	market.refill(index)
	last_purchase = {
		"name_key": definition.name_key,
		"wisdom_before": wisdom_before,
		"cost": actual_cost,
		"wisdom_after_payment": wisdom,
	}
	if debug_log_enabled:
		log_event("购买市场第 %d 槽「%s」，支付 %d 智慧（基础价 %d，加价 %d），卡牌进入玩家弃牌堆。" % [
			index + 1, log_card_name(definition.name_key, definition.card_id), actual_cost, quote["base"], quote["surcharge"]
		])
		log_resource_change("智慧", wisdom_before, wisdom)
		var next_card: PlayerCardInstance = market.slots[index]
		if next_card == null:
			log_event("市场第 %d 槽无可补商品。" % (index + 1))
		else:
			log_event("市场第 %d 槽补入「%s」。" % [index + 1, log_card_name(next_card.card_data.name_key, next_card.card_data.card_id)])
	add_ritual_progress(definition.ritual_progress_on_purchase)
	return true


func get_market_quote(index: int) -> Dictionary:
	var surcharge: int = 0
	var source_name_key: StringName = &""
	for investigator in investigation.active_investigators:
		var source: AssistantData = investigator.card_data
		if investigator.defeated or source == null or source.market_surcharge_slot != index + 1:
			continue
		# 同槽来源不叠加。相同金额保留先入场的来源。
		if source.market_surcharge > surcharge:
			surcharge = source.market_surcharge
			source_name_key = source.name_key
	var offer: PlayerCardInstance = market.slots[index]
	var definition: PlayerCardData = offer.card_data if offer != null else null
	var base: int = definition.wisdom_cost if definition != null else 0
	var price: int = base + surcharge
	var can_buy: bool = (
		definition != null and base >= 0 and definition.ritual_progress_on_purchase >= 0
		and not is_finished() and not has_pending_selection()
		and current_phase == TurnManager.Phase.PLAYER_ACTION and wisdom >= price
	)
	return {"base": base, "price": price, "surcharge": surcharge, "source_name_key": source_name_key, "can_buy": can_buy}


func _market_snapshot() -> Dictionary:
	var snapshot := market.make_snapshot()
	var quotes: Array[Dictionary] = []
	for index in range(market.slots.size()):
		quotes.append(get_market_quote(index))
	snapshot["quotes"] = quotes
	return snapshot


func add_ritual_progress(amount: int) -> bool:
	if is_finished() or has_pending_selection() or amount < 0:
		return false
	var before := ritual_progress
	ritual_progress += amount
	log_resource_change("仪式进度", before, ritual_progress)
	if rules_data != null and rules_data.ritual_victory_target > 0 and ritual_progress >= rules_data.ritual_victory_target:
		finish(Result.VICTORY)
	return true


func has_pending_selection() -> bool:
	return not _selection.is_empty()


func request_card_selection(effect: EffectData) -> bool:
	if is_finished() or has_pending_selection() or effect.amount < 0:
		return false
	var source := EffectData.SelectionSource.HAND
	if effect.effect_type == EffectData.EffectType.FORCE_REMOVE_FROM_DISCARD:
		source = EffectData.SelectionSource.DISCARD
	if effect.selection_source != EffectData.SelectionSource.DEFAULT and effect.selection_source != source:
		push_warning("强制选牌效果的来源区域与效果类型不匹配。")
		return false
	var candidates: Array[PlayerCardInstance] = hand if source == EffectData.SelectionSource.HAND else discard_pile
	var required: int = mini(effect.amount, candidates.size())
	var selection_action := "弃置手牌" if source == EffectData.SelectionSource.HAND else "永久移出弃牌堆的牌"
	if required == 0:
		log_event("跳过选牌（%s）：本次无需选择卡牌。" % selection_action)
		return true
	log_event("等待玩家选择 %d 张卡（%s）。" % [required, selection_action])
	_selection_id += 1
	_selection = {"id": _selection_id, "source": source, "required": required, "candidates": candidates.duplicate()}
	return true


func queue_resolution(continuation: Callable) -> void:
	_resolution_queue.append(continuation)


func confirm_card_selection(id: int, cards: Array[PlayerCardInstance]) -> bool:
	if is_finished() or not has_pending_selection() or _selection["id"] != id or cards.size() != _selection["required"]:
		return false
	var from_hand: bool = _selection["source"] == EffectData.SelectionSource.HAND
	var source: Array[PlayerCardInstance] = hand if from_hand else discard_pile
	var seen := {}
	for card in cards:
		if seen.has(card) or not _selection["candidates"].has(card) or not source.has(card):
			return false
		seen[card] = true
	for card in cards:
		source.erase(card)
		if from_hand:
			discard_pile.append(card)
		else:
			removed_cards.append(card)
	if debug_log_enabled:
		var names := PackedStringArray()
		for card in cards:
			if card.card_data != null:
				names.append(log_card_name(card.card_data.name_key, card.card_data.card_id))
		var destination := "进入玩家弃牌堆" if from_hand else "永久移出本局"
		log_event("确认选择 %d 张：%s，%s。" % [cards.size(), "、".join(names), destination])
	_selection.clear()
	# 内层结算若再次暂停，新登记的续接优先于尚未运行的外层续接。
	var remaining := _resolution_queue
	_resolution_queue = []
	while not remaining.is_empty() and not is_finished() and not has_pending_selection():
		var continuation: Callable = remaining.pop_front()
		continuation.call(self)
	if not is_finished():
		_resolution_queue.append_array(remaining)
	return true


func increase_investigation_at_discard() -> void:
	if is_finished() or has_pending_selection() or current_phase != TurnManager.Phase.DISCARD or rules_data == null:
		return
	var base: int = maxi(rules_data.investigation_progress_per_round, 0)
	var total: int = base
	var sources: Array[Dictionary] = []
	for investigator in investigation.active_investigators:
		var amount: int = investigator.card_data.investigation_pressure_per_round
		if investigator.defeated or amount <= 0:
			continue
		total += amount
		sources.append({"name_key": investigator.card_data.name_key, "amount": amount})
	last_investigation_breakdown = {"base": base, "sources": sources, "total": total}
	if debug_log_enabled:
		var details := PackedStringArray(["基础 +%d" % base])
		for source in sources:
			details.append("%s +%d" % [log_card_name(source["name_key"]), source["amount"]])
		log_event("回合末调查增加 %d（%s）。" % [total, "、".join(details)])
	change_investigation_progress(total)


func change_investigation_progress(amount: int) -> bool:
	if is_finished() or has_pending_selection():
		return false
	var before := investigation_progress
	investigation_progress = maxi(investigation_progress + amount, 0)
	log_resource_change("调查进度", before, investigation_progress)
	if amount != 0 and before == investigation_progress:
		log_event("调查进度已达下限，保持 %d。" % investigation_progress)
	if rules_data != null and rules_data.investigation_limit > 0 and investigation_progress >= rules_data.investigation_limit:
		finish(Result.DEFEAT)
	return true


func defeat_investigator(target: AssistantInstance) -> bool:
	if is_finished() or has_pending_selection() or current_phase != TurnManager.Phase.PLAYER_ACTION or target == null:
		return false
	if target.defeated or target.card_data == null or not investigation.active_investigators.has(target):
		return false
	var cost: int = target.card_data.defeat_strength_cost
	if cost < 0 or strength < cost:
		return false
	# 像购买一样一次付清标价，剩余力量保留；没有部分付款或累积伤害。
	var strength_before := strength
	strength -= cost
	log_event("支付 %d 力量击败「%s」，调查员移出本局并停止留场效果。" % [
		cost, log_card_name(target.card_data.name_key, target.card_data.card_id)
	])
	log_resource_change("力量", strength_before, strength)
	target.defeated = true
	# 调查员移出本局。调查弃牌堆只回收行动卡。
	investigation.active_investigators.erase(target)
	return true


func finish(final_result: Result) -> bool:
	if result != Result.NONE or final_result == Result.NONE:
		return false
	result = final_result
	log_event("对局结束：%s。仪式 %d，调查 %d。" % ["仪式胜利" if result == Result.VICTORY else "调查失败", ritual_progress, investigation_progress])
	_selection.clear()
	_resolution_queue.clear()
	return true


func is_finished() -> bool:
	return result != Result.NONE


func make_snapshot() -> Dictionary:
	return {
		"turn_number": turn_number,
		"current_phase": current_phase,
		"result": result,
		"is_game_over": is_finished(),
		"wisdom": wisdom,
		"strength": strength,
		"market": _market_snapshot(),
		"ritual_progress": ritual_progress,
		"investigation": investigation.make_snapshot(),
		"investigation_progress": investigation_progress,
		"last_investigation_breakdown": last_investigation_breakdown.duplicate(true),
		"ritual_victory_target": rules_data.ritual_victory_target if rules_data != null else 0,
		"investigation_limit": rules_data.investigation_limit if rules_data != null else 0,
		"last_purchase": last_purchase.duplicate(true),
		"draw_pile_count": draw_pile.size(),
		"hand": hand.duplicate(),
		"played_cards": played_cards.duplicate(),
		"discard_pile_count": discard_pile.size(),
		"removed_card_count": removed_cards.size(),
		"pending_selection": _selection.duplicate(true),
	}


func _build_player_deck() -> void:
	if rules_data == null:
		return
	for entry in rules_data.initial_player_deck:
		if entry == null or entry.card_data == null:
			push_warning("玩家初始牌组包含空卡牌定义，已跳过该条目。")
			continue
		if entry.quantity <= 0:
			continue
		for _copy_index in range(entry.quantity):
			draw_pile.append(PlayerCardInstance.new(entry.card_data))
	draw_pile.shuffle()


func _reshuffle_discard_into_draw_pile() -> void:
	log_event("洗回玩家弃牌堆的 %d 张牌。" % discard_pile.size())
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	draw_pile.shuffle()
