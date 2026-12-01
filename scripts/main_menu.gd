extends Control

@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var start_button: Button = %StartButton


func _ready() -> void:
	get_node("/root/UIClickAudio").bind_menu_buttons(start_button.get_parent())
	%TutorialButton.pressed.connect(_on_tutorial_button_pressed)
	start_button.pressed.connect(_on_start_button_pressed)
	%QuitButton.pressed.connect(get_tree().quit)
	_refresh_language()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_language()


func _refresh_language() -> void:
	title_label.text = tr("UI_TITLE")
	subtitle_label.text = tr("UI_SUBTITLE")
	%TutorialButton.text = tr("UI_TUTORIAL")
	start_button.text = tr("UI_START_GAME")
	%QuitButton.text = tr("UI_LEAVE_GAME")


func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/game_screen.tscn")


func _on_tutorial_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/tutorial_game.tscn")
