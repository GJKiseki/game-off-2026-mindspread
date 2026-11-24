@tool
class_name InvestigatorState
extends RefCounted

const SLOT_COUNT := 2

var draw_pile: Array[InvestigationCardInstance] = []
var discard_pile: Array[InvestigationCardInstance] = []
var pending_cards: Array[InvestigationCardInstance] = []
var active_investigators: Array[AssistantInstance] = []
var latest_revealed_card: InvestigationCardInstance
var _full_slot_mode: GameRulesData.FullInvestigatorSlotMode


func begin(
	deck: InvestigationDeckData,
	full_slot_mode: GameRulesData.FullInvestigatorSlotMode = GameRulesData.FullInvestigatorSlotMode.BOTTOM_AND_CONTINUE,
) -> void:
	_full_slot_mode = full_slot_mode
	draw_pile.clear()
	discard_pile.clear()
	pending_cards.clear()
	active_investigators.clear()
	latest_revealed_card = null
	if deck == null:
		return
	for entry in deck.card_entries:
		if entry == null or entry.card_data == null:
			push_warning("调查卡组含有空卡牌定义，已跳过。")
			continue
		for _copy_index in range(maxi(entry.quantity, 0)):
			draw_pile.append(InvestigationCardInstance.new(entry.card_data))
	draw_pile.shuffle()


func draw_one(game_state: GameState = null) -> InvestigationCardInstance:
	latest_revealed_card = null
	if draw_pile.is_empty():
		_recycle_discard(game_state)
	if draw_pile.is_empty():
		if game_state != null:
			game_state.log_event("调查牌库与弃牌堆都没有可翻的牌。")
		return null
	latest_revealed_card = _take_eligible_card(game_state)
	if latest_revealed_card == null:
		return null
	latest_revealed_card.resolution_started = false
	pending_cards.append(latest_revealed_card)
	return latest_revealed_card


func _take_eligible_card(game_state: GameState) -> InvestigationCardInstance:
	var full := active_investigators.size() >= SLOT_COUNT
	# 放底并继续时最多检查一圈，避免满场且牌库只有调查员时重复翻同一批牌。
	for _checked in range(draw_pile.size()):
		var card: InvestigationCardInstance = draw_pile.pop_back()
		if not full or not card.card_data is AssistantData:
			return card
		var discard := _full_slot_mode == GameRulesData.FullInvestigatorSlotMode.DISCARD_AND_STOP
		if discard:
			discard_pile.append(card)
		else:
			draw_pile.push_front(card)
		if game_state != null:
			var card_name := game_state.log_card_name(card.card_data.name_key, card.card_data.card_id)
			game_state.log_event("调查员槽位已满，「%s」%s。" % [card_name, "进入调查弃牌堆" if discard else "放回调查牌库底"])
		if _full_slot_mode != GameRulesData.FullInvestigatorSlotMode.BOTTOM_AND_CONTINUE:
			return null
	if game_state != null:
		game_state.log_event("调查牌库没有行动卡，结束本回合调查翻牌。")
	return null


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
	if card.card_data is InvestigationActionData:
		game_state.log_event("调查牌库翻开行动卡「%s」。" % card_name)
		resolve_pending_action(card, game_state, resolver)
	elif card.card_data is AssistantData:
		pending_cards.erase(card)
		place_investigator(card, game_state)
	else:
		pending_cards.erase(card)
		push_warning("调查卡 %s 的类型不受支持。" % card.card_data.card_id)


func summon_from_deck(amount: int, game_state: GameState) -> void:
	if amount <= 0:
		return
	var space := mini(amount, SLOT_COUNT - active_investigators.size())
	if space <= 0:
		game_state.log_event("调查员集结：调查员槽位已满。")
		return
	if draw_pile.is_empty():
		_recycle_discard(game_state)
	var summoned := 0
	# 从牌库顶开始找到调查员，保留被跳过的行动卡原有顺序。
	for index in range(draw_pile.size() - 1, -1, -1):
		if draw_pile[index].card_data is AssistantData:
			place_investigator(draw_pile.pop_at(index), game_state)
			summoned += 1
			if summoned == space:
				return
	game_state.log_event("调查员集结：牌库仅剩 %d/%d 张可入场的调查员。" % [summoned, amount])


func place_investigator(card: InvestigationCardInstance, game_state: GameState) -> AssistantInstance:
	if card == null or not card.card_data is AssistantData or active_investigators.size() >= SLOT_COUNT:
		return null
	var slots := _get_slots()
	var investigator := AssistantInstance.new(card)
	investigator.slot_index = slots.find(null)
	active_investigators.append(investigator)
	var definition := card.card_data as AssistantData
	var card_name := game_state.log_card_name(definition.name_key, definition.card_id)
	game_state.log_event("调查牌库的「%s」进入%s槽位，击败费用 %d 力量。" % [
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


func resolve_round_end(game_state: GameState, resolver: EffectResolver, from_index: int = 0) -> void:
	for index in range(from_index, active_investigators.size()):
		var investigator := active_investigators[index]
		var definition := investigator.card_data
		if investigator.defeated or definition.end_of_turn_effects.is_empty():
			continue
		game_state.log_event("结算「%s」的调查效果。" % game_state.log_card_name(definition.name_key, definition.card_id))
		resolver.resolve_effects(definition.end_of_turn_effects, game_state)
		if game_state.is_finished():
			return
		if game_state.has_pending_selection():
			game_state.queue_resolution(resolve_round_end.bind(resolver, index + 1))
			return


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
	if not game_state.has_pending_selection():
		_discard_action_and_log(card, game_state)
	return completed


func complete_revealed_action(game_state: GameState) -> void:
	if latest_revealed_card != null and latest_revealed_card.resolution_started:
		_discard_action_and_log(latest_revealed_card, game_state)


func _discard_action_and_log(card: InvestigationCardInstance, game_state: GameState) -> void:
	if discard_pending_card(card):
		game_state.log_event("行动卡「%s」进入调查弃牌堆。" % game_state.log_card_name(card.card_data.name_key, card.card_data.card_id))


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
		"pending_count": pending_cards.size(),
		"discard_top": discard_pile.back() if not discard_pile.is_empty() else null,
		"active_investigators": active_investigators.duplicate(),
		"investigator_slots": _get_slots(),
	}


func _recycle_discard(game_state: GameState) -> void:
	if discard_pile.is_empty():
		return
	if game_state != null:
		game_state.log_event("洗回调查弃牌堆的 %d 张牌。" % discard_pile.size())
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	draw_pile.shuffle()
