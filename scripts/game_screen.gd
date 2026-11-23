extends Control

const PLAYER_CARD_VIEW_SCENE: PackedScene = preload("res://scenes/ui/player_card_view.tscn")

## 手牌悬停尺寸倍率，1 为原尺寸，建议 2.0–2.6。
@export_range(1.0, 3.0, 0.05) var hand_hover_zoom: float = 2.4
## 市场卡悬停尺寸倍率，1 为原尺寸，建议 1.25–1.65。
@export_range(1.0, 3.0, 0.05) var market_hover_zoom: float = 1.45
## 留场调查员悬停尺寸倍率，1 为原尺寸，建议 1.35–1.75。
@export_range(1.0, 3.0, 0.05) var investigator_hover_zoom: float = 1.65
## 调查行动卡与调查弃牌顶牌的悬停尺寸倍率，建议 1.35–1.75。
@export_range(1.0, 3.0, 0.05) var action_hover_zoom: float = 1.6
## 市场卡静止时的高度（布局像素），宽度按 8:11 计算。
@export_range(140.0, 240.0, 1.0) var market_card_height: float = 214.0
## 右侧无限供应卡的静止高度（布局像素），宽度按 8:11 计算。
@export_range(96.0, 148.0, 1.0) var neutral_card_height: float = 128.0
## 打出区卡牌的高度（布局像素），宽度按 8:11 计算。
@export_range(80.0, 135.0, 1.0) var played_card_height: float = 110.0

var _hover_source: Control
var _hover_face: Control
var _hover_zoom: float
var _hover_bottom_aligned: bool

@onready var title_label: Label = %TitleLabel
@onready var phase_label: Label = %PhaseLabel
@onready var investigator_reveal_label: Label = %InvestigatorRevealLabel
@onready var wisdom_label: Label = %WisdomLabel
@onready var strength_label: Label = %StrengthLabel
@onready var draw_pile_back_label: Label = %DrawPileBackLabel
@onready var draw_pile_count_label: Label = %DrawPileCountLabel
@onready var played_header_label: Label = %PlayedHeaderLabel
@onready var played_cards_container: HBoxContainer = %PlayedCardsContainer
@onready var discard_pile_back_label: Label = %DiscardPileBackLabel
@onready var discard_pile_count_label: Label = %DiscardPileCountLabel
@onready var hand_header_label: Label = %HandHeaderLabel
@onready var hand_cards_container: Container = %HandCardsContainer
@onready var advance_button: Button = %AdvanceButton
@onready var back_button: Button = %BackButton
@onready var game_controller: GameController = %GameController


func _ready() -> void:
	set_process(false)
	_refresh_static_text()
	%InvestigationPanel.configure_hover(_bind_card_hover, investigator_hover_zoom, action_hover_zoom)
	game_controller.state_changed.connect(_on_game_state_changed)
	advance_button.pressed.connect(_on_advance_button_pressed)
	back_button.pressed.connect(_on_back_button_pressed)
	%InvestigationPanel.defeat_requested.connect(_on_defeat_investigator_requested)
	%ResultPanel.restart_requested.connect(_on_restart_requested)
	%ResultPanel.menu_requested.connect(_on_back_button_pressed)
	%CardSelectionPanel.confirmed.connect(_on_card_selection_confirmed)
	game_controller.start_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_static_text()
		# 语言变化只重新渲染当前快照，保留卡牌节点、焦点和选牌进度。
		var snapshot := game_controller.get_snapshot()
		if not snapshot.is_empty():
			_on_game_state_changed(snapshot, false)


func _refresh_static_text() -> void:
	title_label.text = tr("UI_GAME_SCREEN_TITLE")
	draw_pile_back_label.text = tr("UI_CARD_BACK")
	played_header_label.text = tr("UI_PLAYED_CARDS")
	discard_pile_back_label.text = tr("UI_CARD_BACK")
	advance_button.text = tr("UI_END_TURN")
	back_button.text = tr("UI_BACK_TO_MENU")
	%InvestigationTitle.text = tr("UI_INVESTIGATION_PROGRESS")
	%RitualTitle.text = tr("UI_RITUAL_PROGRESS")
	%NeutralSupplyTitle.text = tr("UI_NEUTRAL_SUPPLY")


