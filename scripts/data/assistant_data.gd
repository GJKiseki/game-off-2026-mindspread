@tool
class_name AssistantData
extends InvestigationCardData

enum ActivationTiming {
	UNCONFIRMED,
	AFTER_INVESTIGATORS_ACT,
}

@export_range(0, 999, 1) var max_hp: int = 0
@export var effects: Array[EffectData] = []
@export var activation_timing: ActivationTiming = ActivationTiming.UNCONFIRMED
@export var defeat_effects: Array[EffectData] = []
