@tool
class_name PlayerCardInstance
extends RefCounted

var card_data: PlayerCardData


func _init(new_card_data: PlayerCardData = null) -> void:
	card_data = new_card_data
