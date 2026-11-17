@tool
class_name InvestigationCardInstance
extends RefCounted

var card_data: InvestigationCardData
# 每次重新翻开时重置；结算开始前先占用，防止重入或中断后重复执行。
var resolution_started: bool = false


func _init(new_card_data: InvestigationCardData = null) -> void:
	card_data = new_card_data
