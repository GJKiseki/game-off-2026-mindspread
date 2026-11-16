@tool
class_name GameRulesData
extends Resource

@export var initial_player_deck: Array[PlayerDeckEntryData] = []
@export_range(0, 999, 1) var initial_hand_count: int = 0
@export_range(0, 999, 1) var player_draw_count: int = 0
@export_range(0, 999, 1) var initial_wisdom: int = 0
@export_range(0, 999, 1) var initial_strength: int = 0
@export_range(0, 999, 1) var market_slot_count: int = 0
@export_range(0, 9999, 1) var investigator_starting_hp: int = 0
# 0表示尚未配置；正式规则资源必须填写有效上限。
@export_range(0, 9999, 1) var investigation_limit: int = 0
@export_range(0, 999, 1) var investigation_progress_per_round: int = 0
# 0表示尚未配置；正式规则资源必须填写胜利目标。
@export_range(0, 9999, 1) var ritual_victory_target: int = 0
@export_range(0, 999, 1) var investigator_damage_per_strength: int = 0
@export_range(0, 999, 1) var assistant_damage_per_strength: int = 0
@export var milestones: Array[MilestoneData] = []
