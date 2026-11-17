extends VBoxContainer

signal defeat_requested(assistant: AssistantInstance)

var _assistant: AssistantInstance

func setup(assistant: AssistantInstance, strength: int, can_act: bool) -> void:
	_assistant = assistant
	$Card/Kind.text = tr("UI_ASSISTANT_CARD")
	$Card/Cost.text = str(assistant.card_data.defeat_strength_cost)
	$Card.tooltip_text = tr("UI_DEFEAT_ASSISTANT_COST") % assistant.card_data.defeat_strength_cost
	$Card.disabled = not can_act or assistant.defeated or strength < assistant.card_data.defeat_strength_cost
	$Card.pressed.connect(_on_defeat_pressed)

func _on_defeat_pressed() -> void:
	defeat_requested.emit(_assistant)
