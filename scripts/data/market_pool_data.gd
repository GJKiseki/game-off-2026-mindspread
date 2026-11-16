@tool
class_name MarketPoolData
extends Resource

enum RefillMode {
	UNCONFIRMED,
	RANDOM_FROM_REMAINING_SUPPLY,
	IN_CONFIGURED_ORDER,
}

# 配置市场供应池中的卡牌及各自数量。
@export var card_entries: Array[MarketPoolEntryData] = []
# 设置市场初始发牌与购买后补位方式；未确认前保持 UNCONFIRMED。
@export var refill_mode: RefillMode = RefillMode.UNCONFIRMED
