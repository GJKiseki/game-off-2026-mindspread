@tool
extends Container

## 每多一张手牌，中央相对两端抬高的像素数。0 为平排，建议 5–12。
@export_range(0.0, 24.0, 1.0) var arc_rise_per_card: float = 8.0:
	set(value):
		arc_rise_per_card = value
		queue_sort()

## 手牌静止时的高度（布局像素）。宽度按 8:11 的卡框比例计算。
@export_range(100.0, 210.0, 1.0) var card_height: float = 172.0:
	set(value):
		card_height = value
		queue_sort()


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var cards: Array[Control] = []
	for child in get_children():
		if child is Control and child.visible:
			cards.append(child)
	if cards.is_empty():
		return

	var card_size := Vector2(card_height * 8.0 / 11.0, card_height)
	var gaps := cards.size() - 1
	var horizontal_room := maxf(size.x - card_size.x - 32.0, 0.0)
	var spacing := minf(card_size.x * 0.77, horizontal_room / maxi(gaps, 1))
	# 保留卡名与底边的空间，避免大量抽牌时持续拉高弧线。
	var rise := minf(gaps * arc_rise_per_card, maxf(size.y - card_size.y - 16.0, 0.0))
	var tilt := minf(rise * 0.4, 15.0)
	var center := gaps * 0.5
	for i in range(cards.size()):
		var card := cards[i]
		var offset := i - center
		var normalized := offset / maxf(center, 0.5)
		var x := (size.x - card_size.x) * 0.5 + offset * spacing
		var y := size.y - card_size.y - 16.0 - rise * (1.0 - normalized * normalized)
		fit_child_in_rect(card, Rect2(Vector2(x, y), card_size))
		card.pivot_offset = card_size * 0.5
		card.rotation_degrees = normalized * tilt
