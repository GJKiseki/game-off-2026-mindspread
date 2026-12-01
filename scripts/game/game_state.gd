@tool
class_name GameState
extends RefCounted

signal cards_drawn(cards: Array[PlayerCardInstance])
signal card_sacrificed(card: PlayerCardInstance, from_discard: bool)
signal market_card_bought(index: int, card: PlayerCardInstance)
signal purchase_ritual_gained(card: PlayerCardInstance)
signal ritual_progress_gained
signal investigation_progress_gained
signal player_resource_gained(resource: EffectData.EffectType)
signal investigator_cards_added(slot: int, amount: int, into_deck: bool)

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
var animate_investigation_progress := false
var pending_investigation_gain := 0
var investigation_gain_slot := -1 # -1 为行动卡槽，0 和 1 为调查员槽。
var last_investigation_breakdown: Dictionary = {}
var draw_pile: Array[PlayerCardInstance] = []
var hand: Array[PlayerCardInstance] = []
var played_cards: Array[PlayerCardInstance] = []
var discard_pile: Array[PlayerCardInstance] = []
var removed_cards: Array[PlayerCardInstance] = []
var ocean_plays_this_turn := 0
var _event_turns: Dictionary = {}
var _selection: Dictionary = {}
var _selection_id: int = 0
var _resolution_queue: Array[Callable] = []
var _selection_resolver := EffectResolver.new()
var investigation := InvestigatorState.new()
var market := MarketState.new()
var _investigator_draw_turn: int = -1
var last_purchase: Dictionary = {}
var _purchase_card_in_resolution: PlayerCardInstance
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


func begin(new_rules_data: GameRulesData = null, tutorial: bool = false) -> void:
	rules_data = new_rules_data
	turn_number = 1
	current_phase = TurnManager.Phase.DRAW
	result = Result.NONE
	wisdom = 0
	strength = 0
	ritual_progress = 0
	investigation_progress = 0
	pending_investigation_gain = 0
	investigation_gain_slot = -1
	last_investigation_breakdown.clear()
	last_purchase.clear()
	_purchase_card_in_resolution = null
	draw_pile.clear()
	hand.clear()
	played_cards.clear()
	ocean_plays_this_turn = 0
	_event_turns.clear()
	discard_pile.clear()
	removed_cards.clear()
	_selection.clear()
	_resolution_queue.clear()
	_investigator_draw_turn = -1
	if rules_data != null:
		investigation.begin(rules_data.action_deck, rules_data.investigator_deck, rules_data.investigation_deck)
	else:
		investigation.begin(null)
	market.begin(rules_data.market_slot_count if rules_data != null else 0, rules_data.market_pool if rules_data != null else null, tutorial)
	if rules_data != null:
		wisdom = rules_data.initial_wisdom
		strength = rules_data.initial_strength
		_build_player_deck(tutorial)


func draw_investigator_cards_for_turn(resolver: EffectResolver = null) -> bool:
	if is_finished() or has_pending_selection() or _investigator_draw_turn == turn_number:
		return false
	if resolver == null:
		resolver = _selection_resolver
	_investigator_draw_turn = turn_number
	investigation.reveal_and_resolve(self, resolver)
	return true


func draw_cards(requested_count: int) -> int:
	if is_finished() or has_pending_selection() or requested_count <= 0:
		return 0

	var drawn: Array[PlayerCardInstance] = []
	while drawn.size() < requested_count:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			_reshuffle_discard_into_draw_pile()
		var card: PlayerCardInstance = draw_pile.pop_back()
		hand.append(card)
		drawn.append(card)
	log_event("玩家抽牌 %d/%d 张，手牌 %d 张，抽牌堆剩余 %d 张。" % [
		drawn.size(), requested_count, hand.size(), draw_pile.size()
	])
	if not drawn.is_empty():
		cards_drawn.emit(drawn)
	return drawn.size()


func play_card(card_instance: PlayerCardInstance) -> bool:
	if is_finished() or has_pending_selection():
		return false
	var card_index: int = hand.find(card_instance)
	if card_index < 0:
		return false
	played_cards.append(hand.pop_at(card_index))
	card_instance.played_turn = turn_number
	if card_instance.card_data != null and card_instance.card_data.faction == PlayerCardData.Faction.OCEAN:
		ocean_plays_this_turn += 1
	if card_instance.card_data != null:
		log_event("玩家打出「%s」。" % log_card_name(card_instance.card_data.name_key, card_instance.card_data.card_id))
	return true


