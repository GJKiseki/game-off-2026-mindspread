extends Control

@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var back_button: Button = %BackButton


func _ready() -> void:
	title_label.text = tr("UI_GAME_PLACEHOLDER_TITLE")
	description_label.text = tr("UI_GAME_PLACEHOLDER_DESC")
	back_button.text = tr("UI_BACK_TO_MENU")
	back_button.pressed.connect(_on_back_button_pressed)


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
