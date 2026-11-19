@tool
class_name PlayerCardData
extends Resource

# 设置稳定且唯一的卡牌 ID，用于数据引用与调试。
@export var card_id: StringName
# 设置卡牌名称的本地化 Key，不填写最终显示文案。
@export var name_key: StringName
# 设置卡牌描述的本地化 Key，不填写最终显示文案。
@export var description_key: StringName
# 设置购买该卡牌需要的智慧点数，范围为 0–999。
@export_range(0, 999, 1) var wisdom_cost: int = 0
# 设置购买成功后增加的仪式进度，范围为 0–999。
@export_range(0, 999, 1) var ritual_progress_on_purchase: int = 0
# 配置打出卡牌时依次结算的效果列表。
@export var effects: Array[EffectData] = []
# 指定卡牌美术资源；留空时由界面显示占位卡面。
@export var art: Texture2D

# 指定完整透明卡框纹理；配合 art 插画使用，留空时显示原占位卡面。
@export var frame_texture: Texture2D
