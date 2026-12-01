extends Control

const ASSISTANT_VIEW := preload("res://scenes/ui/assistant_view.tscn")
const PLAYER_CARD_VIEW_SCENE: PackedScene = preload("res://scenes/ui/player_card_view.tscn")
const ART_CARD_FACE_SCENE: PackedScene = preload("res://scenes/ui/art_card_face.tscn")
const CARD_ROW_SCROLL = preload("res://scripts/game/card_row_scroll.gd")
const HOVER_KEYWORD_GAP := 12.0
const RITUAL_ICON := preload("res://assets/art/card/icon/ritual.png")
const INVESTIGATION_ICON := preload("res://assets/art/card/icon/investigation.png")
const INVESTIGATION_CARD_BACK := preload("res://assets/art/card/background/investigator_card_back.png")

## 开启后，本场景启动时直接进入教程。普通对局场景关闭，教程入口场景开启。
@export var start_with_tutorial := false

enum ResourceDisplay { OVERLAY, ICON_THEN_NUMBER, NUMBER_THEN_ICON }
enum ResourceFeedback { PULSE, FLIGHT }

## 开启后，出牌区和无限供应区有插画的小卡只显示插画，悬停仍显示完整卡面。
@export var illustration_only_small_cards: bool = false
## 插画悬停时过渡到完整卡面所用秒数，0 为立即切换。
@export_range(0.0, 0.5, 0.01) var small_card_hover_duration: float = 0.20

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
## 调查行动卡的悬停尺寸倍率，建议 1.35–1.75。
@export_range(1.0, 3.0, 0.05) var action_hover_zoom: float = 1.6
## 抽牌堆、弃牌堆和永久删除牌堆的悬停放大倍率，1 表示关闭放大。
@export_range(1.0, 3.0, 0.05) var pile_hover_zoom: float = 2.0
## 牺牲、弃牌等选牌窗口中，候选卡牌的悬停放大倍率。范围 1 至 3，1 关闭放大。
@export_range(1.0, 3.0, 0.05) var selection_hover_zoom: float = 2.0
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

@export_group("出牌反馈")
## 单张牌从手牌飞到出牌区或知识区所用的秒数，数值越小越快。
@export_range(0.08, 0.60, 0.01) var play_flight_duration: float = 0.20
## 卡牌落位音效的增益（分贝），数值越低越轻。
@export_range(-40.0, 0.0, 1.0) var play_sound_volume_db: float = -14.0
## 成功击败调查员或目击者时的音量（dB），数值越低越轻。
@export_range(-40.0, 0.0, 1.0) var investigator_defeat_sound_volume_db: float = -12.0:
	set(value):
		investigator_defeat_sound_volume_db = value
		if is_node_ready():
			%InvestigatorDefeatSound.volume_db = value

@export_group("购牌动画")
## 购入卡牌从市场飞到弃牌堆所用的秒数，数值越小越快。
@export_range(0.10, 0.90, 0.01) var purchase_flight_duration: float = 0.42
## 轨迹中点比直线路径抬高的布局像素数，数值越大弧线越高。
@export_range(0.0, 420.0, 1.0) var purchase_arc_height: float = 235.0
## 购入卡牌飞行期间累计旋转的角度（度），方向随飞行方向变化。
@export_range(0.0, 180.0, 1.0) var purchase_rotation_degrees: float = 34.0
## 飞抵弃牌堆时的卡牌尺寸倍率，1 表示保持原大小。
@export_range(0.10, 1.0, 0.01) var purchase_end_scale: float = 0.30

@export_group("牌堆动画")
## 教徒牌库翻牌并补入市场的时长（秒）。
@export_range(0.10, 0.90, 0.01) var market_reveal_duration: float = 0.35
## 市场补牌轨迹中点向下偏离直线的距离（布局像素）。
@export_range(0.0, 240.0, 1.0) var market_reveal_arc: float = 75.0
## 被献祭的牌沿直线飞向永久删除区的时长（秒）。
@export_range(0.10, 0.90, 0.01) var sacrifice_flight_duration: float = 0.32

@export_group("调查翻牌展示")
## 调查牌在画面中央停留的秒数，0 表示飞到中央后立即离开。
@export_range(0.0, 8.0, 0.1) var investigation_reveal_hold: float = 2.0
## 调查牌从牌组飞到中央或从中央飞向槽位的单段时长（秒）。
@export_range(0.10, 0.90, 0.01) var investigation_reveal_travel: float = 0.32
## 调查牌入槽时轨迹中点向下偏离直线的距离（布局像素）。
@export_range(0.0, 240.0, 1.0) var investigation_reveal_arc: float = 95.0

@export_group("结算与行动提示")
## 获得资源时的视觉提示。默认放大资源区的图标，也可切换为出牌时的飞行图标。
@export var resource_feedback_mode: ResourceFeedback = ResourceFeedback.PULSE:
	set(value):
		resource_feedback_mode = value
		if is_node_ready():
			_clear_resource_pulses()
## 资源图标短暂放大时的最大倍率，1 表示保持原大小。
@export_range(1.0, 2.0, 0.05) var resource_pulse_scale: float = 1.35
## 资源图标从放大到复原的完整时长，单位为秒。
@export_range(0.10, 0.80, 0.01) var resource_pulse_duration: float = 0.28
## 获得智慧或力量时，图标飞向对应资源图标所用的秒数。
@export_range(0.10, 1.20, 0.01) var resource_feedback_duration: float = 0.38
## 购买获得仪式进度时，图标飞向仪式进度条底部所用的秒数。
@export_range(0.10, 1.50, 0.01) var ritual_feedback_duration: float = 0.68
## 进度图标和调查卡背飞行轨迹中点的抬高距离（布局像素），0 表示直线。
@export_range(0.0, 360.0, 1.0) var ritual_feedback_arc: float = 185.0
## 行动卡增加调查进度时，图标飞行所用的秒数。
@export_range(0.10, 1.50, 0.01) var investigation_feedback_duration: float = 0.52
## 回合末，每个调查进度来源的图标飞行所用的秒数。
@export_range(0.10, 1.50, 0.01) var round_end_investigation_feedback_duration: float = 0.28
## 回合末调查结算完成后到下一回合抽牌前的停顿（秒），0 表示立即开始。
@export_range(0.0, 3.0, 0.01) var round_transition_delay: float = 0.55:
	set(value):
		round_transition_delay = value
		if is_node_ready():
			game_controller.round_transition_delay = value
## 调查员加入玩家牌堆时，每张调查卡背的飞行时长（秒）。
@export_range(0.10, 1.50, 0.01) var investigator_added_card_flight_duration: float = 0.36
## 飞行图标与调查卡背的尺寸上限，单位为布局像素。
@export_range(16.0, 100.0, 1.0) var feedback_icon_size: float = 50.0
## 可购买卡牌的边框光晕颜色，透明度为 0 时隐藏。
@export var purchase_glow_color := Color(0.36, 0.66, 1.0, 0.96)
## 可击败卡牌的边框光晕颜色，透明度为 0 时隐藏。
@export var defeat_glow_color := Color(1.0, 0.43, 0.32, 0.84)

@export_group("玩家牌堆查看")
## 抽牌堆窗口的卡牌 ID 展示顺序。从上到下按设计文档填写，未列出的 ID 排在末尾，不改变实际抽牌顺序。
@export var draw_pile_card_order: Array[StringName] = []

