extends Control

const ASSISTANT_VIEW := preload("res://scenes/ui/assistant_view.tscn")
const PLAYER_CARD_VIEW_SCENE: PackedScene = preload("res://scenes/ui/player_card_view.tscn")
const CARD_ROW_SCROLL = preload("res://scripts/game/card_row_scroll.gd")

enum ResourceDisplay { OVERLAY, ICON_THEN_NUMBER, NUMBER_THEN_ICON }

## 玩家资源的排版方式：叠放、图标在前或数字在前。
@export var player_resource_display: ResourceDisplay = ResourceDisplay.ICON_THEN_NUMBER:
	set(value):
		player_resource_display = value
		if is_node_ready():
			_refresh_resource_display()
## 玩家资源图标的边长（布局像素），不影响数字字号。
@export_range(16, 80, 1) var player_resource_icon_size: int = 60:
	set(value):
		player_resource_icon_size = value
		if is_node_ready():
			_refresh_resource_display()

## 手牌悬停尺寸倍率，1 为原尺寸，建议 2.0–2.6。
@export_range(1.0, 3.0, 0.05) var hand_hover_zoom: float = 2.4
## 市场卡悬停尺寸倍率，1 为原尺寸，建议 1.25–1.65。
@export_range(1.0, 3.0, 0.05) var market_hover_zoom: float = 1.45
## 出牌区卡牌悬停尺寸倍率，1 为原尺寸。
@export_range(1.0, 3.0, 0.05) var played_hover_zoom: float = 1.75
## 无限供应区三张卡牌共用的悬停尺寸倍率，1 为原尺寸。
@export_range(1.0, 3.0, 0.05) var neutral_hover_zoom: float = 1.65
## 留场调查员悬停尺寸倍率，1 为原尺寸，建议 1.35–1.75。
@export_range(1.0, 3.0, 0.05) var investigator_hover_zoom: float = 1.65
## 调查行动卡与调查弃牌顶牌的悬停尺寸倍率，建议 1.35–1.75。
@export_range(1.0, 3.0, 0.05) var action_hover_zoom: float = 1.6
## 右侧无限供应卡的静止高度（布局像素），宽度按 8:11 计算。
@export_range(96.0, 162.0, 1.0) var neutral_card_height: float = 154.0

@export_group("抽牌反馈")
## 单张牌从牌堆飞到手牌所用的秒数，数值越小，飞行越快。
@export_range(0.08, 0.60, 0.01) var draw_flight_duration: float = 0.22
## 同一次抽牌相邻两张的起飞间隔（秒），0 为同时出发。大批抽牌会自动缩短间隔。
@export_range(0.0, 0.10, 0.005) var draw_stagger: float = 0.035
## 飞行卡牌起始不透明度（0–1），全程逐步提高到 1。
@export_range(0.0, 1.0, 0.05) var draw_start_opacity: float = 0.15
## 抽牌音效增益（分贝），数值越低越轻；同时多张起飞时音量会叠加。
@export_range(-40.0, 0.0, 1.0) var draw_sound_volume_db: float = -14.0

var _hover_source: Control
var _hover_face: Control
var _hover_zoom: float
var _hover_bottom_aligned: bool
var _pending_draws: Array[PlayerCardInstance] = []
var _cards_in_flight: Dictionary[PlayerCardInstance, int] = {}
var _draw_tweens: Dictionary[Node2D, Tween] = {}
var _hand_views: Dictionary[PlayerCardInstance, PlayerCardView] = {}

@onready var phase_label: Label = %PhaseLabel
@onready var wisdom_label: Label = %WisdomLabel
@onready var strength_label: Label = %StrengthLabel
@onready var draw_pile_back_label: Label = %DrawPileBackLabel
@onready var draw_pile_back: TextureRect = %DrawPileBack
@onready var draw_flight_layer: Node2D = %DrawFlightLayer
@onready var draw_sound: AudioStreamPlayer = %DrawSound
@onready var draw_pile_count_label: Label = %DrawPileCountLabel
@onready var played_cards_container: HBoxContainer = %PlayedCardsContainer
@onready var played_scroll: CARD_ROW_SCROLL = %PlayedScroll
@onready var knowledge_cards_container: HBoxContainer = %KnowledgeCardsContainer
@onready var knowledge_scroll: CARD_ROW_SCROLL = %KnowledgeScroll
@onready var discard_pile_back_label: Label = %DiscardPileBackLabel
@onready var discard_pile_count_label: Label = %DiscardPileCountLabel
@onready var hand_cards_container: Container = %HandCardsContainer
@onready var play_all_button: Button = %PlayAllButton
@onready var advance_button: Button = %AdvanceButton
@onready var back_button: Button = %BackButton
@onready var game_controller: GameController = %GameController


