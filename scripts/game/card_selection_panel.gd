extends Control

signal confirmed(request_id: int, cards: Array[PlayerCardInstance], options: Array[int])
signal candidate_card_added(view: PlayerCardView)

const CARD_TEXT = preload("res://scripts/game/player_card_text.gd")
const PROMPT_KEYS := {
	EffectData.EffectType.FORCE_DISCARD_HAND: &"UI_SELECT_DISCARD_HAND",
	EffectData.EffectType.FORCE_REMOVE_FROM_DISCARD: &"UI_SELECT_REMOVE_DISCARD",
	EffectData.EffectType.SACRIFICE_HAND: &"UI_SELECT_SACRIFICE",
	EffectData.EffectType.TOPDECK_KNOWLEDGE: &"UI_SELECT_TOPDECK",
	EffectData.EffectType.TOPDECK_DISCARDED_CARD: &"UI_SELECT_TOPDECK_DISCARDED_CARD",
	EffectData.EffectType.COPY_PLAYED_CARD: &"UI_SELECT_COPY",
	EffectData.EffectType.CHOOSE_EFFECTS: &"UI_SELECT_OPTIONS",
	EffectData.EffectType.DESTROY_KNOWLEDGE: &"UI_SELECT_DESTROY",
}
const PLAYER_CARD_VIEW = preload("res://scenes/ui/player_card_view.tscn")
const SELECTED_CARD_OUTLINE = preload("res://scenes/ui/selected_card_outline.tscn")

var _request_id: int = -1
var _required: int = 0
var _minimum: int = 0
var _selected_options: Array[int] = []
var _selected: Array[PlayerCardInstance] = []
var _candidate_views: Dictionary[PlayerCardInstance, PlayerCardView] = {}
var _replace_when_full := false
var _option_buttons: Array[Button] = []


func _ready() -> void:
	%Confirm.pressed.connect(_on_confirm_pressed)


func refresh(request: Dictionary) -> void:
	visible = not request.is_empty()
	if not visible:
		_request_id = -1
		_clear_cards()
		return

	if _request_id != request["id"]:
		_clear_cards()
		_request_id = request["id"]
		_required = request["required"]
		_minimum = request["minimum"]
		_replace_when_full = request["kind"] in [
			EffectData.EffectType.SACRIFICE_HAND,
			EffectData.EffectType.FORCE_DISCARD_HAND,
			EffectData.EffectType.FORCE_REMOVE_FROM_DISCARD,
		]
		%CandidateScroll.scroll_vertical = 0
		%CandidateScroll.custom_minimum_size.y = 408 if not request["candidates"].is_empty() else 134
		var show_sources: bool = request["source"] == EffectData.SelectionSource.HAND_AND_DISCARD
		var previous_source: StringName = &""
		var grid: GridContainer
		for card in request["candidates"]:
			var group := &"UI_SELECT_SOURCE_DISCARD" if request["discard_candidates"].has(card) else &"UI_SELECT_SOURCE_HAND"
			if grid == null or (show_sources and group != previous_source):
				if show_sources:
					var heading := Label.new()
					heading.text = group
					heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					%Candidates.add_child(heading)
				grid = GridContainer.new()
				grid.columns = 6
				grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				%Candidates.add_child(grid)
				previous_source = group
			var view := PLAYER_CARD_VIEW.instantiate() as PlayerCardView
			grid.add_child(view)
			view.setup(card, true)
			view.toggle_mode = true
			if _replace_when_full:
				view.add_child(SELECTED_CARD_OUTLINE.instantiate())
			_candidate_views[card] = view
			view.toggled.connect(_on_card_toggled.bind(card, view))
			candidate_card_added.emit(view)
		if not request["options"].is_empty():
			var options := GridContainer.new()
			options.columns = 4
			options.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			%Candidates.add_child(options)
			for index in range(request["options"].size()):
				var button := Button.new()
				button.custom_minimum_size = Vector2(162, 116)
				button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				button.add_theme_color_override(&"font_pressed_color", Color(1.0, 0.79, 0.48))
				button.toggle_mode = true
				button.toggled.connect(_on_option_toggled.bind(index, button))
				options.add_child(button)
				_option_buttons.append(button)
	for index in range(request["options"].size()):
		var effect: EffectData = request["options"][index]
		_option_buttons[index].text = " ".join(CARD_TEXT.effect_lines(&"", [effect], tr))
	var prompt_key: StringName = PROMPT_KEYS[request["kind"]]
	if request["kind"] == EffectData.EffectType.SACRIFICE_HAND and _minimum == 0:
		prompt_key = &"UI_SELECT_OPTIONAL_SACRIFICE"
	%Prompt.text = tr(prompt_key) % _required
	_update_count()


func _clear_cards() -> void:
	_selected.clear()
	_candidate_views.clear()
	_selected_options.clear()
	_option_buttons.clear()
	for child in %Candidates.get_children():
		%Candidates.remove_child(child)
		child.queue_free()


func _on_card_toggled(pressed: bool, card: PlayerCardInstance, view: PlayerCardView) -> void:
	if pressed and _selected.size() >= _required:
		if not _replace_when_full or _selected.is_empty():
			view.set_pressed_no_signal(false)
			return
		var replaced := _leftmost_selected_card()
		_selected.erase(replaced)
		_set_candidate_selected(_candidate_views[replaced], false)
	if pressed:
		_selected.append(card)
	else:
		_selected.erase(card)
	_set_candidate_selected(view, pressed)
	_update_count()


func _leftmost_selected_card() -> PlayerCardInstance:
	var leftmost := _selected[0]
	var leftmost_position := _candidate_views[leftmost].get_global_rect().position
	# 按窗口实际位置比较。同一列有多张已选牌时，优先替换上方的一张。
	for card in _selected:
		var position := _candidate_views[card].get_global_rect().position
		if position.x < leftmost_position.x or (is_equal_approx(position.x, leftmost_position.x) and position.y < leftmost_position.y):
			leftmost = card
			leftmost_position = position
	return leftmost


func _set_candidate_selected(view: PlayerCardView, selected: bool) -> void:
	view.set_pressed_no_signal(selected)
	if _replace_when_full:
		view.get_node("SelectedCardOutline").visible = selected
	else:
		view.modulate = Color(0.75, 0.9, 1.0) if selected else Color.WHITE


func _on_option_toggled(pressed: bool, index: int, button: Button) -> void:
	if pressed and _selected_options.size() >= _required:
		button.set_pressed_no_signal(false)
		return
	if pressed:
		_selected_options.append(index)
	else:
		_selected_options.erase(index)
	_update_count()


func _update_count() -> void:
	var count := _selected.size() + _selected_options.size()
	%Count.text = tr("UI_SELECTED_CARD_COUNT") % [count, _required]
	%Confirm.disabled = count < _minimum
	%Confirm.text = tr("UI_SKIP_SELECTION" if _minimum == 0 and count == 0 else "UI_CONFIRM_CARD_SELECTION")


func _on_confirm_pressed() -> void:
	if visible and not %Confirm.disabled:
		confirmed.emit(_request_id, _selected.duplicate(), _selected_options.duplicate())
