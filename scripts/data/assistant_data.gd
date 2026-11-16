@tool
class_name AssistantData
extends InvestigationCardData

enum ActivationTiming {
	UNCONFIRMED,
	AFTER_INVESTIGATORS_ACT,
}

# 设置助手的静态最大生命值；0 表示尚未配置，范围为 1–999。
@export_range(0, 999, 1) var max_hp: int = 0
# 配置助手行动时执行的效果；不代表已经确认了行动时机。
@export var effects: Array[EffectData] = []
# 设置助手行动时机；设计规则未确认前保持 UNCONFIRMED。
@export var activation_timing: ActivationTiming = ActivationTiming.UNCONFIRMED
# 配置助手被击败时结算的效果列表。
@export var defeat_effects: Array[EffectData] = []