func _ready() -> void:
	set_process(false)
	_refresh_resource_display()
	_refresh_static_text()
	%InvestigationPanel.configure_hover(_bind_card_hover, investigator_hover_zoom, action_hover_zoom)
	game_controller.state_changed.connect(_on_game_state_changed)
	game_controller.cards_drawn.connect(_on_cards_drawn)
	draw_sound.volume_db = draw_sound_volume_db
	play_all_button.pressed.connect(_on_play_all_button_pressed)
	advance_button.pressed.connect(_on_advance_button_pressed)
	back_button.pressed.connect(_on_back_button_pressed)
	%InvestigationPanel.defeat_requested.connect(_on_defeat_investigator_requested)
	%ResultPanel.restart_requested.connect(_on_restart_requested)
	%ResultPanel.menu_requested.connect(_on_back_button_pressed)
	%CardSelectionPanel.confirmed.connect(_on_card_selection_confirmed)
	%MarketBackdrop.resized.connect(_resize_market_cards)
	played_scroll.get_parent_control().resized.connect(_resize_played_zone.bind(played_scroll, played_cards_container))
	knowledge_scroll.get_parent_control().resized.connect(_resize_played_zone.bind(knowledge_scroll, knowledge_cards_container))
	played_scroll.drag_started.connect(_clear_card_hover)
	knowledge_scroll.drag_started.connect(_clear_card_hover)
	game_controller.start_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_static_text()
		# 语言变化只重新渲染当前快照，保留卡牌节点、焦点和选牌进度。
		var snapshot := game_controller.get_snapshot()
		if not snapshot.is_empty():
			_on_game_state_changed(snapshot, false)


func _refresh_static_text() -> void:
	draw_pile_back_label.text = tr("UI_CARD_BACK")
	discard_pile_back_label.text = tr("UI_CARD_BACK")
	play_all_button.text = tr("UI_PLAY_ALL_CARDS")
	advance_button.text = tr("UI_END_TURN")
	back_button.text = tr("UI_BACK_TO_MENU")
	%InvestigationTitle.text = tr("UI_INVESTIGATION_PROGRESS")
	%RitualTitle.text = tr("UI_RITUAL_PROGRESS")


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
	draw_pile_count_label.text = tr("UI_DRAW_PILE_COUNT") % snapshot["draw_pile_count"]
	discard_pile_count_label.text = tr("UI_DISCARD_PILE_COUNT") % snapshot["discard_pile_count"]
	wisdom_label.text = str(snapshot["wisdom"])
	strength_label.text = str(snapshot["strength"])
	advance_button.disabled = snapshot["is_game_over"] or snapshot["current_phase"] != TurnManager.Phase.PLAYER_ACTION
	if rebuild_cards:
		_hand_views.clear()
		_refresh_card_row(hand_cards_container, snapshot["hand"], can_act)
		_refresh_played_zones(snapshot["played_cards"])
	_refresh_market(snapshot, rebuild_cards)
	%ResultPanel.refresh(snapshot)
	var selection: Dictionary = snapshot["pending_selection"]
	play_all_button.disabled = not can_act or snapshot["hand"].is_empty() or not selection.is_empty()
	%CardSelectionPanel.refresh(selection)
	var blocked: bool = snapshot["is_game_over"] or not selection.is_empty()
	if blocked:
		_clear_card_hover()
	$MarginContainer.process_mode = Node.PROCESS_MODE_DISABLED if blocked else Node.PROCESS_MODE_INHERIT


func _refresh_resource_display() -> void:
	_layout_resource(%WisdomIcon, wisdom_label, %WisdomResource, %WisdomInline)
	_layout_resource(%StrengthIcon, strength_label, %StrengthResource, %StrengthInline)


func _layout_resource(icon: TextureRect, amount: Label, overlay: CenterContainer, inline_row: HBoxContainer) -> void:
	var is_overlay := player_resource_display == ResourceDisplay.OVERLAY
	var container: Control = overlay if is_overlay else inline_row
	icon.custom_minimum_size = Vector2.ONE * player_resource_icon_size
	if icon.get_parent() != container:
		icon.reparent(container, false)
		amount.reparent(container, false)
	inline_row.visible = not is_overlay
	var first: Control = amount if player_resource_display == ResourceDisplay.NUMBER_THEN_ICON else icon
	container.move_child(first, 0)
	amount.add_theme_color_override(&"font_outline_color", Color(0.1, 0.08, 0.08))
	amount.add_theme_constant_override(&"outline_size", 6 if is_overlay else 0)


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
		if is_hand:
			card_view.custom_minimum_size = _card_size(hand_cards_container.card_height)
		container.add_child(card_view)
		card_view.setup(card_instance, can_play)
		if is_hand:
			_hand_views[card_instance] = card_view
			_set_hand_card_in_flight(card_view, _cards_in_flight.has(card_instance))
		else:
			card_view.mouse_filter = Control.MOUSE_FILTER_PASS
		_bind_card_hover(card_view, card_view.make_card_preview, hand_hover_zoom if is_hand else played_hover_zoom, is_hand)
		if can_play:
			card_view.selected.connect(_on_card_selected)


