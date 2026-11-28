@tool
class_name InvestigatorState
extends RefCounted

const SLOT_COUNT := 2

var draw_pile: Array[InvestigationCardInstance] = []
var discard_pile: Array[InvestigationCardInstance] = []
var pending_cards: Array[InvestigationCardInstance] = []
var active_investigators: Array[AssistantInstance] = []
var latest_revealed_card: InvestigationCardInstance
var investigator_draw_pile: Array[InvestigationCardInstance] = []
var investigator_discard_pile: Array[InvestigationCardInstance] = []


func begin(action_deck: InvestigationDeckData, investigator_deck: InvestigationDeckData = null, legacy_deck: InvestigationDeckData = null) -> void:
	draw_pile.clear()
	discard_pile.clear()
	investigator_draw_pile.clear()
	investigator_discard_pile.clear()
	pending_cards.clear()
	active_investigators.clear()
	latest_revealed_card = null
	if action_deck == null and investigator_deck == null:
		_load_deck(legacy_deck)
	else:
		_load_deck(action_deck, false)
		_load_deck(investigator_deck, true)
	draw_pile.shuffle()
	investigator_draw_pile.shuffle()


func _load_deck(deck: InvestigationDeckData, expects_investigator: Variant = null) -> void:
	if deck == null:
		return
	for entry in deck.card_entries:
		if entry == null or entry.card_data == null:
			push_warning("调查牌组含有空卡牌定义，已跳过。")
			continue
		var is_investigator := entry.card_data is AssistantData
		if (not is_investigator and not entry.card_data is InvestigationActionData) or (
			expects_investigator != null and is_investigator != expects_investigator
		):
			push_warning("调查卡 %s 的类型与牌组不符，已跳过。" % entry.card_data.card_id)
			continue
		var pile := investigator_draw_pile if is_investigator else draw_pile
		for _copy_index in range(maxi(entry.quantity, 0)):
			pile.append(InvestigationCardInstance.new(entry.card_data))


func draw_one(game_state: GameState = null) -> InvestigationCardInstance:
	latest_revealed_card = null
	_recycle_if_empty(draw_pile, discard_pile, game_state, "行动")
	if draw_pile.is_empty():
		if game_state != null:
			game_state.log_event("行动牌库与弃牌堆都没有可翻的牌。")
		return null
	latest_revealed_card = draw_pile.pop_back()
	latest_revealed_card.resolution_started = false
	pending_cards.append(latest_revealed_card)
	return latest_revealed_card


func discard_pending_card(card_instance: InvestigationCardInstance) -> bool:
	var index: int = pending_cards.find(card_instance)
	if index < 0 or not card_instance.card_data is InvestigationActionData:
		return false
	discard_pile.append(pending_cards.pop_at(index))
	return true


func reveal_and_resolve(game_state: GameState, resolver: EffectResolver) -> void:
	if game_state == null or game_state.is_finished():
		return
	var card: InvestigationCardInstance = draw_one(game_state)
	if card == null:
		return
	var card_name := game_state.log_card_name(card.card_data.name_key, card.card_data.card_id)
	game_state.log_event("行动牌库翻开「%s」。" % card_name)
	resolve_pending_action(card, game_state, resolver)


func has_free_slot() -> bool:
	return active_investigators.size() < SLOT_COUNT


func prepare_tutorial_cards(action: InvestigationActionData, investigator: AssistantData) -> void:
	_move_tutorial_card_to_top(draw_pile, action)
	_move_tutorial_card_to_top(investigator_draw_pile, investigator)


func _move_tutorial_card_to_top(pile: Array[InvestigationCardInstance], definition: InvestigationCardData) -> void:
	if definition == null:
		return
	var index := pile.find_custom(func(card): return card.card_data == definition)
	pile.append(pile.pop_at(index) if index >= 0 else InvestigationCardInstance.new(definition))


func summon_from_deck(amount: int, game_state: GameState) -> void:
	var space := mini(amount, SLOT_COUNT - active_investigators.size())
	for _index in range(space):
		_recycle_if_empty(investigator_draw_pile, investigator_discard_pile, game_state, "调查员")
		if investigator_draw_pile.is_empty():
			game_state.log_event("调查员牌库与弃牌堆都没有可入场的牌。")
			return
		place_investigator(investigator_draw_pile.pop_back(), game_state)


