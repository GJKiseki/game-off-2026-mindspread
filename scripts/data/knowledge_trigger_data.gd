@tool
class_name KnowledgeTriggerData
extends Resource

enum Event { TURN_START, FIRST_ECHO, FIRST_PURCHASE, FIRST_KNOWLEDGE, FIRST_DEFEAT, FIRST_SACRIFICE, MANUAL }

# 知识留场期间监听的时机。FIRST 类型只在每回合首次事件时结算，MANUAL 由玩家点击，每张每回合一次。
@export var event: Event = Event.TURN_START
# 此时机依序结算的效果，可引用资源变化、抽牌、献祭或效果多选。
@export var effects: Array[EffectData] = []