var _hover_source: Control
var _hover_face: Control
var _hover_zoom: float
var _hover_bottom_aligned: bool
var _hover_illustration: TextureRect
var _hover_progress := 1.0
var _hover_transition: Tween
var _pending_draws: Array[PlayerCardInstance] = []
var _cards_in_flight: Dictionary[PlayerCardInstance, int] = {}
var _draw_tweens: Dictionary[Node2D, Tween] = {}
var _hand_views: Dictionary[PlayerCardInstance, PlayerCardView] = {}
var _played_views: Dictionary[PlayerCardInstance, PlayerCardView] = {}
var _pending_plays: Dictionary[PlayerCardInstance, Dictionary] = {}
var _play_flights: Dictionary[PlayerCardInstance, Dictionary] = {}
var _offer_views: Dictionary[int, PlayerCardView] = {}
var _purchase_flights: Dictionary[Control, Tween] = {}
var _feedback_flights: Dictionary[TextureRect, Tween] = {}
var _feedback_rng := RandomNumberGenerator.new()
var _investigation_gain_in_flight := false
var _resource_pulses: Dictionary[TextureRect, Tween] = {}
var _last_purchased_card: PlayerCardInstance
var _last_purchase_position: Vector2
var _market_slots_seen: Array = []
var _market_reveals: Dictionary[PlayerCardInstance, bool] = {}
var _removed_cards: Array[PlayerCardInstance] = []
var _investigation_presented_turn := 0
var _investigation_sequence: Tween
var _investigation_face: Control
var _investigation_destination: Control
var _options_confirmation_key: String
var _options_confirmation_source: Button
var _options_confirmation_action: Callable

@onready var wisdom_label: Label = %WisdomLabel
@onready var strength_label: Label = %StrengthLabel
@onready var draw_pile_back_label: Label = %DrawPileBackLabel
@onready var draw_pile_back: TextureRect = %DrawPileBack
@onready var draw_flight_layer: Node2D = %DrawFlightLayer
@onready var draw_sound: AudioStreamPlayer = %DrawSound
@onready var play_flight_layer: Control = %PlayFlightLayer
@onready var play_sound: AudioStreamPlayer = %PlaySound
@onready var draw_pile_count_label: Label = %DrawPileCountLabel
@onready var played_cards_container: HBoxContainer = %PlayedCardsContainer
@onready var played_scroll: CARD_ROW_SCROLL = %PlayedScroll
@onready var knowledge_cards_container: HBoxContainer = %KnowledgeCardsContainer
@onready var knowledge_scroll: CARD_ROW_SCROLL = %KnowledgeScroll
@onready var discard_pile_back_label: Label = %DiscardPileBackLabel
@onready var discard_pile_back: TextureRect = %DiscardPileBack
@onready var discard_pile_count_label: Label = %DiscardPileCountLabel
@onready var hand_cards_container: Container = %HandCardsContainer
@onready var play_all_button: Button = %PlayAllButton
@onready var advance_button: Button = %AdvanceButton
@onready var options_button: Button = %OptionsButton
@onready var _board_hover_layer: int = %HoverCanvas.layer
@onready var game_controller: GameController = %GameController

var _match_goal := 0
var _match_investigation_offset := 0
var _match_setup_source: Button


func configure_match(goal: int, investigation_offset: int) -> void:
	_match_goal = goal
	_match_investigation_offset = investigation_offset


func _ready() -> void:
	get_node("/root/BackgroundMusic").set_menu_mode(false)
	set_process(false)
	_refresh_resource_display()
	_refresh_static_text()
	%InvestigationPanel.configure_hover(_bind_card_hover, investigator_hover_zoom, action_hover_zoom)
	game_controller.state_changed.connect(_on_game_state_changed)
	game_controller.cards_drawn.connect(_on_cards_drawn)
	game_controller.card_sacrificed.connect(_on_card_sacrificed)
	game_controller.card_played.connect(_on_card_played)
	game_controller.market_card_bought.connect(_on_market_card_bought)
	game_controller.purchase_ritual_gained.connect(_on_purchase_ritual_gained)
	game_controller.ritual_progress_gained.connect(%RitualGainSound.play)
	game_controller.investigation_progress_gained.connect(%InvestigationGainSound.play)
	game_controller.investigator_defeated.connect(%InvestigatorDefeatSound.play)
	game_controller.play_resources_gained.connect(_on_play_resources_gained)
	game_controller.player_resource_gained.connect(_on_player_resource_gained)
	game_controller.investigator_cards_added.connect(_on_investigator_cards_added)
	draw_sound.volume_db = draw_sound_volume_db
	play_sound.volume_db = play_sound_volume_db
	%InvestigatorDefeatSound.volume_db = investigator_defeat_sound_volume_db
	play_all_button.pressed.connect(_on_play_all_button_pressed)
	advance_button.pressed.connect(_on_advance_button_pressed)
	# 回合结束确认也借用此菜单，按弹窗来源决定是否播放点击音效。
	var click_audio := get_node("/root/UIClickAudio")
	options_button.pressed.connect(click_audio.play)
	click_audio.bind_menu_buttons(%OptionsList)
	click_audio.bind_menu_buttons(%OptionsConfirmation, func() -> bool:
		return _options_confirmation_source != advance_button
	)
	options_button.pressed.connect(_open_options)
	%ResumeButton.pressed.connect(_close_options)
	%ToggleTutorialButton.pressed.connect(_request_tutorial_confirmation)
	%OptionsRestartButton.pressed.connect(_on_options_restart_pressed)
	%MatchSetup.confirmed.connect(_restart_configured_match)
	%MatchSetup.cancelled.connect(_cancel_match_setup)
	%BackToMenuButton.pressed.connect(_show_options_confirmation.bind(
		"UI_CONFIRM_BACK_TO_MENU", %BackToMenuButton, _on_back_button_pressed
	))
	%OptionsConfirmButton.pressed.connect(_confirm_options_action)
	%OptionsReturnButton.pressed.connect(_return_to_options)
	%InvestigationPanel.defeat_requested.connect(_on_defeat_investigator_requested)
	%ResultPanel.restart_requested.connect(_on_restart_requested)
	%ResultPanel.menu_requested.connect(_on_back_button_pressed)
	%CardSelectionPanel.confirmed.connect(_on_card_selection_confirmed)
	%CardSelectionPanel.candidate_card_added.connect(_on_selection_card_added)
	var candidate_scroll: ScrollContainer = %CardSelectionPanel.get_node("%CandidateScroll")
	candidate_scroll.get_v_scroll_bar().value_changed.connect(func(_value: float):
		if is_instance_valid(_hover_source) and %CardSelectionPanel.is_ancestor_of(_hover_source):
			_clear_card_hover()
	)
	%TutorialConfirm.pressed.connect(game_controller.confirm_tutorial_page)
	%RemovedPile.get_node("Inspect").pressed.connect(_show_removed_pile)
	%DrawPileInspect.pressed.connect(_show_player_draw_pile)
	%DiscardPileInspect.pressed.connect(_show_player_discard_pile)
	%Body.get_node("Close").pressed.connect(%PileViewer.hide)
	%PileViewer.visibility_changed.connect(_on_pile_viewer_visibility_changed)
	var pile_scroll: ScrollContainer = %Body.get_node("Scroll")
	pile_scroll.get_v_scroll_bar().value_changed.connect(func(_value: float): _clear_card_hover())
	_bind_pile_label(%CultistDeck, %CultistDeck.get_node("Count"))
	_bind_pile_label(%RemovedPile.get_node("Inspect"), %RemovedPile.get_node("Count"))
	for pile_name in ["Draw", "Discard", "InvestigatorDraw", "InvestigatorDiscard"]:
		var pile := %InvestigationPanel.get_node("Piles/" + pile_name) as Control
		_bind_pile_label(pile, pile.get_node("Count"))
	%MarketBackdrop.resized.connect(_resize_market_cards)
	played_scroll.get_parent_control().resized.connect(_resize_played_zone.bind(played_scroll, played_cards_container))
	knowledge_scroll.get_parent_control().resized.connect(_resize_played_zone.bind(knowledge_scroll, knowledge_cards_container))
	played_scroll.drag_started.connect(_clear_card_hover)
	knowledge_scroll.drag_started.connect(_clear_card_hover)
	game_controller.animate_investigation_progress = true
	game_controller.round_transition_delay = round_transition_delay
	game_controller.start_game(start_with_tutorial, _match_goal, _match_investigation_offset)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_static_text()
		if is_instance_valid(_hover_face):
			_refresh_hover_keyword_help()
		# 语言变化只重新渲染当前快照，保留卡牌节点、焦点和选牌进度。
		var snapshot := game_controller.get_snapshot()
		if not snapshot.is_empty():
			_on_game_state_changed(snapshot, false)