func discard_hand_and_played_cards() -> int:
	if is_finished() or has_pending_selection():
		return 0
	var discarded_count := hand.size()
	discard_pile.append_array(hand)
	hand.clear()
	var remaining_knowledge := knowledge_cards()
	for card in played_cards:
		if not remaining_knowledge.has(card):
			discard_pile.append(card)
			discarded_count += 1
	played_cards.assign(remaining_knowledge)
	ocean_plays_this_turn = 0
	log_event("回合弃牌：%d 张进入弃牌堆，%d 张知识留场。" % [discarded_count, remaining_knowledge.size()])
	return discarded_count


func knowledge_cards() -> Array[PlayerCardInstance]:
	var cards: Array[PlayerCardInstance] = []
	for card in played_cards:
		if card.card_data != null and card.card_data.is_knowledge:
			cards.append(card)
	return cards


func claim_turn_event(event: KnowledgeTriggerData.Event) -> bool:
	if _event_turns.get(event, -1) == turn_number:
		return false
	_event_turns[event] = turn_number
	return true


func clear_turn_resources() -> void:
	if is_finished() or has_pending_selection():
		return
	log_resource_change("回合末清空智慧", wisdom, 0)
	log_resource_change("回合末清空力量", strength, 0)
	wisdom = 0
	strength = 0


func buy_market_card(index: int, expected_card: PlayerCardInstance, resolver: EffectResolver = null) -> bool:
	if expected_card == null:
		return false
	# 同时校验槽位和卡牌实例，拒绝旧界面发来的重复购买请求。
	if market.get_offer(index) != expected_card:
		return false
	var quote := get_market_quote(index)
	if not quote["can_buy"]:
		return false
	var actual_cost: int = quote["price"]
	var definition: PlayerCardData = expected_card.card_data
	var wisdom_before: int = wisdom
	wisdom -= actual_cost
	discard_pile.append(expected_card)
	market.replace_offer(index)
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
		var next_card := market.get_offer(index)
		if next_card == null:
			log_event("市场第 %d 槽无可补商品。" % (index + 1))
		else:
			log_event("市场第 %d 槽补入「%s」。" % [index + 1, log_card_name(next_card.card_data.name_key, next_card.card_data.card_id)])
	if resolver == null:
		resolver = _selection_resolver
	_purchase_card_in_resolution = expected_card
	market_card_bought.emit(index, expected_card)
	resolver.resolve_purchase(definition, self)
	after_selection(_clear_purchase_card)
	return true


func _clear_purchase_card(_state: GameState) -> void:
	_purchase_card_in_resolution = null


func get_market_quote(index: int) -> Dictionary:
	var highest_surcharge := 0
	var highest_source: StringName = &""
	var stacked_surcharge := 0
	var source_keys: Array[StringName] = []
	for investigator in investigation.active_investigators:
		var source: AssistantData = investigator.card_data
		if investigator.defeated or source == null or not source.surcharges_slot(index, market.slots.size(), investigator.slot_index):
			continue
		if source.market_surcharge_stacks and source.market_surcharge > 0:
			stacked_surcharge += source.market_surcharge
			if source.name_key != &"":
				source_keys.append(source.name_key)
		elif source.market_surcharge > highest_surcharge:
			highest_surcharge = source.market_surcharge
			highest_source = source.name_key
	if highest_source != &"":
		source_keys.push_front(highest_source)
	if market.turn_surcharge > 0 and market.turn_surcharge_name_key != &"":
		source_keys.append(market.turn_surcharge_name_key)
	var source_name_key: StringName = source_keys[0] if not source_keys.is_empty() else &""
	var surcharge := highest_surcharge + stacked_surcharge + market.turn_surcharge
	var offer := market.get_offer(index)
	var definition: PlayerCardData = offer.card_data if offer != null else null
	var base: int = definition.wisdom_cost if definition != null else 0
	var price: int = base + surcharge
	var can_buy: bool = (
		definition != null and base >= 0 and definition.ritual_progress_on_purchase >= 0
		and not is_finished() and not has_pending_selection()
		and current_phase == TurnManager.Phase.PLAYER_ACTION and wisdom >= price
		and _can_pay_purchase_effects(definition)
	)
	return {"base": base, "price": price, "surcharge": surcharge, "source_name_key": source_name_key, "source_name_keys": source_keys, "can_buy": can_buy}


