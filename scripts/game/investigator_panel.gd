extends Control

signal defeat_requested(assistant: AssistantInstance)

const ASSISTANT_VIEW = preload("res://scenes/ui/assistant_view.tscn")

var _bind_hover: Callable
var _investigator_zoom: float


func configure_hover(binder: Callable, investigator_zoom: float, action_zoom: float) -> void:
	_bind_hover = binder
	_investigator_zoom = investigator_zoom
	for front in [$Piles/Reveal/Card, $Piles/Discard/Card]:
		front.mouse_filter = Control.MOUSE_FILTER_STOP
		binder.call(front, front.make_card_preview, action_zoom)


func refresh(snapshot: Dictionary, strength: int, can_act: bool, rebuild_cards: bool = true) -> void:
	$Piles/Draw/Count.text = tr("UI_INVESTIGATION_DRAW_COUNT") % snapshot["draw_pile_count"]
	$Piles/Discard/Count.text = tr("UI_INVESTIGATION_DISCARD_COUNT") % snapshot["discard_pile_count"]
	$Piles/Reveal/Count.text = tr("UI_ACTION_REVEAL")
	if not rebuild_cards:
		return

	$Piles/Draw/Card.visible = snapshot["draw_pile_count"] > 0
	var revealed: InvestigationCardInstance = snapshot["latest_card"]
	_set_front($Piles/Reveal/Card, revealed if revealed != null and revealed.card_data is InvestigationActionData else null)
	$Piles/Reveal/Empty.visible = not $Piles/Reveal/Card.visible
	_set_front($Piles/Discard/Card, snapshot["discard_top"])
	var rows: Array[HBoxContainer] = [$LeftScroll/Assistants, $RightScroll/AssistantsRight]
	for row in rows:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	var investigators: Array = snapshot["active_investigators"]
	for index in range(investigators.size()):
		var view = ASSISTANT_VIEW.instantiate()
		rows[index % rows.size()].add_child(view)
		view.setup(investigators[index], strength, can_act)
		view.defeat_requested.connect(defeat_requested.emit)
		if _bind_hover.is_valid():
			_bind_hover.call(view.card_button, view.card_face.make_card_preview, _investigator_zoom)


func _set_front(front: Control, card: InvestigationCardInstance) -> void:
	front.visible = card != null
	if card != null:
		front.setup_investigation(card.card_data)
