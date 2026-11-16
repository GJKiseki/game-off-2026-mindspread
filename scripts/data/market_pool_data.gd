@tool
class_name MarketPoolData
extends Resource

enum RefillMode {
	UNCONFIRMED,
	RANDOM_FROM_REMAINING_SUPPLY,
	IN_CONFIGURED_ORDER,
}

@export var card_entries: Array[MarketPoolEntryData] = []
@export var refill_mode: RefillMode = RefillMode.UNCONFIRMED
