@tool
class_name MilestoneData
extends Resource

@export var milestone_id: StringName
@export_range(0, 9999, 1) var threshold: int = 0
@export var name_key: StringName
@export var description_key: StringName
@export var reward_effects: Array[EffectData] = []