func _on_cards_drawn(cards: Array[PlayerCardInstance]) -> void:
	if _pending_draws.is_empty():
		_start_draw_flights.call_deferred()
	for card in cards:
		_cards_in_flight[card] = _cards_in_flight.get(card, 0) + 1
	_pending_draws.append_array(cards)


func _start_draw_flights() -> void:
	var cards := _pending_draws
	_pending_draws = []
	# 单批动画的起飞跨度最多为两次飞行时长，避免大量抽牌时逐张排队太久。
	var stagger := minf(draw_stagger, 2.0 * draw_flight_duration / maxi(cards.size() - 1, 1))
	for index in range(cards.size()):
		var flight := Node2D.new()
		draw_flight_layer.add_child(flight)
		flight.hide()
		for _copy in range(3):
			var sprite := Sprite2D.new()
			sprite.texture = draw_pile_back.texture
			flight.add_child(sprite)
		var tween := create_tween()
		_draw_tweens[flight] = tween
		if index > 0 and stagger > 0.0:
			tween.tween_interval(index * stagger)
		tween.tween_callback(_begin_draw_flight.bind(flight))
		tween.tween_method(_update_draw_flight.bind(flight, cards[index]), 0.0, 1.0, draw_flight_duration)
		tween.tween_callback(_finish_draw_flight.bind(flight, cards[index]))


func _begin_draw_flight(flight: Node2D) -> void:
	flight.show()
	draw_sound.play()


func _update_draw_flight(progress: float, flight: Node2D, card: PlayerCardInstance) -> void:
	var to_layer := draw_flight_layer.get_global_transform_with_canvas().affine_inverse()
	var start := to_layer * draw_pile_back.get_global_transform_with_canvas() * (draw_pile_back.size * 0.5)
	var target: Control = _hand_views.get(card, hand_cards_container)
	var target_transform := to_layer * target.get_global_transform_with_canvas()
	var end := target_transform * (target.size * 0.5)
	var final_size := _card_size(hand_cards_container.card_height)
	var texture_size := draw_pile_back.texture.get_size()
	var start_scale := minf(draw_pile_back.size.x / texture_size.x, draw_pile_back.size.y / texture_size.y)
	var end_scale := final_size.y / texture_size.y
	# 前两张取稍早的轨迹位置，构成逐步消散的残影，最后一张是飞行中的主体。
	for index in range(flight.get_child_count()):
		var sprite := flight.get_child(index) as Sprite2D
		var lag := flight.get_child_count() - 1 - index
		var sample := progress - lag * 0.13
		var travel := ease(clampf(sample, 0.0, 1.0), 0.65)
		sprite.position = start.lerp(end, travel)
		sprite.rotation = lerpf(0.0, target_transform.get_rotation(), travel)
		sprite.scale = Vector2.ONE * lerpf(start_scale, end_scale, travel)
		if lag == 0:
			sprite.modulate.a = lerpf(draw_start_opacity, 1.0, progress)
		else:
			sprite.modulate.a = smoothstep(0.0, 0.12, sample) * (1.0 - progress) * 0.55 / lag


func _finish_draw_flight(flight: Node2D, card: PlayerCardInstance) -> void:
	_draw_tweens.erase(flight)
	flight.queue_free()
	if _cards_in_flight[card] > 1:
		_cards_in_flight[card] -= 1
		return
	_cards_in_flight.erase(card)
	if _hand_views.has(card):
		_set_hand_card_in_flight(_hand_views[card], false)


func _set_hand_card_in_flight(view: PlayerCardView, in_flight: bool) -> void:
	view.modulate.a = 0.0 if in_flight else 1.0
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE if in_flight else Control.MOUSE_FILTER_STOP
	view.focus_mode = Control.FOCUS_NONE if in_flight else Control.FOCUS_ALL


func _on_card_selected(card_instance: PlayerCardInstance) -> void:
	game_controller.play_card(card_instance)