func _refresh_static_text() -> void:
	draw_pile_back_label.text = tr("UI_CARD_BACK")
	discard_pile_back_label.text = tr("UI_CARD_BACK")
	play_all_button.text = tr("UI_PLAY_ALL_CARDS")
	advance_button.text = tr("UI_END_TURN")
	options_button.text = tr("UI_OPTIONS")
	%ResumeButton.text = tr("UI_RESUME_GAME")
	%OptionsRestartButton.text = tr("UI_RESTART_GAME")
	%BackToMenuButton.text = tr("UI_BACK_TO_MENU")
	%OptionsConfirmButton.text = tr("UI_OPTIONS_CONFIRM")
	%OptionsReturnButton.text = tr("UI_OPTIONS_RETURN")
	if not _options_confirmation_key.is_empty():
		%OptionsConfirmText.text = tr(_options_confirmation_key)
	_refresh_tutorial_option()
	%InvestigationTitle.text = tr("UI_INVESTIGATION_PROGRESS")
	%RitualTitle.text = tr("UI_RITUAL_PROGRESS")


func _on_game_state_changed(snapshot: Dictionary, rebuild_cards: bool = true) -> void:
	var tutorial_run: bool = snapshot["tutorial_run"]
	var tutorial_page: StringName = snapshot["tutorial_page"]
	var market_unlocked: bool = not tutorial_run or snapshot["turn_number"] >= 2
	%MarketBackdrop.visible = market_unlocked
	%MarketCards.visible = market_unlocked
	%CultistDeck.visible = market_unlocked
	%InvestigationPanel.visible = not tutorial_run or snapshot["turn_number"] >= 3
	_update_progress(%InvestigationProgress, %InvestigationValue, snapshot["investigation_progress"], snapshot["investigation_limit"])
	_update_progress(%RitualProgress, %RitualValue, snapshot["ritual_progress"], snapshot["ritual_victory_target"])
	var investigation: Dictionary = snapshot["investigation"]
	var can_act: bool = not snapshot["is_game_over"] and snapshot["current_phase"] == TurnManager.Phase.PLAYER_ACTION
	%InvestigationPanel.refresh(investigation, snapshot["strength"], can_act, rebuild_cards)
	_present_investigation_reveal(snapshot["turn_number"], investigation)
	var presenting: bool = %InvestigationRevealLayer.visible
	var gaining_investigation: bool = snapshot["pending_investigation_gain"] > 0
	if gaining_investigation and not presenting and not _investigation_gain_in_flight:
		_start_investigation_gain_feedback(snapshot)
	if is_instance_valid(_investigation_destination):
		_investigation_destination.modulate.a = 0.0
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
	_refresh_extra_piles(snapshot)
	if not presenting:
		%ResultPanel.refresh(snapshot)
	var selection: Dictionary = {} if presenting else snapshot["pending_selection"]
	play_all_button.disabled = presenting or gaining_investigation or tutorial_page != &"" or not can_act or snapshot["hand"].is_empty() or not selection.is_empty()
	advance_button.disabled = advance_button.disabled or presenting or gaining_investigation or tutorial_page != &""
	%CardSelectionPanel.refresh(selection)
	_refresh_tutorial_prompt(&"" if gaining_investigation else tutorial_page)
	var blocked: bool = presenting or gaining_investigation or tutorial_page != &"" or snapshot["is_game_over"] or not selection.is_empty()
	_refresh_action_glows(not blocked and can_act)
	if blocked:
		_clear_card_hover()
	$MarginContainer.process_mode = Node.PROCESS_MODE_DISABLED if blocked else Node.PROCESS_MODE_INHERIT


func _refresh_tutorial_prompt(page: StringName) -> void:
	var show_prompt: bool = page != &"" and not %InvestigationRevealLayer.visible
	if page == &"UI_TUTORIAL_MARKET" and not _market_reveals.is_empty():
		show_prompt = false
	if show_prompt:
		%TutorialText.text = tr(page).replace("\\n", "\n")
		%TutorialConfirm.text = tr("UI_TUTORIAL_CONFIRM")
	var newly_visible: bool = show_prompt and not %TutorialPrompt.visible
	%TutorialPrompt.visible = show_prompt
	if newly_visible:
		%TutorialConfirm.grab_focus()


func _present_investigation_reveal(turn: int, investigation: Dictionary) -> void:
	# latest_card 只记录本次正常结算的调查牌，满槽时跳过的调查员不会出现在这里。
	var card: InvestigationCardInstance = investigation["latest_card"]
	if turn == _investigation_presented_turn or card == null:
		return
	_cancel_investigation_reveal()
	_investigation_presented_turn = turn
	var layer: Control = %InvestigationRevealLayer
	var panel := %InvestigationPanel
	_investigation_destination = panel.reveal_destination(card)
	var source: Control = panel.reveal_origin()
	layer.show()
	_investigation_sequence = create_tween()
	_investigation_sequence.tween_callback(_show_investigation_face.bind(card))
	_investigation_sequence.tween_method(_move_investigation_face.bind(source, _investigation_destination, false), 0.0, 1.0, investigation_reveal_travel).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if investigation_reveal_hold > 0:
		_investigation_sequence.tween_interval(investigation_reveal_hold)
	_investigation_sequence.tween_method(_move_investigation_face.bind(source, _investigation_destination, true), 0.0, 1.0, investigation_reveal_travel).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_investigation_sequence.tween_callback(_finish_investigation_reveal)


func _show_investigation_face(card: InvestigationCardInstance) -> void:
	_investigation_face = ART_CARD_FACE_SCENE.instantiate() as Control
	_investigation_face.custom_minimum_size = Vector2.ZERO
	_investigation_face.setup_investigation(card.card_data)
	%InvestigationRevealLayer.add_child(_investigation_face)
	%InvestigationShade.modulate.a = 0.0


