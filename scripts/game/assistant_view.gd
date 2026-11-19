extends VBoxContainer

signal defeat_requested(assistant: AssistantInstance)

var _assistant: AssistantInstance

func setup(assistant: AssistantInstance, strength: int, can_act: bool) -> void:
	_assistant = assistant
	$Card/ArtCardFace.setup_investigation(assistant.card_data, true)
	$Card.disabled = not can_act or assistant.defeated or strength < assistant.card_data.defeat_strength_cost
	$Card.pressed.connect(_on_defeat_pressed)

func _on_defeat_pressed() -> void:
	if not $Card.disabled:
		defeat_requested.emit(_assistant)
