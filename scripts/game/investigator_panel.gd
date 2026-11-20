extends Control

signal defeat_requested(assistant: AssistantInstance)

const ASSISTANT_VIEW = preload("res://scenes/ui/assistant_view.tscn")

func refresh(snapshot: Dictionary, strength: int, can_act: bool, rebuild_cards: bool = true) -> void:
	$Title.text = tr("UI_INVESTIGATION_DECK")
	$Piles/Draw/Count.text = tr("UI_DRAW_PILE_COUNT") % snapshot["draw_pile_count"]
	$Piles/Discard/Count.text = tr("UI_DISCARD_PILE_COUNT") % snapshot["discard_pile_count"]
	$Piles/Reveal/Count.text = tr("UI_REVEALED_CARD")
	$AssistantsTitle.text = tr("UI_INVESTIGATORS_IN_PLAY")
	if not rebuild_cards:
		return

	$Piles/Draw/Card.visible = snapshot["draw_pile_count"] > 0
	_set_front($Piles/Reveal/Card, snapshot["latest_card"])
	_set_front($Piles/Discard/Card, snapshot["discard_top"])
	for child in $Assistants.get_children():
		$Assistants.remove_child(child)
		child.queue_free()
	for assistant in snapshot["active_investigators"]:
		var view = ASSISTANT_VIEW.instantiate()
		$Assistants.add_child(view)
		view.setup(assistant, strength, can_act)
		view.defeat_requested.connect(_on_defeat_requested)

func _on_defeat_requested(assistant: AssistantInstance) -> void:
	defeat_requested.emit(assistant)

func _set_front(front: Control, card: InvestigationCardInstance) -> void:
	front.visible = card != null
	if card != null:
		front.setup_investigation(card.card_data, true)
