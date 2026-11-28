@tool
class_name PlayerCardInstance
extends RefCounted

var card_data: PlayerCardData
var played_turn := -1
var echo_turn := -1
var knowledge_activated_turn := -1


func _init(new_card_data: PlayerCardData = null) -> void:
	card_data = new_card_data
