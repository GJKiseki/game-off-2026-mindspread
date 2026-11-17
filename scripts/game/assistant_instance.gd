@tool
class_name AssistantInstance
extends RefCounted

var card_data: AssistantData
var source_card: InvestigationCardInstance
var defeated: bool = false
var _owner_ref: WeakRef


func _init(card: InvestigationCardInstance, owner_state: InvestigatorState) -> void:
	source_card = card
	card_data = card.card_data as AssistantData
	# 反向归属使用弱引用，避免与调查员的助手数组形成引用环。
	_owner_ref = weakref(owner_state)


func get_owner_state() -> InvestigatorState:
	return _owner_ref.get_ref() as InvestigatorState
