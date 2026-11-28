@tool
class_name GameRulesData
extends Resource

# 配置开局玩家卡组中的卡牌及数量，并设置两位调查员。
@export var initial_player_deck: Array[PlayerDeckEntryData] = []
# 每回合翻牌使用的牌组，仅支持行动卡。留空则不配置行动牌。
@export var action_deck: InvestigationDeckData
# 行动卡召集时使用的牌组，仅支持留场调查员。留空则不配置调查员牌。
@export var investigator_deck: InvestigationDeckData
# 兼容旧版混合牌组资源；两副新牌组都未配置时按卡牌类型拆分。
@export_storage var investigation_deck: InvestigationDeckData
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

@export_group("教程")
## 教程开局牌序，按抽到的顺序排列，条目数量可覆盖前两回合的抽牌。
@export var tutorial_opening_deck: Array[PlayerDeckEntryData] = []
## 教程前两回合每回合抽牌张数。正式对局继续使用 player_draw_count。
@export_range(1, 20, 1) var tutorial_draw_count: int = 5
## 教程第三回合从行动牌库翻开的卡牌，建议使用调查员集结。
@export var tutorial_action: InvestigationActionData
## 教程第三回合由集结召集的调查员。
@export var tutorial_investigator: AssistantData
