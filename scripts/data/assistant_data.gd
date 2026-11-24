@tool
class_name AssistantData
extends InvestigationCardData

enum ActivationTiming {
	UNCONFIRMED,
	AFTER_INVESTIGATORS_ACT,
}

# 设置击败调查员需一次支付的力量点数，范围 0–999；0 表示免费击败。
@export_range(0, 999, 1) var defeat_strength_cost: int = 0
# 配置助手行动时执行的效果；不代表已经确认了行动时机。
@export var effects: Array[EffectData] = []
# 设置助手行动时机；设计规则未确认前保持 UNCONFIRMED。
@export var activation_timing: ActivationTiming = ActivationTiming.UNCONFIRMED
# 设置调查员在回合末仍在场时额外增加的调查点数，范围 0–999，0 表示无额外压力。
@export_range(0, 999, 1) var investigation_pressure_per_round: int = 0
# 设置加价目标的市场槽位编号，从 1 开始。0 表示不指定槽位，超出市场槽位数时不生效。
@export_range(0, 999, 1) var market_surcharge_slot: int = 0
# 加价范围相对市场中央槽的偏移列表（单位为槽）。填 [0] 加价中央；留空时可使用固定槽位。
@export var market_surcharge_center_offsets: Array[int] = []
# 此调查员位于左侧时加价的市场槽位编号，从 1 开始，超出市场范围的编号无效。
@export var market_surcharge_left_slots: Array[int] = []
# 此调查员位于右侧时加价的市场槽位编号，从 1 开始，超出市场范围的编号无效。
@export var market_surcharge_right_slots: Array[int] = []
# 设置留场时该槽位额外支付的智慧点数，范围 0–999，0 表示不加价。
@export_range(0, 999, 1) var market_surcharge: int = 0
# 开启后每张留场牌的加价分别计入；关闭时，同槽的未开启来源只取最高值。
@export var market_surcharge_stacks: bool = false
# 配置调查员被击败时结算的效果列表。
@export var defeat_effects: Array[EffectData] = []
# 基础调查增长结算后，若该调查员仍在场，按顺序执行这些效果。
@export var end_of_turn_effects: Array[EffectData] = []


func surcharges_slot(index: int, slot_count: int, investigator_slot: int) -> bool:
	if index < 0 or index >= slot_count:
		return false
	if not market_surcharge_left_slots.is_empty() or not market_surcharge_right_slots.is_empty():
		match investigator_slot:
			0: return market_surcharge_left_slots.has(index + 1)
			1: return market_surcharge_right_slots.has(index + 1)
		return false
	if not market_surcharge_center_offsets.is_empty():
		var center := floori((slot_count - 1) * 0.5)
		return market_surcharge_center_offsets.has(index - center)
	return market_surcharge_slot == index + 1
