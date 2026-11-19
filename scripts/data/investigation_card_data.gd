@tool
class_name InvestigationCardData
extends Resource

# 设置稳定且唯一的调查卡 ID，用于牌组引用与调试。
@export var card_id: StringName
# 设置调查卡名称的本地化 Key。
@export var name_key: StringName
# 设置调查卡描述的本地化 Key。
@export var description_key: StringName
# 指定卡牌美术资源；留空时卡面保留空白插画区。
@export var art: Texture2D
