extends VBoxContainer

signal attack_requested

signal defeat_requested(assistant: AssistantInstance)

const ASSISTANT_VIEW = preload("res://scenes/ui/assistant_view.tscn")

func _ready() -> void:
	$Title.pressed.connect(_on_attack_requested)

func _on_attack_requested() -> void:
	attack_requested.emit()

func refresh(snapshot: Dictionary, fallback_key: StringName, strength: int, can_act: bool, team: Dictionary, damage_per_strength: int) -> void:
	var title: String = tr(snapshot.get("name_key", fallback_key)) if snapshot.get("name_key", &"") != &"" else tr(fallback_key)
	$Title.text = tr("UI_INVESTIGATOR_ATTACK") % [title, team["current_hp"], team["max_hp"]]
	$Title.tooltip_text = tr("UI_INVESTIGATOR_ATTACK_PREVIEW") % [strength, strength * damage_per_strength]
	$Title.disabled = not can_act or snapshot["investigator_id"] == &"" or strength <= 0 or team["current_hp"] <= 0 or damage_per_strength <= 0
	$Piles/Draw/Count.text = tr("UI_DRAW_PILE_COUNT") % snapshot["draw_pile_count"]
	$Piles/Discard/Count.text = tr("UI_DISCARD_PILE_COUNT") % snapshot["discard_pile_count"]
	$Piles/Draw/Card.visible = snapshot["draw_pile_count"] > 0
	_set_front($Piles/Reveal/Card, snapshot["latest_card"])
	_set_front($Piles/Discard/Card, snapshot["discard_top"])
	$Piles/Reveal/Count.text = tr("UI_REVEALED_CARD")
	$AssistantsTitle.text = tr("UI_ASSISTANTS_IN_PLAY")
	for child in $Assistants.get_children():
		$Assistants.remove_child(child)
		child.queue_free()
	for assistant in snapshot["assistants"]:
		var view = ASSISTANT_VIEW.instantiate()
		$Assistants.add_child(view)
		view.setup(assistant, strength, can_act)
		view.defeat_requested.connect(_on_defeat_requested)

func _on_defeat_requested(assistant: AssistantInstance) -> void:
	defeat_requested.emit(assistant)

func _set_front(front: ColorRect, card: InvestigationCardInstance) -> void:
	front.visible = card != null
	if card != null:
		front.get_node("Kind").text = tr("UI_ASSISTANT_CARD" if card.card_data is AssistantData else "UI_ACTION_CARD")

		front.get_node("Cost").visible = card.card_data is AssistantData
		if card.card_data is AssistantData:
			front.get_node("Cost").text = str(card.card_data.defeat_strength_cost)
