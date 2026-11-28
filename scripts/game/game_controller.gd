@tool
class_name GameController
extends Node

signal state_changed(snapshot: Dictionary)
signal game_finished(result: GameState.Result)
signal cards_drawn(cards: Array[PlayerCardInstance])
signal card_sacrificed(card: PlayerCardInstance, from_discard: bool)
signal card_played(card: PlayerCardInstance)
signal market_card_bought(index: int, card: PlayerCardInstance)
signal tutorial_completed

# 指定此场景使用的静态规则与初始牌组 Resource。
@export var game_rules_data: GameRulesData
# 开启后在调试构建的 Godot 输出面板记录对局事件。下次开局时读取此设置。
@export var log_gameplay: bool = false

var _game_state: GameState
var _turn_manager := TurnManager.new()
var _effect_resolver := EffectResolver.new()
var _finish_notified: bool = false
var _playing_all_cards: bool = false
var _tutorial_run := false
var _tutorial_page: StringName = &""


func start_game(tutorial: bool = false) -> void:
	_finish_notified = false
	_playing_all_cards = false
	_tutorial_run = tutorial and game_rules_data != null and not game_rules_data.tutorial_opening_deck.is_empty()
	_tutorial_page = &"UI_TUTORIAL_INTRO" if _tutorial_run else &""
	_game_state = GameState.new()
	_game_state.cards_drawn.connect(cards_drawn.emit)
	_game_state.card_sacrificed.connect(card_sacrificed.emit)
	_game_state.debug_log_enabled = log_gameplay and OS.is_debug_build()
	_game_state.begin(game_rules_data, _tutorial_run)
	_game_state.log_event("开始新局。初始智慧 %d，力量 %d，玩家牌库 %d 张，行动牌库 %d 张，调查员牌库 %d 张。" % [
		_game_state.wisdom, _game_state.strength, _game_state.draw_pile.size(),
		_game_state.investigation.draw_pile.size(), _game_state.investigation.investigator_draw_pile.size()
	])
	_enter_phase(TurnManager.Phase.DRAW)
	_resolve_automatic_phases()
	_emit_state()


func advance_phase() -> bool:
	if _tutorial_page != &"" or _game_state == null or _game_state.is_finished() or _game_state.has_pending_selection():
		return false

	if _game_state.current_phase != TurnManager.Phase.PLAYER_ACTION:
		return false
	_enter_phase(TurnManager.Phase.DISCARD)
	_game_state.discard_hand_and_played_cards()
	_game_state.clear_turn_resources()
	_game_state.increase_investigation_at_discard()
	_game_state.after_selection(_game_state.investigation.resolve_round_end.bind(_effect_resolver))
	_game_state.after_selection(_start_next_turn)
	_emit_state()
	return true


func _start_next_turn(state: GameState) -> void:
	state.market.clear_turn_surcharge()
	_game_state.turn_number += 1
	if _tutorial_run:
		match _game_state.turn_number:
			2:
				_game_state.market.open_tutorial_market(game_rules_data.market_pool)
				_tutorial_page = &"UI_TUTORIAL_MARKET"
			3:
				_game_state.investigation.prepare_tutorial_cards(game_rules_data.tutorial_action, game_rules_data.tutorial_investigator)
				_tutorial_page = &"UI_TUTORIAL_INVESTIGATORS"
	_enter_phase(TurnManager.Phase.DRAW)
	_resolve_automatic_phases()


func play_card(card_instance: PlayerCardInstance) -> bool:
	if not _play_hand_card(card_instance):
		return false
	_emit_state()
	return true


func play_all_cards() -> bool:
	if _playing_all_cards or not _can_play_hand_cards() or _game_state.hand.is_empty():
		return false
	_playing_all_cards = true
	_continue_playing_all_cards()
	_emit_state()
	return true


func _continue_playing_all_cards() -> void:
	if not _playing_all_cards:
		return
	# 手牌顺序与界面从左到右一致，抽到的牌会追加到右侧。
	while _can_play_hand_cards() and not _game_state.hand.is_empty():
		if not _play_hand_card(_game_state.hand[0]):
			break
	_playing_all_cards = _game_state.has_pending_selection()


