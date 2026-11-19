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
var claimed_milestone_ids: Dictionary = {}
var last_purchase: Dictionary = {}
var _ordered_milestones: Array[MilestoneData] = []
var _resolving_milestones: bool = false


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
	claimed_milestone_ids.clear()
	last_purchase.clear()
	_ordered_milestones.clear()
	_resolving_milestones = false
	_prepare_milestones()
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
	return drawn_count


func play_card(card_instance: PlayerCardInstance) -> bool:
	if is_finished() or has_pending_selection():
		return false
	var card_index: int = hand.find(card_instance)
	if card_index < 0:
		return false
	played_cards.append(hand.pop_at(card_index))
	return true


func discard_hand_and_played_cards() -> int:
	if is_finished() or has_pending_selection():
		return 0
	var discarded_count: int = hand.size() + played_cards.size()
	discard_pile.append_array(hand)
	discard_pile.append_array(played_cards)
	hand.clear()
	played_cards.clear()
	return discarded_count


func clear_turn_resources() -> void:
	if is_finished() or has_pending_selection():
		return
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
	var claimed_before: Array = claimed_milestone_ids.keys()
	wisdom -= actual_cost
	var wisdom_after_payment: int = wisdom
	discard_pile.append(expected_card)
	market.slots[index] = null
	market.refill(index)
	var receipt := {
		"name_key": definition.name_key,
		"wisdom_before": wisdom_before,
		"cost": actual_cost,
		"wisdom_after_payment": wisdom_after_payment,
	}
	var resolver := EffectResolver.new()
	add_ritual_progress(definition.ritual_progress_on_purchase, resolver)
	complete_purchase(receipt, claimed_before)
	if has_pending_selection():
		queue_resolution(resolver.complete_purchase.bind(receipt, claimed_before))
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


func complete_purchase(receipt: Dictionary, claimed_before: Array) -> void:
	var rewards: Array[Dictionary] = []
	for milestone in _ordered_milestones:
		if claimed_milestone_ids.has(milestone.milestone_id) and not claimed_before.has(milestone.milestone_id):
			rewards.append({"name_key": milestone.name_key, "description_key": milestone.description_key})
	# 保留扣费前、扣费后与奖励后余额，避免奖励抵消费用时看起来像免单。
	last_purchase = receipt.duplicate()
	last_purchase["wisdom_after_rewards"] = wisdom
	last_purchase["milestones"] = rewards


func add_ritual_progress(amount: int, resolver: EffectResolver = null) -> bool:
	if is_finished() or has_pending_selection() or amount < 0:
		return false
	ritual_progress += amount
	# 达标立即终止，优先于里程碑及当前效果列表的后续处理。
	if rules_data != null and rules_data.ritual_victory_target > 0 and ritual_progress >= rules_data.ritual_victory_target:
		finish(Result.VICTORY)
		return true
	if _resolving_milestones:
		return true
	if resolver == null:
		resolver = EffectResolver.new()
	_resolving_milestones = true
	resolve_milestones_from(resolver, 0)
	return true


func resolve_milestones_from(resolver: EffectResolver, from_index: int) -> void:
	for index in range(from_index, _ordered_milestones.size()):
		if is_finished():
			break
		var milestone: MilestoneData = _ordered_milestones[index]
		if milestone.threshold > ritual_progress or claimed_milestone_ids.has(milestone.milestone_id):
			continue
		# 先领取再结算，奖励自身增加仪式进度时也不会重复领取或递归发奖。
		claimed_milestone_ids[milestone.milestone_id] = true
		resolver.resolve_effects(milestone.reward_effects, self)
		if has_pending_selection():
			queue_resolution(resolver.resume_milestones.bind(index + 1))
			return
	_resolving_milestones = false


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
	if required == 0:
		return true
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
	change_investigation_progress(total)


func change_investigation_progress(amount: int) -> bool:
	if is_finished() or has_pending_selection():
		return false
	investigation_progress = maxi(investigation_progress + amount, 0)
	if rules_data != null and rules_data.investigation_limit > 0 and investigation_progress >= rules_data.investigation_limit:
		finish(Result.DEFEAT)
	return true


func _prepare_milestones() -> void:
	if rules_data == null:
		return
	var seen_ids: Dictionary = {}
	for milestone in rules_data.milestones:
		if milestone == null or milestone.milestone_id == &"" or milestone.threshold < 0:
			push_warning("里程碑配置无效：需要非空 ID 和非负阈值，已跳过。")
			continue
		if seen_ids.has(milestone.milestone_id):
			push_warning("里程碑 ID 重复：%s，已跳过重复条目。" % milestone.milestone_id)
			continue
		seen_ids[milestone.milestone_id] = true
		_ordered_milestones.append(milestone)
	_ordered_milestones.sort_custom(func(a: MilestoneData, b: MilestoneData) -> bool: return a.threshold < b.threshold)


func defeat_investigator(target: AssistantInstance) -> bool:
	if is_finished() or has_pending_selection() or current_phase != TurnManager.Phase.PLAYER_ACTION or target == null:
		return false
	if target.defeated or target.card_data == null or not investigation.active_investigators.has(target):
		return false
	var cost: int = target.card_data.defeat_strength_cost
	if cost < 0 or strength < cost:
		return false
	# 像购买一样一次付清标价，剩余力量保留；没有部分付款或累积伤害。
	strength -= cost
	target.defeated = true
	# 调查员移出本局。调查弃牌堆只回收行动卡。
	investigation.active_investigators.erase(target)
	return true


func finish(final_result: Result) -> bool:
	if result != Result.NONE or final_result == Result.NONE:
		return false
	result = final_result
	_selection.clear()
	_resolution_queue.clear()
	_resolving_milestones = false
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
		"claimed_milestone_ids": claimed_milestone_ids.keys(),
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
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	draw_pile.shuffle()