func add_player_cards(definition: PlayerCardData, amount: int, into_deck: bool) -> bool:
	if definition == null:
		push_warning("加入玩家卡牌的效果缺少卡牌定义。")
		return false
	if amount <= 0:
		return true
	for _index in range(amount):
		var copy := PlayerCardInstance.new(definition)
		if into_deck:
			draw_pile.insert(randi_range(0, draw_pile.size()), copy)
		else:
			discard_pile.append(copy)
	log_event("将 %d 张「%s」加入玩家%s。" % [
		amount, log_card_name(definition.name_key, definition.card_id), "抽牌堆" if into_deck else "弃牌堆"
	])
	if current_phase == TurnManager.Phase.DISCARD and investigation_gain_slot >= 0:
		investigator_cards_added.emit(investigation_gain_slot, amount, into_deck)
	return true


func sacrifice_played_card(card: PlayerCardInstance) -> void:
	played_cards.erase(card)
	removed_cards.append(card)
	log_event("献祭「%s」并将其移出本局。" % log_card_name(card.card_data.name_key, card.card_data.card_id))


func _can_pay_purchase_effects(definition: PlayerCardData) -> bool:
	var required_sacrifices := 0
	for effect in definition.purchase_effects:
		if effect != null and effect.effect_type == EffectData.EffectType.SACRIFICE_HAND and not effect.optional_selection:
			required_sacrifices += maxi(effect.amount, 0)
	return hand.size() + discard_pile.size() >= required_sacrifices


func _market_snapshot() -> Dictionary:
	var snapshot := market.make_snapshot()
	var quotes: Array[Dictionary] = []
	for index in range(market.slots.size()):
		quotes.append(get_market_quote(index))
	snapshot["quotes"] = quotes
	var repeatable_quotes: Array[Dictionary] = []
	for index in range(market.repeatable_slots.size()):
		repeatable_quotes.append(get_market_quote(market.slots.size() + index))
	snapshot["repeatable_quotes"] = repeatable_quotes
	return snapshot


func add_ritual_progress(amount: int) -> bool:
	if is_finished() or has_pending_selection() or amount < 0:
		return false
	var before := ritual_progress
	ritual_progress += amount
	log_resource_change("仪式进度", before, ritual_progress)
	if ritual_progress > before:
		ritual_progress_gained.emit()
		if _purchase_card_in_resolution != null:
			purchase_ritual_gained.emit(_purchase_card_in_resolution)
	if rules_data != null and rules_data.ritual_victory_target > 0 and ritual_progress >= rules_data.ritual_victory_target:
		finish(Result.VICTORY)
	return true


func has_pending_selection() -> bool:
	return not _selection.is_empty()


func request_card_selection(effect: EffectData) -> bool:
	if is_finished() or has_pending_selection() or effect.amount < 0:
		return false
	var source := EffectData.SelectionSource.HAND
	var kind := effect.effect_type
	var candidates: Array[PlayerCardInstance]
	var discard_candidates: Array[PlayerCardInstance] = []
	var options: Array[EffectData] = []
	match kind:
		EffectData.EffectType.FORCE_REMOVE_FROM_DISCARD, EffectData.EffectType.TOPDECK_KNOWLEDGE, EffectData.EffectType.TOPDECK_DISCARDED_CARD:
			source = EffectData.SelectionSource.DISCARD
			candidates.assign(discard_pile)
			if kind == EffectData.EffectType.TOPDECK_KNOWLEDGE:
				candidates = candidates.filter(func(card): return card.card_data != null and card.card_data.is_knowledge)
		EffectData.EffectType.COPY_PLAYED_CARD, EffectData.EffectType.DESTROY_KNOWLEDGE:
			source = EffectData.SelectionSource.PLAYED
			candidates = knowledge_cards() if kind == EffectData.EffectType.DESTROY_KNOWLEDGE else played_cards.filter(
				func(card): return card.card_data != null and not card.card_data.is_knowledge and not EffectResolver.copyable_effects(card).is_empty()
			)
		EffectData.EffectType.CHOOSE_EFFECTS:
			source = EffectData.SelectionSource.DEFAULT
			options = effect.choice_effects()
		EffectData.EffectType.SACRIFICE_HAND:
			source = EffectData.SelectionSource.HAND_AND_DISCARD
			candidates.assign(hand)
			discard_candidates.assign(discard_pile)
			# 必须用购买前已有的牌支付献祭；本次买到的牌不能替自己支付。
			discard_candidates.erase(_purchase_card_in_resolution)
			candidates.append_array(discard_candidates)
		_:
			candidates.assign(hand)
	var legacy_sacrifice := kind == EffectData.EffectType.SACRIFICE_HAND and effect.selection_source == EffectData.SelectionSource.HAND
	if effect.selection_source != EffectData.SelectionSource.DEFAULT and effect.selection_source != source and not legacy_sacrifice:
		push_warning("选牌效果的来源区域与效果类型不匹配。")
		return false
	var required := mini(effect.amount, candidates.size() + options.size())
	if required == 0:
		return true
	log_event("等待玩家选择 %d 项，效果类型 %s。" % [required, EffectData.EffectType.keys()[kind]])
	_selection_id += 1
	_selection = {
		"id": _selection_id, "source": source, "kind": kind, "required": required,
		"minimum": 0 if kind == EffectData.EffectType.SACRIFICE_HAND and effect.optional_selection else required,
		"candidates": candidates, "discard_candidates": discard_candidates, "options": options,
	}
	return true


