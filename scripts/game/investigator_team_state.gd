@tool
class_name InvestigatorTeamState
extends RefCounted

# 临时使用团队共用生命池；与身份及牌堆分离，便于之后拆分生命池。
var max_hp: int = 0
var current_hp: int = 0


func begin(starting_hp: int) -> void:
	max_hp = maxi(starting_hp, 0)
	current_hp = max_hp


func make_snapshot() -> Dictionary:
	return {"max_hp": max_hp, "current_hp": current_hp}
