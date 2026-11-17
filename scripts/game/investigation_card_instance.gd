@tool
class_name InvestigationCardInstance
extends RefCounted

var card_data: InvestigationCardData


func _init(new_card_data: InvestigationCardData = null) -> void:
	card_data = new_card_data
