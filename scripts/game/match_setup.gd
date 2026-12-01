extends Control

signal confirmed(goal: int, investigation_offset: int)
signal cancelled

const GOALS := {30: "UI_MATCH_GOAL_SHORT", 40: "UI_MATCH_GOAL_NORMAL", 50: "50", 60: "UI_MATCH_GOAL_LONG"}
const DIFFICULTIES := {10: "UI_MATCH_EASY", 0: "UI_MATCH_NORMAL", -5: "UI_MATCH_HARD"}

var _goal_buttons: Dictionary[int, Button] = {}
var _difficulty_buttons: Dictionary[int, Button] = {}


func _ready() -> void:
	_add_choices(%Goals, GOALS, _goal_buttons)
	_add_choices(%Difficulties, DIFFICULTIES, _difficulty_buttons)
	get_node("/root/UIClickAudio").bind_menu_buttons(self)
	%Back.pressed.connect(cancelled.emit)
	%Confirm.pressed.connect(_confirm)
	get_viewport().size_changed.connect(_layout_viewport)
	$Panel.minimum_size_changed.connect(_layout_viewport)


func open(goal: int = 40, investigation_offset: int = 0) -> void:
	var goal_button: Button = _goal_buttons.get(goal, _goal_buttons[40])
	var difficulty_button: Button = _difficulty_buttons.get(investigation_offset, _difficulty_buttons[0])
	goal_button.button_pressed = true
	difficulty_button.button_pressed = true
	_layout_viewport()
	show()
	goal_button.grab_focus()


func _layout_viewport() -> void:
	# Web 导出时，隐藏实例的 Control 尺寸可能为零。以游戏视口为基准排版。
	var viewport_rect := get_viewport_rect()
	global_position = viewport_rect.position
	size = viewport_rect.size
	$Shade.size = size
	var panel: PanelContainer = $Panel
	panel.size = panel.get_combined_minimum_size()
	panel.position = ((size - panel.size) * 0.5).round()


func _add_choices(row: HBoxContainer, labels: Dictionary, buttons: Dictionary[int, Button]) -> void:
	var group := ButtonGroup.new()
	for value: int in labels:
		var button := Button.new()
		button.text = labels[value]
		button.custom_minimum_size = Vector2(128, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_color_override(&"font_pressed_color", Color(1.0, 0.79, 0.48))
		row.add_child(button)
		buttons[value] = button


func _confirm() -> void:
	var goal_button := _goal_buttons[40].button_group.get_pressed_button() as Button
	var difficulty_button := _difficulty_buttons[0].button_group.get_pressed_button() as Button
	confirmed.emit(_goal_buttons.find_key(goal_button), _difficulty_buttons.find_key(difficulty_button))
