@tool
class_name MarketState
extends RefCounted

var slots: Array[PlayerCardInstance] = []
var supply: Array[PlayerCardInstance] = []


func begin(slot_count: int, pool: MarketPoolData) -> void:
	slots.clear()
	supply.clear()
	slots.resize(maxi(slot_count, 0))
	if pool == null:
		return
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
	for index in range(slots.size()):
		refill(index)


func refill(index: int) -> void:
	if index < 0 or index >= slots.size() or slots[index] != null or supply.is_empty():
		return
	slots[index] = supply.pop_front()


func make_snapshot() -> Dictionary:
	return {"slots": slots.duplicate(), "supply_count": supply.size()}
