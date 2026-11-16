@tool
class_name GameController
extends Node

signal state_changed(snapshot: Dictionary)
signal game_finished(result: GameState.Result)

var _game_state: GameState
var _turn_manager := TurnManager.new()


func start_game(rules_data: GameRulesData = null) -> void:
	_game_state = GameState.new()
	_game_state.begin(rules_data)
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
	_game_state.current_phase = next_phase
	_emit_state()
	_log_current_phase()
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
