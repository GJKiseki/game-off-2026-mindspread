@tool
class_name AssistantInstance
extends RefCounted

var card_data: AssistantData
var source_card: InvestigationCardInstance
var defeated: bool = false
var slot_index: int = -1



func _init(card: InvestigationCardInstance) -> void:
	source_card = card
	card_data = card.card_data as AssistantData
