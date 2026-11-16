@tool
class_name MarketPoolEntryData
extends Resource

# 指定市场供应条目引用的玩家卡牌定义。
@export var card_data: PlayerCardData
# 设置供应池中此卡的数量，范围为 0–999。
@export_range(0, 999, 1) var quantity: int = 0
