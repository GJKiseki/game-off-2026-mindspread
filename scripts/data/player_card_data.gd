@tool
class_name PlayerCardData
extends Resource

@export var card_id: StringName
@export var name_key: StringName
@export var description_key: StringName
@export_range(0, 999, 1) var wisdom_cost: int = 0
@export_range(0, 999, 1) var ritual_progress_on_purchase: int = 0
@export var effects: Array[EffectData] = []
@export var art: Texture2D