func _on_play_all_button_pressed() -> void:
	game_controller.play_all_cards()


func _on_advance_button_pressed() -> void:
	game_controller.advance_phase()


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_defeat_investigator_requested(assistant: AssistantInstance) -> void:
	game_controller.defeat_investigator(assistant)


func _refresh_market(snapshot: Dictionary, rebuild_cards: bool) -> void:
	if not rebuild_cards:
		return
	var quotes: Array = snapshot["market"]["quotes"]
	_render_offers(%MarketCards, snapshot["market"]["slots"], quotes, 0, %MarketBackdrop.size.y, market_hover_zoom)
	var repeatable: Array = snapshot["market"]["repeatable_slots"]
	var witness: AssistantInstance = snapshot["market"]["repeatable_investigator"]
	%NeutralSupply.visible = not repeatable.is_empty() or witness != null
	for child in %MarketInvestigator.get_children():
		%MarketInvestigator.remove_child(child)
		child.queue_free()
	if witness != null:
		var view = ASSISTANT_VIEW.instantiate()
		%MarketInvestigator.add_child(view)
		view.card_button.custom_minimum_size = _card_size(neutral_card_height)
		var can_act: bool = not snapshot["is_game_over"] and snapshot["current_phase"] == TurnManager.Phase.PLAYER_ACTION
		view.setup(witness, snapshot["strength"], can_act)
		view.defeat_requested.connect(_on_defeat_investigator_requested)
		_bind_card_hover(view.card_button, view.card_face.make_card_preview, neutral_hover_zoom)
	_render_offers(%NeutralCards, repeatable, snapshot["market"]["repeatable_quotes"], quotes.size(), neutral_card_height, neutral_hover_zoom)


func _render_offers(row: BoxContainer, slots: Array, quotes: Array, offset: int, height: float, zoom: float) -> void:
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
		if row is VBoxContainer:
			view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(view)
		view.setup(card, quotes[index]["can_buy"], quotes[index])
		_bind_card_hover(view, view.make_card_preview, zoom)
		view.selected.connect(_on_market_selected.bind(offset + index))


func _refresh_played_zones(cards: Array) -> void:
	var played: Array[PlayerCardInstance] = []
	var knowledge: Array[PlayerCardInstance] = []
	for card: PlayerCardInstance in cards:
		if card.card_data != null and card.card_data.is_knowledge:
			knowledge.append(card)
		else:
			played.append(card)
	_refresh_played_zone(played_scroll, played_cards_container, played)
	_refresh_played_zone(knowledge_scroll, knowledge_cards_container, knowledge)
	%KnowledgeEmpty.visible = knowledge.is_empty()


func _refresh_played_zone(scroll: CARD_ROW_SCROLL, row: HBoxContainer, cards: Array[PlayerCardInstance]) -> void:
	var displayed: Array[PlayerCardInstance] = []
	for view: PlayerCardView in row.get_children():
		displayed.append(view._card_instance)
	if displayed == cards:
		return
	_refresh_card_row(row, cards, false)
	_resize_played_zone(scroll, row)
	if cards.any(func(card): return not displayed.has(card)):
		scroll.reveal_latest()


func _resize_played_zone(scroll: CARD_ROW_SCROLL, row: HBoxContainer) -> void:
	var count := row.get_child_count()
	var area_size := scroll.get_parent_control().size
	var height := area_size.y
	var gap := row.get_theme_constant(&"separation")
	var full_width := _card_size(height).x * count + gap * maxi(count - 1, 0)
	var needs_scroll := full_width > area_size.x
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS if needs_scroll else ScrollContainer.SCROLL_MODE_AUTO
	# 横向牌列超出区域时，为滚动条留高，避免卡牌底部被裁切。
	if needs_scroll:
		height = maxf(0.0, height - scroll.get_h_scroll_bar().get_combined_minimum_size().y)
	for card in row.get_children():
		card.custom_minimum_size = _card_size(height)


func _resize_market_cards() -> void:
	for card in %MarketCards.get_children():
		card.custom_minimum_size = _card_size(%MarketBackdrop.size.y)


func _on_market_selected(card: PlayerCardInstance, index: int) -> void:
	game_controller.buy_market_card(index, card)


func _on_restart_requested() -> void:
	_pending_draws.clear()
	_cards_in_flight.clear()
	for flight: Node2D in _draw_tweens:
		_draw_tweens[flight].kill()
		flight.queue_free()
	_draw_tweens.clear()
	draw_sound.stop()
	game_controller.start_game()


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
	if zoom <= 1.0 or not source.can_process() or played_scroll.dragging or knowledge_scroll.dragging:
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