func _on_game_state_changed(snapshot: Dictionary, rebuild_cards: bool = true) -> void:
	var phase_name: String = tr(game_controller.get_phase_name_key(snapshot["current_phase"]))
	phase_label.text = tr("UI_TURN_PHASE_STATUS") % [snapshot["turn_number"], phase_name]
	if snapshot["result"] == GameState.Result.VICTORY:
		phase_label.text = tr("UI_VICTORY")
	elif snapshot["result"] == GameState.Result.DEFEAT:
		phase_label.text = tr("UI_DEFEAT")
	_update_progress(%InvestigationProgress, %InvestigationValue, snapshot["investigation_progress"], snapshot["investigation_limit"])
	_update_progress(%RitualProgress, %RitualValue, snapshot["ritual_progress"], snapshot["ritual_victory_target"])
	var investigation: Dictionary = snapshot["investigation"]
	var can_act: bool = not snapshot["is_game_over"] and snapshot["current_phase"] == TurnManager.Phase.PLAYER_ACTION
	%InvestigationPanel.refresh(investigation, snapshot["strength"], can_act, rebuild_cards)
	investigator_reveal_label.text = tr("UI_INVESTIGATION_REVEAL") % (
		tr(investigation["latest_card_name_key"]) if investigation["latest_card_name_key"] != &"" else tr("UI_NO_INVESTIGATION_CARD")
	)
	var breakdown: Dictionary = snapshot["last_investigation_breakdown"]
	if not breakdown.is_empty():
		var sources: PackedStringArray = [tr("UI_INVESTIGATION_BASE") % breakdown["base"]]
		for source in breakdown["sources"]:
			var key: StringName = source["name_key"]
			var source_name: String = tr(key if key != &"" else &"UI_INVESTIGATOR_CARD")
			sources.append(tr("UI_INVESTIGATION_SOURCE") % [source_name, source["amount"]])
		investigator_reveal_label.text = tr("UI_REVEAL_AND_PRESSURE") % [
			investigator_reveal_label.text, breakdown["total"], tr("UI_LIST_SEPARATOR").join(sources)
		]
	draw_pile_count_label.text = tr("UI_DRAW_PILE_COUNT") % snapshot["draw_pile_count"]
	discard_pile_count_label.text = tr("UI_DISCARD_PILE_COUNT") % snapshot["discard_pile_count"]
	wisdom_label.text = tr("UI_WISDOM_COUNT") % snapshot["wisdom"]
	strength_label.text = tr("UI_STRENGTH_COUNT") % snapshot["strength"]
	var hand_header_key: StringName = &"UI_HAND_HEADER_ACTION"
	if snapshot["current_phase"] != TurnManager.Phase.PLAYER_ACTION:
		hand_header_key = &"UI_HAND_HEADER"
	hand_header_label.text = tr(hand_header_key) % snapshot["hand"].size()
	advance_button.disabled = snapshot["is_game_over"] or snapshot["current_phase"] != TurnManager.Phase.PLAYER_ACTION
	if rebuild_cards:
		_refresh_card_row(hand_cards_container, snapshot["hand"], can_act)
		_refresh_card_row(played_cards_container, snapshot["played_cards"], false)
	_refresh_market(snapshot, rebuild_cards)
	%ResultPanel.refresh(snapshot)
	var selection: Dictionary = snapshot["pending_selection"]
	%CardSelectionPanel.refresh(selection)
	var blocked: bool = snapshot["is_game_over"] or not selection.is_empty()
	if blocked:
		_clear_card_hover()
	$MarginContainer.process_mode = Node.PROCESS_MODE_DISABLED if blocked else Node.PROCESS_MODE_INHERIT


func _refresh_card_row(
	container: Container,
	cards: Array,
	can_play: bool,
) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
	for card_instance in cards:
		var card_view := PLAYER_CARD_VIEW_SCENE.instantiate() as PlayerCardView
		var is_hand := container == hand_cards_container
		var height: float = hand_cards_container.card_height if is_hand else played_card_height
		card_view.custom_minimum_size = _card_size(height)
		container.add_child(card_view)
		card_view.setup(card_instance, can_play)
		if is_hand:
			_bind_card_hover(card_view, card_view.make_card_preview, hand_hover_zoom, true)
		if can_play:
			card_view.selected.connect(_on_card_selected)


func _on_card_selected(card_instance: PlayerCardInstance) -> void:
	game_controller.play_card(card_instance)


func _on_advance_button_pressed() -> void:
	game_controller.advance_phase()


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_defeat_investigator_requested(assistant: AssistantInstance) -> void:
	game_controller.defeat_investigator(assistant)


func _refresh_market(snapshot: Dictionary, rebuild_cards: bool) -> void:
	_refresh_purchase_feedback(snapshot["last_purchase"])
	%MarketHeader.text = tr("UI_MARKET_SUPPLY") % snapshot["market"]["supply_count"]
	var quotes: Array = snapshot["market"]["quotes"]
	for index in range(quotes.size()):
		var quote: Dictionary = quotes[index]
		if quote["surcharge"] > 0:
			var source_key: StringName = quote["source_name_key"]
			var source := tr(source_key if source_key != &"" else &"UI_INVESTIGATOR_CARD")
			%MarketHeader.text += tr("UI_MARKET_SURCHARGE_SLOT") % [index + 1, source, quote["surcharge"]]
	if not rebuild_cards:
		return
	_render_offers(%MarketCards, snapshot["market"]["slots"], quotes, 0, market_card_height)
	var repeatable: Array = snapshot["market"]["repeatable_slots"]
	%NeutralSupply.visible = not repeatable.is_empty()
	_render_offers(%NeutralCards, repeatable, snapshot["market"]["repeatable_quotes"], quotes.size(), neutral_card_height)


