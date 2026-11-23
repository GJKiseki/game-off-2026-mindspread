extends ScrollContainer

signal drag_started

var dragging := false
var _follow_right := false
var _drag_value := 0.0


func _ready() -> void:
	var bar := get_h_scroll_bar()
	bar.changed.connect(_scroll_right, CONNECT_DEFERRED)
	bar.gui_input.connect(_on_scrollbar_input)


func reveal_latest() -> void:
	_follow_right = true
	_scroll_right.call_deferred()


func _scroll_right() -> void:
	if _follow_right and not dragging:
		scroll_horizontal = ceili(get_h_scroll_bar().max_value)


func _gui_input(event: InputEvent) -> void:
	var bar := get_h_scroll_bar()
	if not bar.visible or not event is InputEventMouseButton or not event.pressed:
		return
	_follow_right = false
	if event.button_index != MOUSE_BUTTON_LEFT or event.position.y >= bar.position.y:
		return
	# 按住牌列即可拖动；滚动条本身保留 Godot 的原生鼠标操作。
	dragging = true
	_drag_value = bar.value
	drag_started.emit()
	accept_event()


func _input(event: InputEvent) -> void:
	if not dragging:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			dragging = false
			return
		var bar := get_h_scroll_bar()
		_drag_value = clampf(_drag_value - event.relative.x, bar.min_value, maxf(bar.min_value, bar.max_value - bar.page))
		bar.value = _drag_value
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_DISABLED:
		dragging = false


func _on_scrollbar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_follow_right = false
