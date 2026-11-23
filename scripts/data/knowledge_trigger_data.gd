@tool
class_name KnowledgeTriggerData
extends Resource

enum Event { TURN_START, FIRST_ECHO, FIRST_PURCHASE, FIRST_KNOWLEDGE, FIRST_DEFEAT, FIRST_SACRIFICE }

# 知识留场期间监听的时机。FIRST 类型每回合只在对应事件首次发生时结算。
@export var event: Event = Event.TURN_START
# 此时机依序结算的效果，可引用资源变化、抽牌、献祭或效果多选。
@export var effects: Array[EffectData] = []
