extends VBoxContainer

signal defeat_requested(assistant: AssistantInstance)

@onready var card_button: Button = $Card
@onready var card_face: Control = $Card/ArtCardFace

var _assistant: AssistantInstance

func setup(assistant: AssistantInstance, strength: int, can_act: bool) -> void:
	_assistant = assistant
	card_face.setup_investigation(assistant.card_data)
	$Card.disabled = not can_act or assistant.defeated or strength < assistant.card_data.defeat_strength_cost
	$Card.pressed.connect(_on_defeat_pressed)

func _on_defeat_pressed() -> void:
	if not $Card.disabled:
		defeat_requested.emit(_assistant)
