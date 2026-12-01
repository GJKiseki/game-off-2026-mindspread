extends Control

const GAME_SCENE := preload("res://scenes/game_screen.tscn")
const CREDITS_PATH := "res://Documents/CREDIT.md"

@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var start_button: Button = %StartButton


func _ready() -> void:
	get_node("/root/BackgroundMusic").set_menu_mode(true)
	get_node("/root/UIClickAudio").bind_menu_buttons(start_button.get_parent())
	get_node("/root/UIClickAudio").bind_menu_buttons($Credits)
	%TutorialButton.pressed.connect(_on_tutorial_button_pressed)
	start_button.pressed.connect(_on_start_button_pressed)
	%QuitButton.pressed.connect(get_tree().quit)
	%CreditsButton.pressed.connect(_open_credits)
	%CreditsBack.pressed.connect(_close_credits)
	$MatchSetup.confirmed.connect(_start_configured_game)
	$MatchSetup.cancelled.connect(_close_match_setup)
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
	$MarginContainer.hide()
	$MatchSetup.open()


func _open_credits() -> void:
	var credits := FileAccess.get_file_as_string(CREDITS_PATH).replace("\r\n", "\n")
	# 弹窗标题已显示「致谢」，正文保留文档中的署名和许可证。
	var sections := credits.split("\n\n", false, 1)
	if sections.size() == 2:
		var intro := tr("UI_CREDITS_INSPIRATION") if TranslationServer.get_locale().get_slice("_", 0) == "en" else sections[0]
		credits = intro + "\n\n" + sections[1].trim_prefix("致谢：\n")
	%CreditsText.text = credits.strip_edges()
	$MarginContainer.hide()
	$Credits.show()
	$Credits/Panel/Content/Scroll.scroll_vertical = 0
	%CreditsBack.grab_focus()


func _close_credits() -> void:
	$Credits.hide()
	$MarginContainer.show()
	%CreditsButton.grab_focus()


func _close_match_setup() -> void:
	$MatchSetup.hide()
	$MarginContainer.show()
	start_button.grab_focus()


func _start_configured_game(goal: int, investigation_offset: int) -> void:
	var game := GAME_SCENE.instantiate()
	game.configure_match(goal, investigation_offset)
	get_tree().change_scene_to_node(game)


func _on_tutorial_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/tutorial_game.tscn")
