extends Control

signal defeat_requested(assistant: AssistantInstance)

var _investigators: Array[AssistantInstance] = [null, null]
var _slots: Array[Control]


func configure_hover(binder: Callable, investigator_zoom: float, action_zoom: float) -> void:
	_slots.assign([$LeftInvestigatorSlot, $RightInvestigatorSlot])
	var revealed_face: Control = $Piles/Reveal/Card/ArtCardFace
	revealed_face.mouse_filter = Control.MOUSE_FILTER_STOP
	binder.call(revealed_face, revealed_face.make_card_preview, action_zoom)
	for index in range(_slots.size()):
		var button := _slots[index].get_node("Card") as Button
		var face := button.get_node("FaceLayout/ArtCardFace")
		button.pressed.connect(_on_defeat_pressed.bind(index))
		binder.call(button, face.make_card_preview, investigator_zoom)


func refresh(snapshot: Dictionary, strength: int, can_act: bool, rebuild_cards: bool = true) -> void:
	$Piles/Draw/Count.text = tr("UI_INVESTIGATION_DRAW_COUNT") % snapshot["draw_pile_count"]
	$Piles/Discard/Count.text = tr("UI_INVESTIGATION_DISCARD_COUNT") % snapshot["discard_pile_count"]
	$Piles/InvestigatorDraw/Count.text = tr("UI_INVESTIGATOR_DRAW_COUNT") % snapshot["investigator_draw_pile_count"]
	$Piles/InvestigatorDiscard/Count.text = tr("UI_INVESTIGATOR_DISCARD_COUNT") % snapshot["investigator_discard_pile_count"]
	if not rebuild_cards:
		return

	$Piles/Draw/Card.visible = snapshot["draw_pile_count"] > 0
	$Piles/Draw/Empty.visible = not $Piles/Draw/Card.visible
	var revealed: InvestigationCardInstance = snapshot["latest_card"]
	_set_front($Piles/Reveal/Card, revealed if revealed != null and revealed.card_data is InvestigationActionData else null)
	$Piles/Reveal/Empty.visible = not $Piles/Reveal/Card.visible
	_set_front($Piles/Discard/Card, snapshot["discard_top"])
	$Piles/Discard/Empty.visible = not $Piles/Discard/Card.visible
	$Piles/InvestigatorDraw/Card.visible = snapshot["investigator_draw_pile_count"] > 0
	$Piles/InvestigatorDraw/Empty.visible = not $Piles/InvestigatorDraw/Card.visible
	_set_front($Piles/InvestigatorDiscard/Card, snapshot["investigator_discard_top"])
	$Piles/InvestigatorDiscard/Empty.visible = not $Piles/InvestigatorDiscard/Card.visible
	_investigators.assign(snapshot["investigator_slots"])
	for index in range(_slots.size()):
		_refresh_slot(_slots[index], _investigators[index], strength, can_act)


func _refresh_slot(slot: Control, investigator: AssistantInstance, strength: int, can_act: bool) -> void:
	var button := slot.get_node("Card") as Button
	slot.get_node("Empty").visible = investigator == null
	button.visible = investigator != null
	button.disabled = not can_act or investigator == null or investigator.defeated or strength < investigator.card_data.defeat_strength_cost
	if investigator != null:
		button.get_node("FaceLayout/ArtCardFace").setup_investigation(investigator.card_data)


func _on_defeat_pressed(index: int) -> void:
	if _investigators[index] != null:
		defeat_requested.emit(_investigators[index])


func reveal_origin() -> Control:
	return $Piles/Draw


func progress_origin(slot: int) -> Control:
	return $Piles/Reveal if slot < 0 else _slots[slot]


func get_slot_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for slot in _slots:
		buttons.append(slot.get_node("Card"))
	return buttons


func reveal_destination(card: InvestigationCardInstance) -> Control:
	if card == null:
		return null
	if card.card_data is InvestigationActionData:
		return $Piles/Reveal/Card
	for index in range(_investigators.size()):
		if _investigators[index] != null and _investigators[index].source_card == card:
			return _slots[index].get_node("Card")
	return null


func _set_front(card_layout: Control, card: InvestigationCardInstance) -> void:
	card_layout.visible = card != null
	if card != null:
		card_layout.get_node("ArtCardFace").setup_investigation(card.card_data)
