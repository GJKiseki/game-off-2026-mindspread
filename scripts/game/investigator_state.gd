@tool
class_name InvestigatorState
extends RefCounted

var definition: InvestigatorData
var draw_pile: Array[InvestigationCardInstance] = []
var discard_pile: Array[InvestigationCardInstance] = []
var pending_cards: Array[InvestigationCardInstance] = []
var latest_revealed_card: InvestigationCardInstance


func begin(new_definition: InvestigatorData) -> void:
	definition = new_definition
	draw_pile.clear()
	discard_pile.clear()
	pending_cards.clear()
	latest_revealed_card = null
	if definition == null or definition.investigation_deck == null:
		return
	for entry in definition.investigation_deck.card_entries:
		if entry == null or entry.card_data == null:
			push_warning("調查員 %s 的牌組含有空卡牌定義，已跳過。" % definition.investigator_id)
			continue
		for _copy_index in range(maxi(entry.quantity, 0)):
			draw_pile.append(InvestigationCardInstance.new(entry.card_data))
	draw_pile.shuffle()


func draw_one() -> InvestigationCardInstance:
	latest_revealed_card = null
	if draw_pile.is_empty():
		if discard_pile.is_empty():
			return null
		_reshuffle_own_discard()
	if draw_pile.is_empty():
		return null
	latest_revealed_card = draw_pile.pop_back()
	pending_cards.append(latest_revealed_card)
	return latest_revealed_card


func discard_pending_card(card_instance: InvestigationCardInstance) -> bool:
	var index: int = pending_cards.find(card_instance)
	if index < 0:
		return false
	discard_pile.append(pending_cards.pop_at(index))
	return true


func make_snapshot() -> Dictionary:
	var name_key: StringName = &""
	if definition != null:
		name_key = definition.name_key
	var card_name_key: StringName = &""
	var card_id: StringName = &""
	if latest_revealed_card != null and latest_revealed_card.card_data != null:
		card_name_key = latest_revealed_card.card_data.name_key
		card_id = latest_revealed_card.card_data.card_id
	return {
		"investigator_id": definition.investigator_id if definition != null else &"",
		"name_key": name_key,
		"latest_card": latest_revealed_card,
		"latest_card_name_key": card_name_key,
		"latest_card_id": card_id,
		"draw_pile_count": draw_pile.size(),
		"discard_pile_count": discard_pile.size(),
		"pending_count": pending_cards.size(),
	}


func _reshuffle_own_discard() -> void:
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	draw_pile.shuffle()