func queue_resolution(continuation: Callable) -> void:
	_resolution_queue.append(continuation)


func after_selection(continuation: Callable) -> void:
	if is_finished():
		return
	if is_resolution_waiting():
		queue_resolution(continuation)
	else:
		continuation.call(self)


func confirm_card_selection(id: int, cards: Array[PlayerCardInstance], option_indices: Array[int] = []) -> bool:
	if is_finished() or not has_pending_selection() or _selection["id"] != id:
		return false
	var request := _selection
	var options: Array[EffectData] = request["options"]
	var choosing_effects := not options.is_empty()
	if (choosing_effects and not cards.is_empty()) or (not choosing_effects and not option_indices.is_empty()):
		return false
	var count := option_indices.size() if choosing_effects else cards.size()
	if count < request["minimum"] or count > request["required"]:
		return false
	var seen := {}
	for card in cards:
		if seen.has(card) or not request["candidates"].has(card):
			return false
		seen[card] = true
	for index in option_indices:
		if index < 0 or index >= options.size() or seen.has(index):
			return false
		seen[index] = true

	_selection = {}
	var remaining := _resolution_queue
	_resolution_queue = []
	var resolver := _selection_resolver
	var selected_effects: Array[EffectData] = []
	if choosing_effects:
		for index in range(options.size()):
			if seen.has(index):
				selected_effects.append(options[index])
	for card in cards:
		if request["kind"] == EffectData.EffectType.COPY_PLAYED_CARD:
			selected_effects.append_array(EffectResolver.copyable_effects(card))
		else:
			_apply_selected_card(request["kind"], card)
	resolver.resolve_effects(selected_effects, self)
	if request["kind"] == EffectData.EffectType.SACRIFICE_HAND and not cards.is_empty():
		resolver.resolve_knowledge_event(self, KnowledgeTriggerData.Event.FIRST_SACRIFICE)

	# 先结算本次选择引起的效果，再接续外层已经登记的工作。
	_resume_resolution(remaining)
	return true


func is_resolution_waiting() -> bool:
	return has_pending_selection() or pending_investigation_gain > 0


func complete_investigation_gain() -> bool:
	if pending_investigation_gain <= 0 or is_finished():
		return false
	var amount := pending_investigation_gain
	pending_investigation_gain = 0
	var remaining := _resolution_queue
	_resolution_queue = []
	_apply_investigation_progress(amount)
	_resume_resolution(remaining)
	return true


func _resume_resolution(remaining: Array[Callable]) -> void:
	while not remaining.is_empty() and not is_finished() and not is_resolution_waiting():
		var continuation: Callable = remaining.pop_front()
		continuation.call(self)
	if not is_finished():
		_resolution_queue.append_array(remaining)


func _apply_selected_card(kind: EffectData.EffectType, card: PlayerCardInstance) -> void:
	var name := log_card_name(card.card_data.name_key, card.card_data.card_id) if card.card_data != null else "未命名卡牌"
	log_event("确认选择「%s」，效果类型 %s。" % [name, EffectData.EffectType.keys()[kind]])
	match kind:
		EffectData.EffectType.FORCE_DISCARD_HAND:
			hand.erase(card)
			discard_pile.append(card)
		EffectData.EffectType.FORCE_REMOVE_FROM_DISCARD:
			discard_pile.erase(card)
			removed_cards.append(card)
		EffectData.EffectType.SACRIFICE_HAND:
			var from_discard := not hand.has(card)
			if from_discard:
				discard_pile.erase(card)
			else:
				hand.erase(card)
			removed_cards.append(card)
			card_sacrificed.emit(card, from_discard)
		EffectData.EffectType.TOPDECK_KNOWLEDGE, EffectData.EffectType.TOPDECK_DISCARDED_CARD:
			discard_pile.erase(card)
			draw_pile.append(card)
		EffectData.EffectType.DESTROY_KNOWLEDGE:
			played_cards.erase(card)
			discard_pile.append(card)