func _render_offers(row: HBoxContainer, slots: Array, quotes: Array, offset: int, height: float) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for index in range(slots.size()):
		var card: PlayerCardInstance = slots[index]
		if card == null:
			var empty := Label.new()
			empty.custom_minimum_size = _card_size(height)
			empty.text = "UI_MARKET_EMPTY"
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(empty)
			continue
		var view := PLAYER_CARD_VIEW_SCENE.instantiate() as PlayerCardView
		view.custom_minimum_size = _card_size(height)
		row.add_child(view)
		view.setup(card, quotes[index]["can_buy"], quotes[index])
		_bind_card_hover(view, view.make_card_preview, market_hover_zoom)
		view.selected.connect(_on_market_selected.bind(offset + index))


func _on_market_selected(card: PlayerCardInstance, index: int) -> void:
	game_controller.buy_market_card(index, card)


func _on_restart_requested() -> void:
	game_controller.start_game()


func _refresh_purchase_feedback(receipt: Dictionary) -> void:
	%PurchaseFeedback.visible = not receipt.is_empty()
	if receipt.is_empty():
		%PurchaseFeedback.text = ""
		return
	%PurchaseFeedback.text = tr("UI_PURCHASE_RECEIPT") % [
		tr(receipt["name_key"]), receipt["wisdom_before"], receipt["cost"], receipt["wisdom_after_payment"]
	]


func _on_card_selection_confirmed(request_id: int, cards: Array[PlayerCardInstance], options: Array[int]) -> void:
	game_controller.confirm_card_selection(request_id, cards, options)


func _card_size(height: float) -> Vector2:
	return Vector2(height * 8.0 / 11.0, height)


func _update_progress(bar: ProgressBar, label: Label, amount: int, target: int) -> void:
	bar.max_value = maxi(target, 1)
	bar.value = amount
	label.text = "%d / %d" % [amount, target] if target > 0 else str(amount)


func _bind_card_hover(source: Control, make_preview: Callable, zoom: float, bottom_aligned: bool = false) -> void:
	source.tooltip_text = ""
	source.mouse_entered.connect(_show_card_hover.bind(source, make_preview, zoom, bottom_aligned))
	source.mouse_exited.connect(_hide_card_hover.bind(source))
	source.tree_exiting.connect(_hide_card_hover.bind(source))


func _show_card_hover(source: Control, make_preview: Callable, zoom: float, bottom_aligned: bool) -> void:
	_clear_card_hover()
	if zoom <= 1.0 or not source.can_process():
		return
	var preview := make_preview.call() as Control
	if preview == null:
		return
	# 预览和输入节点分离，放大卡面不抢鼠标，也不会触发行布局重排。
	_hover_source = source
	_hover_face = preview
	_hover_zoom = zoom
	_hover_bottom_aligned = bottom_aligned
	preview.custom_minimum_size = Vector2.ZERO
	%HoverLayer.add_child(preview)
	%HoverBackdrop.show()
	_position_card_hover()
	set_process(true)


func _process(_delta: float) -> void:
	if not is_instance_valid(_hover_source) or not _hover_source.is_visible_in_tree():
		_clear_card_hover()
		return
	_position_card_hover()


func _position_card_hover() -> void:
	var bounds := get_viewport_rect().grow(-12.0)
	var source_size := _hover_source.size
	var magnification := minf(_hover_zoom, minf(bounds.size.x / source_size.x, bounds.size.y / source_size.y))
	var preview_size := source_size * magnification
	var transform := _hover_source.get_global_transform_with_canvas()
	var center := transform * (source_size * 0.5)
	var origin := center - preview_size * 0.5
	if _hover_bottom_aligned:
		origin.y = center.y + source_size.y * 0.5 - preview_size.y
	_hover_face.size = preview_size
	_hover_face.position = origin.clamp(bounds.position, bounds.end - preview_size)
	%HoverBackdrop.position = _hover_face.position + Vector2(3, 3)
	%HoverBackdrop.size = preview_size - Vector2(6, 6)


func _hide_card_hover(source: Control) -> void:
	if _hover_source == source:
		_clear_card_hover()


func _clear_card_hover() -> void:
	%HoverBackdrop.hide()
	if is_instance_valid(_hover_face):
		_hover_face.hide()
		_hover_face.queue_free()
	_hover_face = null
	_hover_source = null
	set_process(false)
