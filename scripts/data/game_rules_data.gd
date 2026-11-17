@tool
class_name GameRulesData
extends Resource

# 配置开局玩家卡组中的卡牌及数量，并设置两位调查员。
@export var initial_player_deck: Array[PlayerDeckEntryData] = []
# 指定调查员 A 的静态身份与专属调查卡组。
@export var investigator_a: InvestigatorData
# 指定调查员 B 的静态身份与专属调查卡组。
@export var investigator_b: InvestigatorData
# 设置正式第一回合前的初始手牌数；与首回合抽牌关系尚待确认。
@export_range(0, 999, 1) var initial_hand_count: int = 0
# 设置每回合抽牌阶段抽取的卡牌数，范围为 0–999。
@export_range(0, 999, 1) var player_draw_count: int = 0
# 设置开局智慧资源，范围为 0–999。
@export_range(0, 999, 1) var initial_wisdom: int = 0
# 设置开局力量资源，范围为 0–999。
@export_range(0, 999, 1) var initial_strength: int = 0
# 设置明牌市场的展示槽位数量，范围为 0–999。
@export_range(0, 999, 1) var market_slot_count: int = 0
# 设置调查员团队的初始生命值，范围 0–9999；生命池结构变更时需同步调整。
@export_range(0, 9999, 1) var investigator_starting_hp: int = 0
# 0表示尚未配置；正式规则资源必须填写有效上限。
@export_range(0, 9999, 1) var investigation_limit: int = 0
# 设置每个弃牌阶段固定增加的调查进度，范围为 0–999。
@export_range(0, 999, 1) var investigation_progress_per_round: int = 0
# 0表示尚未配置；正式规则资源必须填写胜利目标。
@export_range(0, 9999, 1) var ritual_victory_target: int = 0
# 设置每点力量攻击调查员时造成的伤害；0 表示尚未配置。
@export_range(0, 999, 1) var investigator_damage_per_strength: int = 0
# 设置每点力量攻击助手时造成的伤害；消耗方式仍待设计确认。
@export_range(0, 999, 1) var assistant_damage_per_strength: int = 0
# 配置仪式进度里程碑及对应奖励。
@export var milestones: Array[MilestoneData] = []
