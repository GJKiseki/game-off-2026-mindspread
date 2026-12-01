@tool
class_name PlayerCardData
extends Resource

enum CardType { UNSPECIFIED, CULTIST, MONSTER, DEEP_ONE, KNOWLEDGE, INVESTIGATOR }

# 类型标签显示在卡牌中央。知识留场由 is_knowledge 控制。
@export var card_type: CardType = CardType.UNSPECIFIED
# 可选的卡面精简说明 Key，实际结算仍读取效果数组。
@export var face_description_key: StringName
# 单张玩家卡的效果字号（设计像素）。0 继承卡面场景的统一字号。
@export_range(0, 110, 1) var face_effect_font_size: int = 0
## 单卡中文标题字间距（卡面设计像素）。−17 继承场景设置，−16 到 32 覆盖，0 使用原字体。
@export_range(-17, 32, 1) var title_glyph_spacing: int = -17

@export_group("英文排版覆盖")
## 单卡英文标题字间距（卡面设计像素）。−17 继承场景设置，−16 至 32 覆盖。
@export_range(-17, 32, 1) var english_title_glyph_spacing: int = -17
## 单卡英文标题字号（卡面设计像素）。0 继承场景设置，1 至 110 覆盖。
@export_range(0, 110, 1) var english_title_font_size: int = 0
## 单卡英文效果字号（卡面设计像素）。0 继承场景设置，1 至 110 覆盖。
@export_range(0, 110, 1) var english_effect_font_size: int = 0
@export_group("")

enum Faction { NEUTRAL, OCEAN, EARTH, SKY }

# 卡牌所属派系。海洋卡计入回声触发条件。
@export var faction: Faction = Faction.NEUTRAL
# 勾选后打出即留场，直到被破坏后进入弃牌堆。
@export var is_knowledge: bool = false
# 初始卡等无需标购买费用的卡牌可关闭左上角标价。
@export var show_purchase_cost: bool = true
# 勾选后，打出并结算效果的这张牌会从本局移除。
@export var sacrifice_after_play: bool = false
# 回声结算时依序执行的效果，每个实体每回合最多一次。
@export var echo_effects: Array[EffectData] = []
# 购入时依序执行的效果，完成后结算购买仪式点数。
@export var purchase_effects: Array[EffectData] = []
# 留场知识的触发时机与效果。
@export var knowledge_triggers: Array[KnowledgeTriggerData] = []

# 设置稳定且唯一的卡牌 ID，用于数据引用与调试。
@export var card_id: StringName
# 设置卡牌名称的本地化 Key，不填写最终显示文案。
@export var name_key: StringName
# 设置没有非空效果条目时使用的描述翻译 Key。有配置效果时，卡面按效果生成文案。
@export var description_key: StringName
# 设置购买基础价与卡面左上角标价，范围为 0–999 点智慧。手牌打出无需支付。
@export_range(0, 999, 1) var wisdom_cost: int = 0
# 设置购买成功后增加的仪式进度，范围为 0–999。正数显示在卡面右下角，0 时留空。
@export_range(0, 999, 1) var ritual_progress_on_purchase: int = 0
# 配置打出卡牌时依次结算的效果列表。
@export var effects: Array[EffectData] = []
# 指定卡牌美术资源；留空时卡面保留空白插画区。
@export var art: Texture2D

# 指定完整透明卡框纹理；留空时使用默认玩家卡框 player_card.png。
@export var frame_texture: Texture2D
