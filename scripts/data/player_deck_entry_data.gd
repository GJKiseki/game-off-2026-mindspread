@tool
class_name PlayerDeckEntryData
extends Resource

# 指定初始牌组条目引用的玩家卡牌定义。
@export var card_data: PlayerCardData
# 设置初始牌组中该卡的数量，范围为 0–999。
@export_range(0, 999, 1) var quantity: int = 0
