@tool
class_name EffectData
extends Resource

enum EffectType {
	GAIN_WISDOM,
	GAIN_STRENGTH,
	DRAW_CARDS,
	DAMAGE_ASSISTANT,
	DAMAGE_INVESTIGATOR,
	ADD_RITUAL_PROGRESS,
	ADD_INVESTIGATION_PROGRESS,
	SUMMON_ASSISTANT,
}

enum TargetType {
	NONE,
	PLAYER,
	INVESTIGATOR,
	ASSISTANT,
}

@export var effect_type: EffectType = EffectType.GAIN_WISDOM
@export var target_type: TargetType = TargetType.NONE
@export var amount: int = 0
@export var assistant_data: AssistantData
