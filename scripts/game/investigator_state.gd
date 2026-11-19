@tool
class_name InvestigatorState
extends RefCounted

var draw_pile: Array[InvestigationCardInstance] = []
var discard_pile: Array[InvestigationCardInstance] = []
var pending_cards: Array[InvestigationCardInstance] = []
var active_investigators: Array[AssistantInstance] = []
var latest_revealed_card: InvestigationCardInstance


func begin(deck: InvestigationDeckData) -> void:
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


func draw_one() -> InvestigationCardInstance:
	latest_revealed_card = null
	if draw_pile.is_empty():
		if discard_pile.is_empty():
			return null
		_reshuffle_actions()
	if draw_pile.is_empty():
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
	var card: InvestigationCardInstance = draw_one()
	if card != null:
		if card.card_data is InvestigationActionData:
			resolve_pending_action(card, game_state, resolver)
		elif card.card_data is AssistantData:
			pending_cards.erase(card)
			active_investigators.append(AssistantInstance.new(card))
		else:
			pending_cards.erase(card)
			push_warning("调查卡 %s 的类型不受支持。" % card.card_data.card_id)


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
		discard_pending_card(card)
	return completed


func complete_revealed_action() -> void:
	if latest_revealed_card != null and latest_revealed_card.resolution_started:
		discard_pending_card(latest_revealed_card)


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
	}


func _reshuffle_actions() -> void:
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	draw_pile.shuffle()
