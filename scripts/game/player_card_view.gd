class_name PlayerCardView
extends Button

signal selected(card_instance: PlayerCardInstance)

@onready var name_label: Label = %NameLabel
@onready var description_label: Label = %DescriptionLabel

var _card_instance: PlayerCardInstance


func setup(card_instance: PlayerCardInstance, can_play: bool) -> void:
	_card_instance = card_instance
	if _card_instance == null or _card_instance.card_data == null:
		return
	name_label.text = tr(_card_instance.card_data.name_key)
	description_label.text = tr(_card_instance.card_data.description_key)
	disabled = not can_play


func _ready() -> void:
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	if _card_instance != null:
		selected.emit(_card_instance)
