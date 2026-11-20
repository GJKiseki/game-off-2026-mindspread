class_name PlayerCardView
extends Button

const ART_FACE = preload("res://scenes/ui/art_card_face.tscn")

signal selected(card_instance: PlayerCardInstance)

@onready var _art_face: Control = $ArtCardFace
var _card_instance: PlayerCardInstance
var _market_quote: Dictionary = {}


func setup(card_instance: PlayerCardInstance, can_play: bool, market_quote: Dictionary = {}) -> void:
	_card_instance = card_instance
	_market_quote = market_quote
	disabled = not can_play or card_instance == null or card_instance.card_data == null
	if card_instance == null or card_instance.card_data == null:
		return
	_art_face.setup(card_instance.card_data, _market_quote)
	tooltip_text = card_instance.card_data.name_key


func _ready() -> void:
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	if not disabled and _card_instance != null:
		selected.emit(_card_instance)


func _make_custom_tooltip(_for_text: String) -> Object:
	if _card_instance == null or _card_instance.card_data == null:
		return null
	var preview = ART_FACE.instantiate()
	preview.setup(_card_instance.card_data, _market_quote, true)
	return preview
