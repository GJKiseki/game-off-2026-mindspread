extends Control

@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var phase_label: Label = %PhaseLabel
@onready var advance_button: Button = %AdvanceButton
@onready var back_button: Button = %BackButton
@onready var game_controller: GameController = %GameController


func _ready() -> void:
	title_label.text = tr("UI_GAME_PLACEHOLDER_TITLE")
	description_label.text = tr("UI_GAME_PLACEHOLDER_DESC")
	advance_button.text = tr("UI_ADVANCE_PHASE")
	back_button.text = tr("UI_BACK_TO_MENU")
	game_controller.state_changed.connect(_on_game_state_changed)
	advance_button.pressed.connect(_on_advance_button_pressed)
	back_button.pressed.connect(_on_back_button_pressed)
	game_controller.start_game()


func _on_game_state_changed(snapshot: Dictionary) -> void:
	var phase_name: String = tr(game_controller.get_phase_name_key(snapshot["current_phase"]))
	phase_label.text = tr("UI_TURN_PHASE_STATUS") % [snapshot["turn_number"], phase_name]
	advance_button.disabled = snapshot["is_game_over"]


func _on_advance_button_pressed() -> void:
	game_controller.advance_phase()


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