func _move_investigation_face(progress: float, source: Control, destination: Control, landing: bool) -> void:
	var layer: Control = %InvestigationRevealLayer
	var center := layer.size * 0.5
	var display_size := _card_size(minf(layer.size.y * 0.64, layer.size.x * 0.75 * 11.0 / 8.0))
	var edge := destination if landing else source
	%InvestigationShade.modulate.a = 1.0 - progress if landing else progress
	if edge == null:
		_investigation_face.modulate.a = 1.0 - progress
		return
	var to_layer := layer.get_global_transform_with_canvas().affine_inverse()
	var endpoint := to_layer * edge.get_global_transform_with_canvas() * (edge.size * 0.5)
	var mix := progress if landing else 1.0 - progress
	var position := center.lerp(endpoint, mix)
	if landing:
		position.y += sin(PI * progress) * investigation_reveal_arc
	_position_flight_face(_investigation_face, position, display_size.lerp(edge.size, mix), 0.0)


func _finish_investigation_reveal() -> void:
	_investigation_sequence = null
	_cancel_investigation_reveal()
	_on_game_state_changed(game_controller.get_snapshot(), false)


func _cancel_investigation_reveal() -> void:
	if _investigation_sequence != null:
		_investigation_sequence.kill()
		_investigation_sequence = null
	if is_instance_valid(_investigation_face):
		_investigation_face.queue_free()
		_investigation_face = null
	if is_instance_valid(_investigation_destination):
		_investigation_destination.modulate.a = 1.0
	_investigation_destination = null
	%InvestigationRevealLayer.hide()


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
		if illustration_only_small_cards and container == played_cards_container:
			card_view._art_face.set_illustration_only()
		if is_hand:
			_hand_views[card_instance] = card_view
			_set_hand_card_in_flight(card_view, _cards_in_flight.has(card_instance))
		else:
			_played_views[card_instance] = card_view
			_set_played_card_in_flight(card_view, _pending_plays.has(card_instance) or _play_flights.has(card_instance))
		_bind_card_hover(card_view, card_view.make_card_preview, hand_hover_zoom if is_hand else played_hover_zoom, is_hand, card_view._art_face.get_small_illustration())
		if can_play:
			card_view.selected.connect(_on_card_selected)
		elif container == knowledge_cards_container:
			card_view.selected.connect(game_controller.activate_knowledge)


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
			_create_flight_face(flight, cards[index])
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
	var start_size := _card_size(draw_pile_back.size.y)
	var final_size := _card_size(hand_cards_container.card_height)
	# 前两张取稍早的轨迹位置，构成逐步消散的残影，最后一张是飞行中的主体。
	for index in range(flight.get_child_count()):
		var face := flight.get_child(index) as Control
		var lag := flight.get_child_count() - 1 - index
		var sample := progress - lag * 0.13
		var travel := ease(clampf(sample, 0.0, 1.0), 0.65)
		_position_flight_face(face, start.lerp(end, travel), start_size.lerp(final_size, travel), lerpf(0.0, target_transform.get_rotation(), travel))
		if lag == 0:
			face.modulate.a = lerpf(draw_start_opacity, 1.0, progress)
		else:
			face.modulate.a = smoothstep(0.0, 0.12, sample) * (1.0 - progress) * 0.55 / lag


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


func _on_card_played(card: PlayerCardInstance) -> void:
	# 出牌后的状态刷新会重建手牌，先记录手牌原来的位置和角度。
	var source: Control = _hand_views.get(card, hand_cards_container)
	var to_layer := play_flight_layer.get_global_transform_with_canvas().affine_inverse()
	var transform := to_layer * source.get_global_transform_with_canvas()
	if _pending_plays.is_empty():
		_start_play_flights.call_deferred()
	_pending_plays[card] = {
		"center": transform * (source.size * 0.5),
		"size": _card_size(hand_cards_container.card_height),
		"rotation": transform.get_rotation(),
	}


