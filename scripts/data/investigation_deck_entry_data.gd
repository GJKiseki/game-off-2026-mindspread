@tool
class_name InvestigationDeckEntryData
extends Resource

# 指定此牌组条目引用的调查行动卡或助手卡静态定义。
@export var card_data: InvestigationCardData
# 设置该卡加入调查员牌组的数量，范围为 0–999。
@export_range(0, 999, 1) var quantity: int = 0
