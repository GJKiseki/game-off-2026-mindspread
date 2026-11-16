@tool
class_name GameState
extends RefCounted

enum Result {
	NONE,
	VICTORY,
	DEFEAT,
}

var rules_data: GameRulesData
var turn_number: int = 0
var current_phase: int = TurnManager.Phase.DRAW
var result: Result = Result.NONE
var wisdom: int = 0
var strength: int = 0
var ritual_progress: int = 0
var investigation_progress: int = 0


func begin(new_rules_data: GameRulesData = null) -> void:
	rules_data = new_rules_data
	turn_number = 1
	current_phase = TurnManager.Phase.DRAW
	result = Result.NONE
	wisdom = 0
	strength = 0
	ritual_progress = 0
	investigation_progress = 0
	if rules_data != null:
		wisdom = rules_data.initial_wisdom
		strength = rules_data.initial_strength


func finish(final_result: Result) -> bool:
	if result != Result.NONE or final_result == Result.NONE:
		return false
	result = final_result
	return true


func is_finished() -> bool:
	return result != Result.NONE


func make_snapshot() -> Dictionary:
	return {
		"turn_number": turn_number,
		"current_phase": current_phase,
		"result": result,
		"is_game_over": is_finished(),
		"wisdom": wisdom,
		"strength": strength,
		"ritual_progress": ritual_progress,
		"investigation_progress": investigation_progress,
	}
