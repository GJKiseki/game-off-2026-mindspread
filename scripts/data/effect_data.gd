@tool
class_name EffectData
extends Resource

enum EffectType {
	GAIN_WISDOM,
	GAIN_STRENGTH,
	DRAW_CARDS,
	DAMAGE_ASSISTANT,
	DAMAGE_INVESTIGATOR,
	ADD_RITUAL_PROGRESS,
	ADD_INVESTIGATION_PROGRESS,
	SUMMON_ASSISTANT,
	FORCE_DISCARD_HAND,
	FORCE_REMOVE_FROM_DISCARD,
	SACRIFICE_HAND,
	TOPDECK_KNOWLEDGE,
	COPY_PLAYED_CARD,
	CHOOSE_EFFECTS,
	DRAW_IF_KNOWLEDGE,
	RITUAL_PER_KNOWLEDGE,
	DESTROY_KNOWLEDGE,
	TOPDECK_DISCARDED_CARD,
	INVESTIGATION_PER_INVESTIGATOR,
	INVESTIGATION_IF_RITUAL_AHEAD,
	DISCARD_PER_INVESTIGATOR,
	SUMMON_FROM_INVESTIGATION_DECK,
	TURN_MARKET_SURCHARGE,
	ADD_PLAYER_CARD_TO_DISCARD,
	ADD_PLAYER_CARD_TO_DECK,
}

enum SelectionSource {
	DEFAULT,
	HAND,
	DISCARD,
	PLAYED,
	HAND_AND_DISCARD,
}

enum TargetType {
	NONE,
	PLAYER,
	INVESTIGATOR,
	ASSISTANT,
}

# 选择此效果执行的固定效果类型；数值来自该类型对应的数据字段。
@export var effect_type: EffectType = EffectType.GAIN_WISDOM
# 选择效果目标类别；无需选择目标的效果保持 NONE。
@export var target_type: TargetType = TargetType.NONE
# 设置效果数量、伤害或进度变化；具体单位由 effect_type 决定，调查进度可用负数表示减少。
@export var amount: int = 0
# 调查员槽位已满时，集结效果改为增加的调查进度（点），0 表示无额外进度。
@export_range(0, 999, 1) var full_slots_investigation_progress: int = 0
# 突袭类弃牌效果的基础弃牌张数（最小 0），在每名调查员增加的弃牌数之外另计。
@export_range(0, 999, 1) var base_discard_count: int = 0
# 选牌来源。默认由效果类型决定，也可明确指定对应的手牌或弃牌堆。
@export var selection_source: SelectionSource = SelectionSource.DEFAULT
# SUMMON_ASSISTANT 效果所引用的助手静态定义。
@export var assistant_data: AssistantData
# 向玩家弃牌堆或抽牌堆加入卡牌时使用的定义，amount 为加入张数。
@export var player_card_data: PlayerCardData
# 献祭选牌允许少选或跳过；关闭时需选满可用数量。
@export var optional_selection: bool = false
# 达到此数量的留场知识后才抽牌，用于 DRAW_IF_KNOWLEDGE。
@export_range(1, 999, 1) var knowledge_threshold: int = 3
# CHOOSE_EFFECTS 可选的效果，amount 为必须选择的不同选项数量。
@export var choices: Array[Resource] = []


func choice_effects() -> Array[EffectData]:
	var valid: Array[EffectData] = []
	for option in choices:
		if option is EffectData and option.effect_type != EffectType.CHOOSE_EFFECTS:
			valid.append(option)
	return valid
