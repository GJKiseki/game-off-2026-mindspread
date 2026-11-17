@tool
class_name AssistantData
extends InvestigationCardData

enum ActivationTiming {
	UNCONFIRMED,
	AFTER_INVESTIGATORS_ACT,
}

# 设置击败助手需一次支付的力量点数，范围 0–999；0 表示免费击败。
@export_range(0, 999, 1) var defeat_strength_cost: int = 0
# 配置助手行动时执行的效果；不代表已经确认了行动时机。
@export var effects: Array[EffectData] = []
# 设置助手行动时机；设计规则未确认前保持 UNCONFIRMED。
@export var activation_timing: ActivationTiming = ActivationTiming.UNCONFIRMED
# 配置助手被击败时结算的效果列表。
@export var defeat_effects: Array[EffectData] = []
