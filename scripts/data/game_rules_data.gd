@tool
class_name GameRulesData
extends Resource

enum FullInvestigatorSlotMode {
	DISCARD_AND_STOP,
	BOTTOM_AND_STOP,
	BOTTOM_AND_CONTINUE,
}

# 配置开局玩家卡组中的卡牌及数量，并设置两位调查员。
@export var initial_player_deck: Array[PlayerDeckEntryData] = []
# 指定共用调查卡组，包含行动卡和留场调查员卡。留空时跳过调查翻牌。
@export var investigation_deck: InvestigationDeckData
# 调查员槽位满时翻到调查员的处理：弃置后结束、放底后结束、放底后继续找行动卡。
@export var full_investigator_slot_mode: FullInvestigatorSlotMode = FullInvestigatorSlotMode.BOTTOM_AND_CONTINUE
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
# 指定本局市场的有限供应池；留空时市场没有供应卡牌。
@export var market_pool: MarketPoolData
# 0表示尚未配置；正式规则资源必须填写有效上限。
@export_range(0, 9999, 1) var investigation_limit: int = 0
# 设置每个弃牌阶段固定增加的调查进度，范围为 0–999。
@export_range(0, 999, 1) var investigation_progress_per_round: int = 0
# 0表示尚未配置；正式规则资源必须填写胜利目标。
@export_range(0, 9999, 1) var ritual_victory_target: int = 0
