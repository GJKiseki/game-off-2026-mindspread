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
var draw_pile: Array[PlayerCardInstance] = []
var hand: Array[PlayerCardInstance] = []
var played_cards: Array[PlayerCardInstance] = []
var discard_pile: Array[PlayerCardInstance] = []
var investigator_a: InvestigatorState
var investigator_b: InvestigatorState
var market := MarketState.new()
var investigator_team := InvestigatorTeamState.new()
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
	claimed_milestone_ids.clear()
	last_purchase.clear()
	_ordered_milestones.clear()
	_resolving_milestones = false
	_prepare_milestones()
	draw_pile.clear()
	hand.clear()
	played_cards.clear()
	discard_pile.clear()
	investigator_a = InvestigatorState.new()
	investigator_b = InvestigatorState.new()
	_investigator_draw_turn = -1
	investigator_team.begin(rules_data.investigator_starting_hp if rules_data != null else 0)
	market.begin(rules_data.market_slot_count if rules_data != null else 0, rules_data.market_pool if rules_data != null else null)
	if rules_data != null:
		wisdom = rules_data.initial_wisdom
		strength = rules_data.initial_strength
		_build_player_deck()
		investigator_a.begin(rules_data.investigator_a)
		investigator_b.begin(rules_data.investigator_b)
	else:
		investigator_a.begin(null)
		investigator_b.begin(null)


func draw_investigator_cards_for_turn(resolver: EffectResolver = null) -> bool:
	if is_finished() or _investigator_draw_turn == turn_number:
		return false
	if resolver == null:
		resolver = EffectResolver.new()
	_investigator_draw_turn = turn_number
	# 固定按调查员 A、B 顺序翻牌；两个状态对象只操作自己的牌堆。
	if investigator_a != null:
		investigator_a.reveal_and_resolve(self, resolver)
	if not is_finished() and investigator_b != null:
		investigator_b.reveal_and_resolve(self, resolver)
	return true


func draw_cards(requested_count: int) -> int:
	if is_finished() or requested_count <= 0:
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
	if is_finished():
		return false
	var card_index: int = hand.find(card_instance)
	if card_index < 0:
		return false
	played_cards.append(hand.pop_at(card_index))
	return true


func discard_hand_and_played_cards() -> int:
	var discarded_count: int = hand.size() + played_cards.size()
	discard_pile.append_array(hand)
	discard_pile.append_array(played_cards)
	hand.clear()
	played_cards.clear()
	return discarded_count


func clear_turn_resources() -> void:
	wisdom = 0
	strength = 0


func buy_market_card(index: int, expected_card: PlayerCardInstance) -> bool:
	if is_finished() or current_phase != TurnManager.Phase.PLAYER_ACTION:
		return false
	if index < 0 or index >= market.slots.size() or expected_card == null:
		return false
	# 同时校验槽位和卡牌实例，拒绝旧界面发来的重复购买请求。
	if market.slots[index] != expected_card or expected_card.card_data == null:
		return false
	var definition: PlayerCardData = expected_card.card_data
	if definition.wisdom_cost < 0 or definition.ritual_progress_on_purchase < 0 or wisdom < definition.wisdom_cost:
		return false
	var wisdom_before: int = wisdom
	var claimed_before: Array = claimed_milestone_ids.keys()
	wisdom -= definition.wisdom_cost
	var wisdom_after_payment: int = wisdom
	discard_pile.append(expected_card)
	market.slots[index] = null
	market.refill(index)
	add_ritual_progress(definition.ritual_progress_on_purchase)
	var rewards: Array[Dictionary] = []
	for milestone in _ordered_milestones:
		if claimed_milestone_ids.has(milestone.milestone_id) and not claimed_before.has(milestone.milestone_id):
			rewards.append({"name_key": milestone.name_key, "description_key": milestone.description_key})
	# 保留扣费前、扣费后与奖励后余额，避免奖励抵消费用时看起来像免单。
	last_purchase = {
		"name_key": definition.name_key,
		"wisdom_before": wisdom_before,
		"cost": definition.wisdom_cost,
		"wisdom_after_payment": wisdom_after_payment,
		"wisdom_after_rewards": wisdom,
		"milestones": rewards,
	}
	return true


