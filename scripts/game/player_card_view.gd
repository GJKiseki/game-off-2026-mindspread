class_name PlayerCardView
extends Button

const ART_FACE = preload("res://scenes/ui/art_card_face.tscn")
const KEYWORD_HELP = preload("res://scenes/ui/card_keyword_help.tscn")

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


func _make_custom_tooltip(for_text: String) -> Object:
	# 已接入即时预览的卡片会清空提示文本，避免同时生成延迟提示。
	if for_text.is_empty():
		return null
	var preview := make_card_preview()
	if preview == null:
		return null
	var entries: PackedStringArray = preview.keyword_help_entries()
	if entries.is_empty():
		return preview
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 12)
	row.add_child(preview)
	var help := VBoxContainer.new()
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fill_help_panels(help, entries)
	row.add_child(help)
	return row


static func fill_help_panels(column: VBoxContainer, entries: PackedStringArray) -> void:
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	for text in entries:
		var panel := KEYWORD_HELP.instantiate() as PanelContainer
		panel.get_node("Text").text = text
		column.add_child(panel)


func make_card_preview() -> Control:
	if _card_instance == null or _card_instance.card_data == null:
		return null
	var preview = ART_FACE.instantiate()
	preview.setup(_card_instance.card_data, _market_quote)
	return preview
