@tool
class_name MarketState
extends RefCounted

var slots: Array[PlayerCardInstance] = []
var repeatable_investigator: AssistantInstance
var repeatable_slots: Array[PlayerCardInstance] = []
var supply: Array[PlayerCardInstance] = []
var turn_surcharge: int = 0
var turn_surcharge_name_key: StringName


func begin(slot_count: int, pool: MarketPoolData, delay_opening: bool = false) -> void:
	slots.clear()
	supply.clear()
	repeatable_slots.clear()
	repeatable_investigator = null
	clear_turn_surcharge()
	slots.resize(maxi(slot_count, 0))
	if pool == null:
		return
	for definition in pool.repeatable_cards:
		if definition != null:
			repeatable_slots.append(PlayerCardInstance.new(definition))
	if not delay_opening:
		_add_witness(pool)
	if pool.refill_mode == MarketPoolData.RefillMode.UNCONFIRMED:
		push_warning("市场供应池未配置补位方式，已保留空位。")
		return
	for entry in pool.card_entries:
		if entry == null or entry.card_data == null:
			push_warning("市场供应池含空卡牌条目，已跳过。")
			continue
		for _copy in range(maxi(entry.quantity, 0)):
			supply.append(PlayerCardInstance.new(entry.card_data))
	if pool.refill_mode == MarketPoolData.RefillMode.RANDOM_FROM_REMAINING_SUPPLY:
		supply.shuffle()
	if not delay_opening:
		for index in range(slots.size()):
			refill(index)


func open_tutorial_market(pool: MarketPoolData) -> void:
	_add_witness(pool)
	for index in range(slots.size()):
		refill(index)


func _add_witness(pool: MarketPoolData) -> void:
	if pool != null and pool.repeatable_investigator != null:
		repeatable_investigator = AssistantInstance.new(InvestigationCardInstance.new(pool.repeatable_investigator))


func refill(index: int) -> void:
	if index < 0 or index >= slots.size() or slots[index] != null or supply.is_empty():
		return
	slots[index] = supply.pop_front()


func get_offer(index: int) -> PlayerCardInstance:
	if index < 0:
		return null
	if index < slots.size():
		return slots[index]
	var repeatable_index := index - slots.size()
	return repeatable_slots[repeatable_index] if repeatable_index < repeatable_slots.size() else null


func replace_offer(index: int) -> void:
	if index < slots.size():
		slots[index] = null
		refill(index)
	else:
		var repeatable_index := index - slots.size()
		repeatable_slots[repeatable_index] = PlayerCardInstance.new(repeatable_slots[repeatable_index].card_data)


func make_snapshot() -> Dictionary:
	return {"slots": slots.duplicate(), "repeatable_slots": repeatable_slots.duplicate(), "repeatable_investigator": repeatable_investigator, "supply_count": supply.size()}


func clear_turn_surcharge() -> void:
	turn_surcharge = 0
	turn_surcharge_name_key = &""