func add_ritual_progress(amount: int, resolver: EffectResolver = null) -> bool:
	if is_finished() or amount < 0:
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
	for milestone in _ordered_milestones:
		if is_finished():
			break
		if milestone.threshold > ritual_progress or claimed_milestone_ids.has(milestone.milestone_id):
			continue
		# 先领取再结算，奖励自身增加仪式进度时也不会重复领取或递归发奖。
		claimed_milestone_ids[milestone.milestone_id] = true
		resolver.resolve_effects(milestone.reward_effects, self)
	_resolving_milestones = false
	return true


func increase_investigation_at_discard() -> void:
	if is_finished() or current_phase != TurnManager.Phase.DISCARD or rules_data == null:
		return
	investigation_progress += maxi(rules_data.investigation_progress_per_round, 0)
	if rules_data.investigation_limit > 0 and investigation_progress >= rules_data.investigation_limit:
		finish(Result.DEFEAT)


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


func defeat_assistant(assistant: AssistantInstance) -> bool:
	if is_finished() or current_phase != TurnManager.Phase.PLAYER_ACTION or assistant == null:
		return false
	var owner_state: InvestigatorState = assistant.get_owner_state()
	if owner_state == null or (owner_state != investigator_a and owner_state != investigator_b):
		return false
	if assistant.defeated or assistant.card_data == null or not owner_state.assistants.has(assistant):
		return false
	var cost: int = assistant.card_data.defeat_strength_cost
	if cost < 0 or strength < cost:
		return false
	# 像购买一样一次付清标价，剩余力量保留；没有部分付款或累积伤害。
	strength -= cost
	assistant.defeated = true
	owner_state.assistants.erase(assistant)
	owner_state.discard_pile.append(assistant.source_card)
	return true


func attack(target: Variant) -> bool:
	if target is AssistantInstance:
		return defeat_assistant(target)
	if not target is InvestigatorState or target == null:
		return false
	if is_finished() or current_phase != TurnManager.Phase.PLAYER_ACTION:
		return false
	if (target != investigator_a and target != investigator_b) or target.definition == null:
		return false
	if rules_data == null or rules_data.investigator_damage_per_strength <= 0:
		return false
	if strength <= 0 or investigator_team.current_hp <= 0:
		return false
	var damage: int = strength * rules_data.investigator_damage_per_strength
	strength = 0
	investigator_team.current_hp = maxi(investigator_team.current_hp - damage, 0)
	if investigator_team.current_hp == 0:
		finish(Result.VICTORY)
	return true


func finish(final_result: Result) -> bool:
	if result != Result.NONE or final_result == Result.NONE:
		return false
	result = final_result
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
		"market": market.make_snapshot(),
		"investigator_team": investigator_team.make_snapshot(),
		"investigator_damage_per_strength": rules_data.investigator_damage_per_strength if rules_data != null else 0,
		"ritual_progress": ritual_progress,
		"investigation_progress": investigation_progress,
		"ritual_victory_target": rules_data.ritual_victory_target if rules_data != null else 0,
		"investigation_limit": rules_data.investigation_limit if rules_data != null else 0,
		"claimed_milestone_ids": claimed_milestone_ids.keys(),
		"last_purchase": last_purchase.duplicate(true),
		"draw_pile_count": draw_pile.size(),
		"hand": hand.duplicate(),
		"played_cards": played_cards.duplicate(),
		"discard_pile_count": discard_pile.size(),
		"investigator_a": investigator_a.make_snapshot() if investigator_a != null else {},
		"investigator_b": investigator_b.make_snapshot() if investigator_b != null else {},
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
