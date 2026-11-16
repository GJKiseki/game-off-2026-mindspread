@tool
class_name TurnManager
extends RefCounted

enum Phase {
	DRAW,
	INVESTIGATOR_ACTION,
	PLAYER_ACTION,
	DISCARD,
}

const PHASE_ORDER := [
	Phase.DRAW,
	Phase.INVESTIGATOR_ACTION,
	Phase.PLAYER_ACTION,
	Phase.DISCARD,
]

const PHASE_NAME_KEYS := {
	Phase.DRAW: &"UI_PHASE_DRAW",
	Phase.INVESTIGATOR_ACTION: &"UI_PHASE_INVESTIGATOR_ACTION",
	Phase.PLAYER_ACTION: &"UI_PHASE_PLAYER_ACTION",
	Phase.DISCARD: &"UI_PHASE_DISCARD",
}

const PHASE_DEBUG_NAMES := {
	Phase.DRAW: "抽牌阶段",
	Phase.INVESTIGATOR_ACTION: "调查员行动阶段",
	Phase.PLAYER_ACTION: "玩家行动阶段",
	Phase.DISCARD: "弃牌阶段",
}


func get_next_phase(current_phase: int) -> int:
	var phase_index: int = PHASE_ORDER.find(current_phase)
	if phase_index < 0:
		return -1
	return PHASE_ORDER[(phase_index + 1) % PHASE_ORDER.size()]


func get_phase_name_key(phase: int) -> StringName:
	return PHASE_NAME_KEYS.get(phase, &"UI_PHASE_UNKNOWN")


func get_phase_debug_name(phase: int) -> String:
	return PHASE_DEBUG_NAMES.get(phase, "未知阶段")