func _can_play_hand_cards() -> bool:
	return (
		_game_state != null and not _game_state.is_finished()
		and _game_state.current_phase == TurnManager.Phase.PLAYER_ACTION
		and not _game_state.has_pending_selection()
		and _tutorial_page == &""
	)


func _play_hand_card(card_instance: PlayerCardInstance) -> bool:
	if not _can_play_hand_cards() or not _game_state.play_card(card_instance):
		return false
	card_played.emit(card_instance)
	_effect_resolver.resolve_play(card_instance, _game_state)
	return true


func finish_game(result: GameState.Result) -> bool:
	if _game_state == null or _game_state.has_pending_selection() or not _game_state.finish(result):
		return false
	_emit_state()
	return true


func defeat_investigator(target: AssistantInstance) -> bool:
	if _tutorial_page != &"" or _game_state == null or not _game_state.defeat_investigator(target):
		return false
	_effect_resolver.resolve_effects(target.card_data.defeat_effects, _game_state)
	_game_state.after_selection(_effect_resolver.resolve_knowledge_event.bind(KnowledgeTriggerData.Event.FIRST_DEFEAT))
	_emit_state()
	return true


func get_snapshot() -> Dictionary:
	if _game_state == null:
		return {}
	var snapshot := _game_state.make_snapshot()
	snapshot["tutorial_run"] = _tutorial_run
	snapshot["tutorial_page"] = _tutorial_page
	return snapshot


func confirm_tutorial_page() -> bool:
	if _tutorial_page == &"":
		return false
	var completed := _tutorial_page == &"UI_TUTORIAL_INVESTIGATORS"
	_tutorial_page = &"UI_TUTORIAL_PLAY" if _tutorial_page == &"UI_TUTORIAL_INTRO" else &""
	if completed:
		tutorial_completed.emit()
	_emit_state()
	return true


func buy_market_card(index: int, expected_card: PlayerCardInstance) -> bool:
	if _tutorial_page != &"" or _game_state == null or not _game_state.buy_market_card(index, expected_card, _effect_resolver):
		return false
	market_card_bought.emit(index, expected_card)
	_emit_state()
	return true


func confirm_card_selection(id: int, cards: Array[PlayerCardInstance], options: Array[int] = []) -> bool:
	if _tutorial_page != &"" or _game_state == null or not _game_state.confirm_card_selection(id, cards, options):
		return false
	if _game_state.current_phase == TurnManager.Phase.INVESTIGATOR_ACTION and not _game_state.has_pending_selection():
		_game_state.investigation.complete_revealed_action(_game_state)
	_resolve_automatic_phases()
	_continue_playing_all_cards()
	_emit_state()
	return true


func get_phase_name_key(phase: int) -> StringName:
	return _turn_manager.get_phase_name_key(phase)


func is_game_over() -> bool:
	return _game_state != null and _game_state.is_finished()


func _emit_state() -> void:
	state_changed.emit(get_snapshot())
	if _game_state.is_finished() and not _finish_notified:
		_finish_notified = true
		game_finished.emit(_game_state.result)


func _resolve_automatic_phases() -> void:
	if _game_state.is_finished() or _game_state.has_pending_selection():
		return
	if _game_state.current_phase == TurnManager.Phase.DRAW:
		var opening := _tutorial_run and _game_state.turn_number < 3
		if game_rules_data != null:
			_game_state.draw_cards(game_rules_data.tutorial_draw_count if opening else game_rules_data.player_draw_count)
		_enter_phase(TurnManager.Phase.INVESTIGATOR_ACTION)
		if not opening:
			_game_state.draw_investigator_cards_for_turn(_effect_resolver)
	if _game_state.current_phase != TurnManager.Phase.INVESTIGATOR_ACTION or _game_state.is_finished() or _game_state.has_pending_selection():
		return
	_enter_phase(TurnManager.Phase.PLAYER_ACTION)
	_effect_resolver.resolve_knowledge_event(_game_state, KnowledgeTriggerData.Event.TURN_START)


func _enter_phase(phase: TurnManager.Phase) -> void:
	_game_state.current_phase = phase
	_game_state.log_event(_turn_manager.get_phase_debug_name(phase))
