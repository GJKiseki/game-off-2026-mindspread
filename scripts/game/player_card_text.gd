@tool
extends RefCounted

# 模板只负责显示。效果类型和数值与结算器读取同一份 EffectData。
static func description(card: PlayerCardData, translate: Callable) -> String:
	var lines := effect_lines(card.card_id, card.effects, translate)
	if not lines.is_empty():
		return "\n".join(lines)
	return localized_field(card, card.description_key, translate)


static func effect_lines(card_id: StringName, effects: Array[EffectData], translate: Callable) -> PackedStringArray:
	var lines := PackedStringArray()
	for effect in effects:
		if effect == null:
			continue
		var key := _effect_key(effect)
		if key == &"":
			push_warning("卡牌 %s 缺少效果类型 %s 的描述模板。" % [card_id, effect.effect_type])
			lines.append(translate.call(&"UI_EFFECT_TEXT_UNAVAILABLE"))
			continue
		var template: String = translate.call(key)
		if template == String(key) or template.is_empty() or template.count("{amount}") != 1:
			push_warning("卡牌 %s 的模板 %s 缺少翻译或未正确配置 {amount}。" % [card_id, key])
			lines.append(translate.call(&"UI_EFFECT_TEXT_UNAVAILABLE"))
			continue
		var displayed_amount: int = effect.amount
		if effect.effect_type == EffectData.EffectType.ADD_INVESTIGATION_PROGRESS:
			displayed_amount = absi(displayed_amount)
		lines.append(template.replace("{amount}", str(displayed_amount)))
	return lines


static func localized_field(card: Resource, key: StringName, translate: Callable) -> String:
	if key == &"":
		return ""
	var value: String = translate.call(key)
	if value == String(key) or value.is_empty():
		push_warning("卡牌 %s 缺少翻译 %s。" % [card.card_id, key])
	return value


static func _effect_key(effect: EffectData) -> StringName:
	match effect.effect_type:
		EffectData.EffectType.GAIN_WISDOM:
			return &"CARD_EFFECT_GAIN_WISDOM"
		EffectData.EffectType.GAIN_STRENGTH:
			return &"CARD_EFFECT_GAIN_STRENGTH"
		EffectData.EffectType.DRAW_CARDS:
			return &"CARD_EFFECT_DRAW"
		EffectData.EffectType.ADD_RITUAL_PROGRESS:
			return &"CARD_EFFECT_ADD_RITUAL"
		EffectData.EffectType.ADD_INVESTIGATION_PROGRESS:
			return &"CARD_EFFECT_REDUCE_INVESTIGATION" if effect.amount < 0 else &"CARD_EFFECT_ADD_INVESTIGATION"
		EffectData.EffectType.FORCE_DISCARD_HAND:
			return &"CARD_EFFECT_FORCE_DISCARD_HAND"
		EffectData.EffectType.FORCE_REMOVE_FROM_DISCARD:
			return &"CARD_EFFECT_FORCE_REMOVE_FROM_DISCARD"
	return &""
