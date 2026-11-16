@tool
class_name GameController
extends Node

signal state_changed(snapshot: Dictionary)
signal game_finished(result: GameState.Result)

# 指定此场景使用的静态规则与初始牌组 Resource。
@export var game_rules_data: GameRulesData

var _game_state: GameState
var _turn_manager := TurnManager.new()


func start_game() -> void:
	_game_state = GameState.new()
	_game_state.begin(game_rules_data)
	if _game_state.current_phase == TurnManager.Phase.DRAW and game_rules_data != null:
		_game_state.draw_cards(game_rules_data.player_draw_count)
	_emit_state()
	_log_current_phase()


func advance_phase() -> bool:
	if _game_state == null or _game_state.is_finished():
		return false

	var previous_phase: int = _game_state.current_phase
	var next_phase: int = _turn_manager.get_next_phase(previous_phase)
	if next_phase < 0:
		push_error("无法推进回合：当前阶段无效。")
		return false

	if previous_phase == TurnManager.Phase.DISCARD:
		_game_state.turn_number += 1
	if previous_phase == TurnManager.Phase.PLAYER_ACTION:
		_game_state.discard_hand_and_played_cards()
	_game_state.current_phase = next_phase
	if next_phase == TurnManager.Phase.DRAW and game_rules_data != null:
		_game_state.draw_cards(game_rules_data.player_draw_count)
	_emit_state()
	_log_current_phase()
	return true


func play_card(card_instance: PlayerCardInstance) -> bool:
	if _game_state == null or _game_state.is_finished():
		return false
	if _game_state.current_phase != TurnManager.Phase.PLAYER_ACTION:
		return false
	if not _game_state.play_card(card_instance):
		return false
	_emit_state()
	return true


func finish_game(result: GameState.Result) -> bool:
	if _game_state == null or not _game_state.finish(result):
		return false
	_emit_state()
	game_finished.emit(result)
	return true


func get_snapshot() -> Dictionary:
	if _game_state == null:
		return {}
	return _game_state.make_snapshot()


func get_phase_name_key(phase: int) -> StringName:
	return _turn_manager.get_phase_name_key(phase)


func is_game_over() -> bool:
	return _game_state != null and _game_state.is_finished()


func _emit_state() -> void:
	state_changed.emit(_game_state.make_snapshot())


func _log_current_phase() -> void:
	print("回合%d：%s" % [
		_game_state.turn_number,
		_turn_manager.get_phase_debug_name(_game_state.current_phase),
	])
