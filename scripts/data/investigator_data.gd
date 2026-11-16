@tool
class_name InvestigatorData
extends Resource

# 设置稳定且唯一的调查员 ID。
@export var investigator_id: StringName
# 设置调查员姓名的本地化 Key。
@export var name_key: StringName
# 设置调查员简介的本地化 Key。
@export var description_key: StringName
# 指定调查员肖像资源；留空时使用占位图。
@export var portrait: Texture2D
# 引用此调查员独立使用的调查卡组定义。
@export var investigation_deck: InvestigationDeckData