func _start_play_flights() -> void:
	var plays := _pending_plays
	_pending_plays = {}
	var stagger := minf(0.045, play_flight_duration * 2.0 / maxi(plays.size() - 1, 1))
	var delay := 0.0
	for card: PlayerCardInstance in plays:
		if _play_flights.has(card):
			# 快速结束回合后可能再次抽到并打出同一个实体。
			_play_flights[card]["tween"].kill()
			_play_flights[card]["face"].queue_free()
		var face := _create_flight_face(play_flight_layer, card)
		face.hide()
		var tween := create_tween()
		_play_flights[card] = plays[card]
		_play_flights[card]["tween"] = tween
		_play_flights[card]["face"] = face
		if delay > 0.0:
			tween.tween_interval(delay)
		tween.tween_callback(face.show)
		tween.tween_method(_update_play_flight.bind(face, card, plays[card]), 0.0, 1.0, play_flight_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_callback(_finish_play_flight.bind(face, card))
		delay += stagger


func _update_play_flight(progress: float, face: Control, card: PlayerCardInstance, origin: Dictionary) -> void:
	var zone := knowledge_scroll if card.card_data.is_knowledge else played_scroll
	var to_layer := play_flight_layer.get_global_transform_with_canvas().affine_inverse()
	var zone_bounds := to_layer * zone.get_global_rect()
	var destination := zone_bounds.get_center()
	var destination_size := _card_size(zone_bounds.size.y)
	if _played_views.has(card):
		var view := _played_views[card]
		destination_size = view.size
		destination = to_layer * view.get_global_transform_with_canvas() * (view.size * 0.5)
		# 连续打出多张牌时，先飞到可见范围，避免飞到滚动区外。
		var half_width := minf(view.size.x, zone_bounds.size.x) * 0.5
		destination.x = clampf(destination.x, zone_bounds.position.x + half_width, zone_bounds.end.x - half_width)
	var start_center: Vector2 = origin["center"]
	var start_size: Vector2 = origin["size"]
	_position_flight_face(face, start_center.lerp(destination, progress), start_size.lerp(destination_size, progress), lerpf(origin["rotation"], 0.0, progress))


func _create_flight_face(layer: Node, card: PlayerCardInstance, quote: Dictionary = {}) -> Control:
	var face := ART_CARD_FACE_SCENE.instantiate() as Control
	face.custom_minimum_size = Vector2.ZERO
	layer.add_child(face)
	face.setup(card.card_data, quote)
	return face


func _position_flight_face(face: Control, center: Vector2, dimensions: Vector2, angle: float) -> void:
	face.size = dimensions
	face.pivot_offset = face.size * 0.5
	face.position = center - face.pivot_offset
	face.rotation = angle


func _on_market_card_bought(index: int, card: PlayerCardInstance) -> void:
	_last_purchased_card = null
	var source := _offer_views.get(index) as PlayerCardView
	if source == null or source._card_instance != card:
		return
	_clear_card_hover()
	var to_layer := play_flight_layer.get_global_transform_with_canvas().affine_inverse()
	var start := to_layer * source.get_global_transform_with_canvas() * (source.size * 0.5)
	_last_purchased_card = card
	_last_purchase_position = source.get_global_transform_with_canvas() * (source.size * 0.5)
	var face := _create_flight_face(play_flight_layer, card, source._market_quote)
	_update_purchase_flight(0.0, face, start, source.size)
	var tween := create_tween()
	_purchase_flights[face] = tween
	tween.tween_method(_update_purchase_flight.bind(face, start, source.size), 0.0, 1.0, purchase_flight_duration)
	tween.tween_callback(_finish_purchase_flight.bind(face))


func _on_purchase_ritual_gained(card: PlayerCardInstance) -> void:
	if card != _last_purchased_card:
		return
	var bar: Control = %RitualProgress
	_start_icon_feedback(RITUAL_ICON, _last_purchase_position, bar, Vector2(0.5, 1.0), ritual_feedback_duration, ritual_feedback_arc)


func _on_play_resources_gained(card: PlayerCardInstance, wisdom: bool, strength: bool) -> void:
	if resource_feedback_mode != ResourceFeedback.FLIGHT:
		return
	var play: Dictionary = _pending_plays.get(card, _play_flights.get(card, {}))
	if not play.is_empty():
		play["wisdom"] = wisdom or play.get("wisdom", false)
		play["strength"] = strength or play.get("strength", false)
		return
	var zone := knowledge_scroll if card.card_data.is_knowledge else played_scroll
	var source: Control = _played_views.get(card, zone)
	var center := source.get_global_transform_with_canvas() * (source.size * 0.5)
	_launch_play_resource_icons(center.clamp(zone.get_global_rect().position, zone.get_global_rect().end), wisdom, strength)


func _launch_play_resource_icons(start: Vector2, wisdom: bool, strength: bool) -> void:
	if resource_feedback_mode != ResourceFeedback.FLIGHT:
		return
	if wisdom:
		_start_icon_feedback(%WisdomIcon.texture, start, %WisdomIcon, Vector2(0.5, 0.5), resource_feedback_duration)
	if strength:
		_start_icon_feedback(%StrengthIcon.texture, start, %StrengthIcon, Vector2(0.5, 0.5), resource_feedback_duration)


func _on_player_resource_gained(resource: EffectData.EffectType) -> void:
	if resource_feedback_mode != ResourceFeedback.PULSE:
		return
	var icon: TextureRect = %WisdomIcon if resource == EffectData.EffectType.GAIN_WISDOM else %StrengthIcon
	# 单独缩放图标副本，让容器继续管理原图标的尺寸，数字和相邻图标无需移动。
	var pulse := icon.get_node_or_null("Pulse") as TextureRect
	if pulse == null:
		pulse = TextureRect.new()
		pulse.name = "Pulse"
		pulse.texture = icon.texture
		pulse.expand_mode = icon.expand_mode
		pulse.stretch_mode = icon.stretch_mode
		pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.add_child(pulse)
		pulse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.self_modulate.a = 0.0
	pulse.pivot_offset = icon.size * 0.5
	if _resource_pulses.has(icon):
		_resource_pulses[icon].kill()
	var tween := create_tween()
	_resource_pulses[icon] = tween
	tween.tween_property(pulse, "scale", Vector2.ONE * resource_pulse_scale, resource_pulse_duration * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(pulse, "scale", Vector2.ONE, resource_pulse_duration * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_finish_resource_pulse.bind(icon))


func _finish_resource_pulse(icon: TextureRect) -> void:
	_resource_pulses.erase(icon)
	var pulse := icon.get_node("Pulse")
	icon.remove_child(pulse)
	pulse.queue_free()
	icon.self_modulate.a = 1.0


func _clear_resource_pulses() -> void:
	for icon in _resource_pulses.keys():
		_resource_pulses[icon].kill()
		_finish_resource_pulse(icon)


func _start_investigation_gain_feedback(snapshot: Dictionary) -> void:
	_investigation_gain_in_flight = true
	var source: Control = %InvestigationPanel.progress_origin(snapshot["investigation_gain_slot"])
	var start := source.get_global_transform_with_canvas() * (source.size * 0.5)
	var duration := round_end_investigation_feedback_duration if snapshot["current_phase"] == TurnManager.Phase.DISCARD else investigation_feedback_duration
	_start_icon_feedback(INVESTIGATION_ICON, start, %InvestigationProgress, Vector2(0.5, 1.0), duration, ritual_feedback_arc, _finish_investigation_gain_feedback)


func _finish_investigation_gain_feedback() -> void:
	_investigation_gain_in_flight = false
	game_controller.complete_investigation_gain()


func _on_investigator_cards_added(slot: int, amount: int, into_deck: bool) -> void:
	var source: Control = %InvestigationPanel.progress_origin(slot)
	var start := source.get_global_transform_with_canvas() * (source.size * 0.5)
	var target := draw_pile_back if into_deck else discard_pile_back
	for index in range(amount):
		var angle := deg_to_rad(_feedback_rng.randf_range(-45.0, 45.0))
		_start_icon_feedback(INVESTIGATION_CARD_BACK, start, target, Vector2(0.5, 0.5), investigator_added_card_flight_duration, ritual_feedback_arc, Callable(), angle, index * 0.04)


func _start_icon_feedback(texture: Texture2D, start: Vector2, target: Control, anchor: Vector2, duration: float, arc: float = 0.0, landed: Callable = Callable(), angle: float = 0.0, delay: float = 0.0) -> void:
	var layer: Control = %IconFeedbackLayer
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2.ONE * feedback_icon_size
	layer.add_child(icon)
	icon.pivot_offset = icon.size * 0.5
	var update := func(progress: float) -> void:
		var end := target.get_global_transform_with_canvas() * (target.size * anchor)
		var center := start.lerp(end, progress) - Vector2(0.0, sin(PI * progress) * arc)
		icon.position = layer.get_global_transform_with_canvas().affine_inverse() * center - icon.size * 0.5
		icon.rotation = angle * progress
		icon.modulate.a = 1.0 - smoothstep(0.86, 1.0, progress)
	update.call(0.0)
	var tween := create_tween()
	_feedback_flights[icon] = tween
	if delay > 0.0:
		icon.hide()
		tween.tween_interval(delay)
		tween.tween_callback(icon.show)
	tween.tween_method(update, 0.0, 1.0, duration)
	tween.tween_callback(func() -> void:
		_feedback_flights.erase(icon)
		icon.queue_free()
		if landed.is_valid():
			landed.call()
	)


func _update_purchase_flight(progress: float, face: Control, start: Vector2, start_size: Vector2) -> void:
	var to_layer := play_flight_layer.get_global_transform_with_canvas().affine_inverse()
	var destination := to_layer * discard_pile_back.get_global_transform_with_canvas() * (discard_pile_back.size * 0.5)
	var center := start.lerp(destination, progress)
	center.y -= sin(progress * PI) * purchase_arc_height
	var direction := -1.0 if destination.x < start.x else 1.0
	var angle := deg_to_rad(purchase_rotation_degrees) * direction * progress
	_position_flight_face(face, center, start_size * lerpf(1.0, purchase_end_scale, progress), angle)
	face.modulate.a = 1.0 - progress


func _finish_purchase_flight(face: Control) -> void:
	_purchase_flights.erase(face)
	face.queue_free()


func _on_card_sacrificed(card: PlayerCardInstance, from_discard: bool) -> void:
	var source: Control = discard_pile_back if from_discard else _hand_views.get(card, hand_cards_container)
	var start := play_flight_layer.get_global_transform_with_canvas().affine_inverse() * source.get_global_transform_with_canvas() * (source.size * 0.5)
	var start_size := _card_size(hand_cards_container.card_height) if source == hand_cards_container else source.size
	var face := _create_flight_face(play_flight_layer, card)
	_update_sacrifice_flight(0.0, face, start, start_size)
	var tween := create_tween()
	_purchase_flights[face] = tween
	tween.tween_method(_update_sacrifice_flight.bind(face, start, start_size), 0.0, 1.0, sacrifice_flight_duration)
	tween.tween_callback(_finish_purchase_flight.bind(face))


func _update_sacrifice_flight(progress: float, face: Control, start: Vector2, start_size: Vector2) -> void:
	var pile: Control = %RemovedPile
	var destination := play_flight_layer.get_global_transform_with_canvas().affine_inverse() * pile.get_global_transform_with_canvas() * (pile.size * 0.5)
	_position_flight_face(face, start.lerp(destination, progress), start_size.lerp(pile.size, progress), 0.0)


func _start_market_reveal(index: int, card: PlayerCardInstance, view: PlayerCardView) -> void:
	_market_reveals[card] = true
	var face := _create_flight_face(play_flight_layer, card, view._market_quote)
	face.hide()
	var tween := create_tween()
	_purchase_flights[face] = tween
	tween.tween_method(_update_market_reveal.bind(face, index, card), 0.0, 1.0, market_reveal_duration)
	tween.tween_callback(_finish_market_reveal.bind(face, index, card))


func _update_market_reveal(progress: float, face: Control, index: int, card: PlayerCardInstance) -> void:
	var target := _offer_views.get(index) as PlayerCardView
	if target == null or target._card_instance != card:
		face.hide()
		return
	var pile: Control = %CultistDeck
	var to_layer := play_flight_layer.get_global_transform_with_canvas().affine_inverse()
	var start := to_layer * pile.get_global_transform_with_canvas() * (pile.size * 0.5)
	var destination := to_layer * target.get_global_transform_with_canvas() * (target.size * 0.5)
	var center := start.lerp(destination, progress)
	center.y += sin(progress * PI) * market_reveal_arc
	_position_flight_face(face, center, pile.size.lerp(target.size, progress), 0.0)
	face.show()


func _finish_market_reveal(face: Control, index: int, card: PlayerCardInstance) -> void:
	_market_reveals.erase(card)
	var target := _offer_views.get(index) as PlayerCardView
	if target != null and target._card_instance == card:
		_set_offer_in_flight(target, false)
	_finish_purchase_flight(face)
	if _market_reveals.is_empty():
		_refresh_tutorial_prompt(game_controller.get_snapshot()["tutorial_page"])


func _set_offer_in_flight(view: PlayerCardView, in_flight: bool) -> void:
	view.modulate.a = 0.0 if in_flight else 1.0
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE if in_flight else Control.MOUSE_FILTER_STOP
	view.focus_mode = Control.FOCUS_NONE if in_flight else Control.FOCUS_ALL


func _refresh_extra_piles(snapshot: Dictionary) -> void:
	var supply: int = snapshot["market"]["supply_count"]
	%CultistDeck.get_node("Count").text = tr("UI_CULTIST_DECK_COUNT") % supply
	%CultistDeck.get_node("CardBack").visible = supply > 0
	var removed: Array = snapshot["removed_cards"]
	%RemovedPile.get_node("Count").text = tr("UI_REMOVED_DECK_COUNT") % removed.size()
	if _removed_cards == removed:
		return
	_removed_cards.assign(removed)
	var button := %RemovedPile.get_node("Inspect") as Button
	var top := button.get_node("FaceLayout/ArtCardFace") as Control
	button.disabled = _removed_cards.is_empty()
	top.visible = not _removed_cards.is_empty()
	if top.visible:
		top.setup(_removed_cards.back().card_data)


func _show_removed_pile() -> void:
	var cards := _removed_cards.duplicate()
	cards.reverse()
	_show_pile(cards, "UI_REMOVED_DECK_TITLE")


func _show_player_draw_pile() -> void:
	_show_pile(game_controller.get_player_draw_pile_for_display(draw_pile_card_order), "UI_PLAYER_DRAW_PILE_TITLE", true, true)


func _show_player_discard_pile() -> void:
	_show_pile(game_controller.get_player_discard_pile_for_display(), "UI_PLAYER_DISCARD_PILE_TITLE", true)


func _show_pile(cards: Array[PlayerCardInstance], title_key: String, player_pile: bool = false, show_order_hint: bool = false) -> void:
	_clear_card_hover()
	var body: VBoxContainer = %Body
	body.get_node("Title").text = title_key
	body.get_node("Hint").visible = show_order_hint
	body.get_node("Empty").visible = cards.is_empty()
	var grid: GridContainer = %PileCards
	grid.columns = 6 if player_pile else 5
	var scroll: ScrollContainer = body.get_node("Scroll")
	# 空牌堆用提示占据内容区，避免为不可见的牌列预留两行半高度。
	scroll.visible = not cards.is_empty()
	var popup_size := Vector2i(780, 500)
	scroll.custom_minimum_size.y = 0.0
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if player_pile:
		# 滚动区固定露出两整行和第三行的上半部分。
		var card_height := 160.0
		scroll.custom_minimum_size.y = 2.5 * card_height + 2 * grid.get_theme_constant("v_separation")
		scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		popup_size = Vector2i(820, 580 if show_order_hint else 550)
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for card in cards:
		var view := PLAYER_CARD_VIEW_SCENE.instantiate() as PlayerCardView
		grid.add_child(view)
		view.setup(card, false)
		_bind_card_hover(view, view.make_card_preview, pile_hover_zoom)
	%PileViewer.popup_centered(popup_size)
	scroll.scroll_vertical = 0


func _on_pile_viewer_visibility_changed() -> void:
	_clear_card_hover()
	# PopupPanel 有自己的视口，悬停图层随窗口移动，避免被牌列滚动区裁切。
	var parent: Node = %PileViewer if %PileViewer.visible else self
	%HoverCanvas.reparent(parent, false)


func _bind_pile_label(source: Control, label: Label) -> void:
	source.mouse_entered.connect(label.show)
	source.mouse_exited.connect(label.hide)
	source.visibility_changed.connect(label.hide)


func _finish_play_flight(face: Control, card: PlayerCardInstance) -> void:
	var play: Dictionary = _play_flights[card]
	var center := face.get_global_transform_with_canvas() * (face.size * 0.5)
	_launch_play_resource_icons(center, play.get("wisdom", false), play.get("strength", false))
	_play_flights.erase(card)
	face.queue_free()
	if _played_views.has(card):
		_set_played_card_in_flight(_played_views[card], false)
	play_sound.play()


func _set_played_card_in_flight(view: PlayerCardView, in_flight: bool) -> void:
	view.modulate.a = 0.0 if in_flight else 1.0
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE if in_flight else Control.MOUSE_FILTER_PASS


func _on_card_selected(card_instance: PlayerCardInstance) -> void:
	game_controller.play_card(card_instance)


func _on_play_all_button_pressed() -> void:
	game_controller.play_all_cards()


func _on_advance_button_pressed() -> void:
	if game_controller.has_available_player_actions():
		_clear_card_hover()
		%OptionsMenu.show()
		get_tree().paused = true
		_show_options_confirmation("UI_CONFIRM_END_TURN", advance_button, _confirm_end_turn)
	else:
		game_controller.advance_phase()


func _confirm_end_turn() -> void:
	_close_options()
	game_controller.advance_phase()


func _on_back_button_pressed() -> void:
	_close_options()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _refresh_tutorial_option() -> void:
	var active: bool = game_controller.get_snapshot().get("tutorial_run", false)
	%ToggleTutorialButton.text = tr("UI_EXIT_TUTORIAL" if active else "UI_ENTER_TUTORIAL")
	%ToggleTutorialButton.disabled = not active and (
		game_controller.game_rules_data == null or game_controller.game_rules_data.tutorial_opening_deck.is_empty()
	)


func _open_options() -> void:
	_clear_card_hover()
	%PileViewer.hide()
	_refresh_tutorial_option()
	%OptionsMenu.show()
	get_tree().paused = true
	%ResumeButton.grab_focus()


func _close_options() -> void:
	if not %OptionsMenu.visible:
		return
	_reset_options_confirmation()
	%MatchSetup.hide()
	_match_setup_source = null
	%OptionsMenu.hide()
	get_tree().paused = false
	if %TutorialPrompt.visible:
		%TutorialConfirm.grab_focus()
	else:
		options_button.grab_focus()


func _request_tutorial_confirmation() -> void:
	var active: bool = game_controller.get_snapshot().get("tutorial_run", false)
	var key := "UI_CONFIRM_EXIT_TUTORIAL" if active else "UI_CONFIRM_ENTER_TUTORIAL"
	_show_options_confirmation(key, %ToggleTutorialButton, _switch_tutorial.bind(not active))


func _switch_tutorial(entering: bool) -> void:
	if entering:
		_restart_game(true)
	else:
		_open_match_setup(%ToggleTutorialButton, _match_goal, _match_investigation_offset)


func _show_options_confirmation(key: String, source: Button, action: Callable) -> void:
	_options_confirmation_key = key
	_options_confirmation_source = source
	_options_confirmation_action = action
	%OptionsConfirmText.text = tr(key)
	%OptionsList.hide()
	%OptionsConfirmation.show()
	%OptionsReturnButton.grab_focus()


func _return_to_options() -> void:
	var source := _options_confirmation_source
	if source == advance_button:
		_close_options()
	else:
		_reset_options_confirmation()
	source.grab_focus()


func _reset_options_confirmation() -> void:
	_options_confirmation_key = ""
	_options_confirmation_source = null
	_options_confirmation_action = Callable()
	%OptionsConfirmation.hide()
	%OptionsList.show()


func _confirm_options_action() -> void:
	if _options_confirmation_action.is_valid():
		_options_confirmation_action.call()


func _on_defeat_investigator_requested(assistant: AssistantInstance) -> void:
	game_controller.defeat_investigator(assistant)


func _refresh_action_glows(can_act: bool) -> void:
	for view: PlayerCardView in knowledge_cards_container.get_children():
		var available := can_act and game_controller.can_activate_knowledge(view._card_instance)
		view.disabled = not available
		_set_action_glow(view, available, purchase_glow_color, 5)
	for offer: PlayerCardView in _offer_views.values():
		_set_action_glow(offer, can_act and not offer.disabled, purchase_glow_color, 5)
	for witness in %MarketInvestigator.get_children():
		_set_action_glow(witness.card_button, can_act and not witness.card_button.disabled, defeat_glow_color)
	for button: Button in %InvestigationPanel.get_slot_buttons():
		_set_action_glow(button, can_act and button.visible and not button.disabled, defeat_glow_color)


func _set_action_glow(button: Button, enabled: bool, color: Color, border_width: int = 3) -> void:
	var glow := button.get_node_or_null("ActionGlow") as Panel
	if glow == null:
		if not enabled or color.a <= 0.0:
			return
		glow = Panel.new()
		glow.name = "ActionGlow"
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.set_border_width_all(border_width)
		style.border_color = color
		style.border_blend = true
		style.set_corner_radius_all(6)
		style.shadow_color = Color(color, color.a * 0.48)
		style.shadow_size = 8
		glow.add_theme_stylebox_override(&"panel", style)
		button.add_child(glow)
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glow.offset_left = 2.0
		glow.offset_top = 2.0
		glow.offset_right = -2.0
		glow.offset_bottom = -2.0
	glow.visible = enabled


func _refresh_market(snapshot: Dictionary, rebuild_cards: bool) -> void:
	if not rebuild_cards:
		return
	_offer_views.clear()
	var quotes: Array = snapshot["market"]["quotes"]
	_render_offers(%MarketCards, snapshot["market"]["slots"], quotes, 0, %MarketBackdrop.size.y, market_hover_zoom)
	_market_slots_seen = snapshot["market"]["slots"]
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
		if illustration_only_small_cards:
			view.card_face.set_illustration_only()
		view.defeat_requested.connect(_on_defeat_investigator_requested)
		_bind_card_hover(view.card_button, view.card_face.make_card_preview, neutral_hover_zoom, false, view.card_face.get_small_illustration())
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
		if illustration_only_small_cards and row == %NeutralCards:
			view._art_face.set_illustration_only()
		_offer_views[offset + index] = view
		if row == %MarketCards:
			var previous: PlayerCardInstance = _market_slots_seen[index] if index < _market_slots_seen.size() else null
			if previous != card:
				_start_market_reveal(index, card, view)
			_set_offer_in_flight(view, _market_reveals.has(card))
		_bind_card_hover(view, view.make_card_preview, zoom, false, view._art_face.get_small_illustration())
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


func _refresh_played_zone(scroll: CARD_ROW_SCROLL, row: HBoxContainer, cards: Array[PlayerCardInstance]) -> void:
	var displayed: Array[PlayerCardInstance] = []
	for view: PlayerCardView in row.get_children():
		displayed.append(view._card_instance)
	if displayed == cards:
		return
	for card: PlayerCardInstance in displayed:
		_played_views.erase(card)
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
	_restart_game(game_controller.get_snapshot().get("tutorial_run", false))


func _on_options_restart_pressed() -> void:
	var snapshot := game_controller.get_snapshot()
	if snapshot["tutorial_run"]:
		_restart_game(true)
		return
	var goal: int = snapshot["ritual_victory_target"]
	_open_match_setup(%OptionsRestartButton, goal, snapshot["investigation_limit"] - goal)


func _open_match_setup(source: Button, goal: int, investigation_offset: int) -> void:
	_reset_options_confirmation()
	%OptionsList.hide()
	_match_setup_source = source
	%MatchSetup.open(goal, investigation_offset)


func _cancel_match_setup() -> void:
	%MatchSetup.hide()
	%OptionsList.show()
	_match_setup_source.grab_focus()
	_match_setup_source = null


func _restart_configured_match(goal: int, investigation_offset: int) -> void:
	configure_match(goal, investigation_offset)
	_restart_game(false)


func _restart_game(tutorial: bool) -> void:
	_close_options()
	%RitualGainSound.stop()
	%InvestigationGainSound.stop()
	%InvestigatorDefeatSound.stop()
	_clear_resource_pulses()
	_cancel_investigation_reveal()
	_investigation_presented_turn = 0
	_pending_draws.clear()
	_cards_in_flight.clear()
	for flight: Node2D in _draw_tweens:
		_draw_tweens[flight].kill()
		flight.queue_free()
	_draw_tweens.clear()
	draw_sound.stop()
	_pending_plays.clear()
	for flight in _play_flights.values():
		flight["tween"].kill()
	_play_flights.clear()
	for tween in _purchase_flights.values():
		tween.kill()
	_purchase_flights.clear()
	for icon in _feedback_flights:
		_feedback_flights[icon].kill()
		icon.queue_free()
	_feedback_flights.clear()
	_investigation_gain_in_flight = false
	_last_purchased_card = null
	_market_reveals.clear()
	_market_slots_seen.clear()
	%PileViewer.hide()
	for face in play_flight_layer.get_children():
		face.queue_free()
	play_sound.stop()
	game_controller.start_game(tutorial, _match_goal, _match_investigation_offset)


func _on_card_selection_confirmed(request_id: int, cards: Array[PlayerCardInstance], options: Array[int]) -> void:
	game_controller.confirm_card_selection(request_id, cards, options)


func _card_size(height: float) -> Vector2:
	return Vector2(height * 8.0 / 11.0, height)


func _update_progress(bar: ProgressBar, label: Label, amount: int, target: int) -> void:
	bar.max_value = maxi(target, 1)
	bar.value = amount
	label.text = "%d / %d" % [amount, target] if target > 0 else str(amount)


func _on_selection_card_added(view: PlayerCardView) -> void:
	_bind_card_hover(view, func() -> Control:
		var preview := view.make_card_preview()
		var outline := view.get_node_or_null("SelectedCardOutline") as Panel
		if preview != null and outline != null:
			preview.add_child(outline.duplicate())
		return preview
	, selection_hover_zoom)


func _bind_card_hover(source: Control, make_preview: Callable, zoom: float, bottom_aligned: bool = false, illustration: TextureRect = null) -> void:
	source.tooltip_text = ""
	source.mouse_entered.connect(_show_card_hover.bind(source, make_preview, zoom, bottom_aligned, illustration))
	source.mouse_exited.connect(_hide_card_hover.bind(source))
	source.tree_exiting.connect(_hide_card_hover.bind(source))


func _show_card_hover(source: Control, make_preview: Callable, zoom: float, bottom_aligned: bool, illustration: TextureRect) -> void:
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
	if %CardSelectionPanel.is_ancestor_of(source):
		%HoverCanvas.layer = $SelectionLayer.layer + 1
	preview.custom_minimum_size = Vector2.ZERO
	%HoverLayer.add_child(preview)
	%HoverBackdrop.show()
	_refresh_hover_keyword_help()
	_hover_illustration = illustration
	if illustration != null and small_card_hover_duration > 0.0:
		illustration.self_modulate.a = 0.0
		_update_hover_transition(0.0)
		_hover_transition = create_tween()
		_hover_transition.tween_method(_update_hover_transition, 0.0, 1.0, small_card_hover_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_position_card_hover()
	set_process(true)


func _refresh_hover_keyword_help() -> void:
	var lines: PackedStringArray = _hover_face.keyword_help_entries()
	if _hover_source is PlayerCardView:
		var quote: Dictionary = _hover_source._market_quote
		var surcharge: int = quote.get("surcharge", 0)
		if surcharge > 0:
			var names := PackedStringArray()
			for key in quote.get("source_name_keys", []):
				var name_text := tr(key)
				if not names.has(name_text):
					names.append(name_text)
			var listed := tr("UI_MARKET_OTHER_EFFECTS") if names.is_empty() else tr("UI_MARKET_SOURCE_SEPARATOR").join(names)
			lines.append(tr("UI_MARKET_PRICE_NOTE") % [listed, surcharge])
	PlayerCardView.fill_help_panels(%HoverKeywordHelp, lines)
	%HoverKeywordHelp.visible = not lines.is_empty()


func _update_hover_transition(progress: float) -> void:
	_hover_progress = progress
	_hover_face.blend_hover_illustration(_hover_illustration.texture, progress)
	%HoverBackdrop.modulate.a = progress
	_position_card_hover()


func _process(_delta: float) -> void:
	if not is_instance_valid(_hover_source) or not _hover_source.is_visible_in_tree():
		_clear_card_hover()
		return
	_position_card_hover()


func _position_card_hover() -> void:
	var bounds := _hover_source.get_viewport_rect().grow(-12.0)
	var keyword_help: VBoxContainer = %HoverKeywordHelp
	var offer := _hover_source as PlayerCardView
	var help_on_left := offer != null and offer._card_instance.card_data.card_id in [&"PRIEST", &"GANGSTER"]
	var gap := 0.0
	if keyword_help.visible:
		# 卡面和提示框一起限制在屏幕内，在相应一侧预留空间。
		keyword_help.size = keyword_help.get_combined_minimum_size()
		gap = keyword_help.size.x + HOVER_KEYWORD_GAP
	var source_size := _hover_source.size
	var card_size := _card_size(source_size.y) if _hover_illustration != null else source_size
	var magnification := minf(_hover_zoom, minf((bounds.size.x - gap) / card_size.x, bounds.size.y / card_size.y))
	var preview_size := card_size * magnification
	var transform := _hover_source.get_global_transform_with_canvas()
	var center := transform * (source_size * 0.5)
	var origin := center - preview_size * 0.5
	if _hover_bottom_aligned:
		origin.y = center.y + source_size.y * 0.5 - preview_size.y
	if _hover_illustration != null and _hover_progress < 1.0:
		var art_size := _hover_illustration.texture.get_size()
		var fitted_size := art_size * minf(source_size.x / art_size.x, source_size.y / art_size.y)
		origin = (center - fitted_size * 0.5).lerp(origin, _hover_progress)
		preview_size = fitted_size.lerp(preview_size, _hover_progress)
	var left_gap := Vector2(gap, 0) if help_on_left else Vector2.ZERO
	var right_gap := Vector2.ZERO if help_on_left else Vector2(gap, 0)
	origin = origin.clamp(bounds.position + left_gap, bounds.end - preview_size - right_gap)
	var to_layer: Transform2D = %HoverLayer.get_global_transform_with_canvas().affine_inverse()
	_hover_face.size = preview_size
	var selected_outline := _hover_face.get_node_or_null("SelectedCardOutline") as Panel
	if selected_outline != null:
		selected_outline.visible = _hover_source.get_node("SelectedCardOutline").visible
	_hover_face.position = to_layer * origin
	%HoverBackdrop.position = _hover_face.position + Vector2(3, 3)
	%HoverBackdrop.size = preview_size - Vector2(6, 6)
	if keyword_help.visible:
		var help_x := origin.x - gap if help_on_left else origin.x + preview_size.x + HOVER_KEYWORD_GAP
		keyword_help.position = to_layer * Vector2(help_x, clampf(origin.y, bounds.position.y, bounds.end.y - keyword_help.size.y))


func _hide_card_hover(source: Control) -> void:
	if _hover_source == source and is_instance_valid(get_node_or_null("%HoverBackdrop")):
		_clear_card_hover()


func _clear_card_hover() -> void:
	if _hover_transition != null:
		_hover_transition.kill()
		_hover_transition = null
	%HoverBackdrop.hide()
	%HoverCanvas.layer = _board_hover_layer
	%HoverKeywordHelp.hide()
	%HoverBackdrop.modulate.a = 1.0
	if is_instance_valid(_hover_face):
		_hover_face.hide()
		_hover_face.queue_free()
	_hover_face = null
	_hover_source = null
	if is_instance_valid(_hover_illustration):
		_hover_illustration.self_modulate.a = 1.0
	_hover_illustration = null
	_hover_progress = 1.0
	set_process(false)
