class_name PlayerCardView
extends Button

const ART_FACE = preload("res://scenes/ui/art_card_face.tscn")

var _art_face: Control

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
	if _card_instance.card_data.frame_texture != null and _card_instance.card_data.art != null:
		$CardContent.visible = false
		custom_minimum_size = Vector2(800.0 / 1100.0 * 160.0, 160)
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		if _art_face == null:
			_art_face = ART_FACE.instantiate()
			_art_face.custom_minimum_size = Vector2.ZERO
			add_child(_art_face)
			_art_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_art_face.setup(_card_instance.card_data)
		tooltip_text = tr(_card_instance.card_data.name_key)



func _ready() -> void:
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	if _card_instance != null:
		selected.emit(_card_instance)


func setup_market(card_instance: PlayerCardInstance, can_buy: bool) -> void:
	setup(card_instance, can_buy)
	$CardContent/CostLabel.visible = true
	$CardContent/CostLabel.text = tr("UI_MARKET_CARD_COST") % card_instance.card_data.wisdom_cost
	tooltip_text = tr("UI_MARKET_PURCHASE_PROGRESS") % card_instance.card_data.ritual_progress_on_purchase


func _make_custom_tooltip(_for_text: String) -> Object:
	if _card_instance == null or _card_instance.card_data.frame_texture == null:
		return null
	var preview = ART_FACE.instantiate()
	preview.setup(_card_instance.card_data)
	return preview
