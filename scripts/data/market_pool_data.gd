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
# 这些独立商品购买后立即补一份，数量不计入有限供应池。
@export var repeatable_cards: Array[PlayerCardData] = []
# 在市场右侧持续出现的调查员。留空时隐藏此目标。
@export var repeatable_investigator: AssistantData
# 设置开局与补位抽取方式：随机或按条目顺序；UNCONFIRMED 不发牌并提示。
@export var refill_mode: RefillMode = RefillMode.UNCONFIRMED
