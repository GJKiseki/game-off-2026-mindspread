extends Control

signal confirmed(request_id: int, cards: Array[PlayerCardInstance])

const PLAYER_CARD_VIEW = preload("res://scenes/ui/player_card_view.tscn")

var _request_id: int = -1
var _required: int = 0
var _selected: Array[PlayerCardInstance] = []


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
		%CandidateScroll.scroll_horizontal = 0
		for card in request["candidates"]:
			var view := PLAYER_CARD_VIEW.instantiate() as PlayerCardView
			%Candidates.add_child(view)
			view.setup(card, true)
			view.toggle_mode = true
			view.toggled.connect(_on_card_toggled.bind(card, view))
	var from_hand: bool = request["source"] == EffectData.SelectionSource.HAND
	%Prompt.text = tr("UI_SELECT_DISCARD_HAND" if from_hand else "UI_SELECT_REMOVE_DISCARD") % _required
	%Confirm.text = tr("UI_CONFIRM_CARD_SELECTION")
	_update_count()


func _clear_cards() -> void:
	_selected.clear()
	for child in %Candidates.get_children():
		%Candidates.remove_child(child)
		child.queue_free()


func _on_card_toggled(pressed: bool, card: PlayerCardInstance, view: PlayerCardView) -> void:
	if pressed and _selected.size() >= _required:
		view.set_pressed_no_signal(false)
		return
	if pressed:
		_selected.append(card)
	else:
		_selected.erase(card)
	view.modulate = Color(0.75, 0.9, 1.0) if pressed else Color.WHITE
	_update_count()


func _update_count() -> void:
	%Count.text = tr("UI_SELECTED_CARD_COUNT") % [_selected.size(), _required]
	%Confirm.disabled = _selected.size() != _required


func _on_confirm_pressed() -> void:
	if visible and not %Confirm.disabled:
		confirmed.emit(_request_id, _selected.duplicate())