func record_round_end_pressure() -> void:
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


func change_investigation_progress(amount: int) -> bool:
	if is_finished() or is_resolution_waiting():
		return false
	if animate_investigation_progress and amount > 0 and current_phase in [TurnManager.Phase.INVESTIGATOR_ACTION, TurnManager.Phase.DISCARD]:
		pending_investigation_gain = amount
		return true
	_apply_investigation_progress(amount)
	return true


func _apply_investigation_progress(amount: int) -> void:
	var before := investigation_progress
	investigation_progress = maxi(investigation_progress + amount, 0)
	log_resource_change("调查进度", before, investigation_progress)
	if investigation_progress > before:
		investigation_progress_gained.emit()
	if amount != 0 and before == investigation_progress:
		log_event("调查进度已达下限，保持 %d。" % investigation_progress)
	if rules_data != null and rules_data.investigation_limit > 0 and investigation_progress >= rules_data.investigation_limit:
		finish(Result.DEFEAT)


func can_defeat_investigator(target: AssistantInstance) -> bool:
	if is_finished() or has_pending_selection() or current_phase != TurnManager.Phase.PLAYER_ACTION or target == null:
		return false
	var is_market_target := target == market.repeatable_investigator
	if target.defeated or target.card_data == null or (not is_market_target and not investigation.active_investigators.has(target)):
		return false
	return target.card_data.defeat_strength_cost >= 0 and strength >= target.card_data.defeat_strength_cost


func defeat_investigator(target: AssistantInstance) -> bool:
	if not can_defeat_investigator(target):
		return false
	var is_market_target := target == market.repeatable_investigator
	var cost := target.card_data.defeat_strength_cost
	# 像购买一样一次付清标价，剩余力量保留；没有部分付款或累积伤害。
	var strength_before := strength
	strength -= cost
	var target_name := log_card_name(target.card_data.name_key, target.card_data.card_id)
	log_event("支付 %d 力量击败「%s」。" % [cost, target_name])
	log_resource_change("力量", strength_before, strength)
	target.defeated = true
	if is_market_target:
		market.repeatable_investigator = AssistantInstance.new(InvestigationCardInstance.new(target.card_data))
		log_event("市场补入新的「%s」。" % target_name)
	else:
		investigation.active_investigators.erase(target)
		investigation.investigator_discard_pile.append(target.source_card)
		log_event("「%s」进入调查员弃牌堆并停止留场效果。" % target_name)
	return true


func finish(final_result: Result) -> bool:
	if result != Result.NONE or final_result == Result.NONE:
		return false
	result = final_result
	log_event("对局结束：%s。仪式 %d，调查 %d。" % ["仪式胜利" if result == Result.VICTORY else "调查失败", ritual_progress, investigation_progress])
	_selection.clear()
	_resolution_queue.clear()
	pending_investigation_gain = 0
	_purchase_card_in_resolution = null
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
		"pending_investigation_gain": pending_investigation_gain,
		"investigation_gain_slot": investigation_gain_slot,
		"last_investigation_breakdown": last_investigation_breakdown.duplicate(true),
		"ritual_victory_target": rules_data.ritual_victory_target if rules_data != null else 0,
		"investigation_limit": rules_data.investigation_limit if rules_data != null else 0,
		"last_purchase": last_purchase.duplicate(true),
		"draw_pile_count": draw_pile.size(),
		"hand": hand.duplicate(),
		"played_cards": played_cards.duplicate(),
		"discard_pile_count": discard_pile.size(),
		"removed_card_count": removed_cards.size(),
		"removed_cards": removed_cards.duplicate(),
		"pending_selection": _selection.duplicate(true),
	}


func _build_player_deck(tutorial: bool = false) -> void:
	var entries := rules_data.tutorial_opening_deck if tutorial else rules_data.initial_player_deck
	for entry in entries:
		if entry == null or entry.card_data == null:
			push_warning("玩家初始牌组包含空卡牌定义，已跳过该条目。")
			continue
		if entry.quantity <= 0:
			continue
		for _copy_index in range(entry.quantity):
			draw_pile.append(PlayerCardInstance.new(entry.card_data))
	if tutorial:
		draw_pile.reverse()
	else:
		draw_pile.shuffle()


func _reshuffle_discard_into_draw_pile() -> void:
	log_event("洗回玩家弃牌堆的 %d 张牌。" % discard_pile.size())
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	draw_pile.shuffle()