func place_investigator(card: InvestigationCardInstance, game_state: GameState) -> AssistantInstance:
	if card == null or not card.card_data is AssistantData or not has_free_slot():
		return null
	var slots := _get_slots()
	var investigator := AssistantInstance.new(card)
	investigator.slot_index = slots.find(null)
	active_investigators.append(investigator)
	var definition := card.card_data as AssistantData
	var card_name := game_state.log_card_name(definition.name_key, definition.card_id)
	game_state.log_event("调查员牌库的「%s」进入%s槽位，击败费用 %d 力量。" % [
		card_name, "左" if investigator.slot_index == 0 else "右", definition.defeat_strength_cost
	])
	if definition.investigation_pressure_per_round > 0:
		game_state.log_event("「%s」留场效果：回合末调查 +%d。" % [card_name, definition.investigation_pressure_per_round])
	for index in range(game_state.market.slots.size()):
		if definition.market_surcharge > 0 and definition.surcharges_slot(index, game_state.market.slots.size(), investigator.slot_index):
			game_state.log_event("「%s」留场效果：市场第 %d 槽加价来源（+%d 智慧）。" % [
				card_name, index + 1, definition.market_surcharge
			])
	return investigator


func _get_slots() -> Array[AssistantInstance]:
	var slots: Array[AssistantInstance] = []
	slots.resize(SLOT_COUNT)
	for investigator in active_investigators:
		slots[investigator.slot_index] = investigator
	return slots


func resolve_round_end(game_state: GameState, resolver: EffectResolver) -> void:
	var slots := _get_slots()
	_resolve_slot_pressure(game_state, resolver, slots[0], 0)
	game_state.after_selection(_resolve_base_pressure)
	game_state.after_selection(_resolve_slot_pressure.bind(resolver, slots[1], 1))


func _resolve_base_pressure(game_state: GameState) -> void:
	game_state.investigation_gain_slot = -1
	game_state.change_investigation_progress(game_state.last_investigation_breakdown.get("base", 0))


func _resolve_slot_pressure(game_state: GameState, resolver: EffectResolver, investigator: AssistantInstance, slot: int) -> void:
	if investigator == null or investigator.defeated:
		return
	game_state.investigation_gain_slot = slot
	var definition := investigator.card_data
	if definition.investigation_pressure_per_round > 0:
		game_state.change_investigation_progress(definition.investigation_pressure_per_round)
	if not definition.end_of_turn_effects.is_empty():
		game_state.after_selection(_resolve_investigator_effects.bind(resolver, definition))


func _resolve_investigator_effects(game_state: GameState, resolver: EffectResolver, definition: AssistantData) -> void:
	game_state.log_event("结算「%s」的调查效果。" % game_state.log_card_name(definition.name_key, definition.card_id))
	resolver.resolve_effects(definition.end_of_turn_effects, game_state)


func resolve_pending_action(card: InvestigationCardInstance, game_state: GameState, resolver: EffectResolver) -> bool:
	if card == null or game_state == null or resolver == null or game_state.is_finished():
		return false
	if game_state.has_pending_selection():
		return false
	if not pending_cards.has(card) or card.resolution_started or not card.card_data is InvestigationActionData:
		return false
	card.resolution_started = true
	var action := card.card_data as InvestigationActionData
	var completed: bool = resolver.resolve_effects(action.effects, game_state)
	if not game_state.is_resolution_waiting():
		_discard_action_and_log(card, game_state)
	return completed


func complete_revealed_action(game_state: GameState) -> void:
	if latest_revealed_card != null and latest_revealed_card.resolution_started:
		_discard_action_and_log(latest_revealed_card, game_state)


func _discard_action_and_log(card: InvestigationCardInstance, game_state: GameState) -> void:
	if discard_pending_card(card):
		game_state.log_event("行动卡「%s」进入行动弃牌堆。" % game_state.log_card_name(card.card_data.name_key, card.card_data.card_id))


func make_snapshot() -> Dictionary:
	var card_name_key: StringName = &""
	var card_id: StringName = &""
	if latest_revealed_card != null and latest_revealed_card.card_data != null:
		card_name_key = latest_revealed_card.card_data.name_key
		card_id = latest_revealed_card.card_data.card_id
	return {
		"latest_card": latest_revealed_card,
		"latest_card_name_key": card_name_key,
		"latest_card_id": card_id,
		"draw_pile_count": draw_pile.size(),
		"discard_pile_count": discard_pile.size(),
		"investigator_draw_pile_count": investigator_draw_pile.size(),
		"investigator_discard_pile_count": investigator_discard_pile.size(),
		"investigator_discard_top": investigator_discard_pile.back() if not investigator_discard_pile.is_empty() else null,
		"pending_count": pending_cards.size(),
		"discard_top": discard_pile.back() if not discard_pile.is_empty() else null,
		"active_investigators": active_investigators.duplicate(),
		"investigator_slots": _get_slots(),
	}


func _recycle_if_empty(
	pile: Array[InvestigationCardInstance],
	discard: Array[InvestigationCardInstance],
	game_state: GameState,
	pile_name: String,
) -> void:
	if not pile.is_empty() or discard.is_empty():
		return
	if game_state != null:
		game_state.log_event("洗回%s弃牌堆的 %d 张牌。" % [pile_name, discard.size()])
	pile.append_array(discard)
	discard.clear()
	pile.shuffle()
