@tool
class_name MilestoneData
extends Resource

# 设置稳定且唯一的里程碑 ID，运行时以此防止重复领取。
@export var milestone_id: StringName
# 设置触发里程碑所需的仪式进度阈值，范围为 0–9999。
@export_range(0, 9999, 1) var threshold: int = 0
# 设置里程碑名称的本地化 Key。
@export var name_key: StringName
# 设置里程碑描述的本地化 Key。
@export var description_key: StringName
# 配置达到阈值后发放的效果列表。
@export var reward_effects: Array[EffectData] = []
