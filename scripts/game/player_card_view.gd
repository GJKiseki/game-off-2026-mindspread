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


func setup_market(card_instance: PlayerCardInstance, can_buy: bool) -> void:
	setup(card_instance, can_buy)
	$CardContent/CostLabel.visible = true
	$CardContent/CostLabel.text = tr("UI_MARKET_CARD_COST") % card_instance.card_data.wisdom_cost
	tooltip_text = tr("UI_MARKET_PURCHASE_PROGRESS") % card_instance.card_data.ritual_progress_on_purchase
