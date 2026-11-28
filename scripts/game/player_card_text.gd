@tool
extends RefCounted

# 模板只负责显示。效果类型和数值与结算器读取同一份 EffectData。
const TIMING_KEYS := {
	KnowledgeTriggerData.Event.TURN_START: &"CARD_TIMING_TURN_START",
	KnowledgeTriggerData.Event.FIRST_ECHO: &"CARD_TIMING_FIRST_ECHO",
	KnowledgeTriggerData.Event.FIRST_PURCHASE: &"CARD_TIMING_FIRST_PURCHASE",
	KnowledgeTriggerData.Event.FIRST_KNOWLEDGE: &"CARD_TIMING_FIRST_KNOWLEDGE",
	KnowledgeTriggerData.Event.FIRST_DEFEAT: &"CARD_TIMING_FIRST_DEFEAT",
	KnowledgeTriggerData.Event.FIRST_SACRIFICE: &"CARD_TIMING_FIRST_SACRIFICE",
	KnowledgeTriggerData.Event.MANUAL: &"CARD_TIMING_MANUAL",
}

static func description(card: PlayerCardData, translate: Callable) -> String:
	var lines := effect_lines(card.card_id, card.effects, translate)
	_append_timed_line(lines, card.card_id, card.echo_effects, &"CARD_TIMING_ECHO", translate)
	_append_timed_line(lines, card.card_id, card.purchase_effects, &"CARD_TIMING_PURCHASE", translate)
	for trigger in card.knowledge_triggers:
		if trigger != null:
			_append_timed_line(lines, card.card_id, trigger.effects, TIMING_KEYS[trigger.event], translate)
	return "\n".join(lines) if not lines.is_empty() else localized_field(card, card.description_key, translate)


static func _append_timed_line(
	lines: PackedStringArray, card_id: StringName, effects: Array[EffectData], key: StringName, translate: Callable,
) -> void:
	var entries := effect_lines(card_id, effects, translate)
	if not entries.is_empty():
		lines.append(translate.call(key) % " ".join(entries))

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
		var description := template.replace("{amount}", str(displayed_amount))
		if effect.effect_type == EffectData.EffectType.CHOOSE_EFFECTS:
			var choices := effect_lines(card_id, effect.choice_effects(), translate)
			description = description.replace("{options}", " / ".join(choices))
		if effect.effect_type == EffectData.EffectType.DRAW_IF_KNOWLEDGE:
			description = description.replace("{threshold}", str(effect.knowledge_threshold))
		lines.append(description)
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
		EffectData.EffectType.SACRIFICE_HAND:
			return &"CARD_EFFECT_OPTIONAL_SACRIFICE" if effect.optional_selection else &"CARD_EFFECT_SACRIFICE"
		EffectData.EffectType.TOPDECK_KNOWLEDGE:
			return &"CARD_EFFECT_TOPDECK"
		EffectData.EffectType.TOPDECK_DISCARDED_CARD:
			return &"CARD_EFFECT_TOPDECK_DISCARDED_CARD"
		EffectData.EffectType.COPY_PLAYED_CARD:
			return &"CARD_EFFECT_COPY"
		EffectData.EffectType.CHOOSE_EFFECTS:
			return &"CARD_EFFECT_CHOOSE"
		EffectData.EffectType.DRAW_IF_KNOWLEDGE:
			return &"CARD_EFFECT_DRAW_IF_KNOWLEDGE"
		EffectData.EffectType.RITUAL_PER_KNOWLEDGE:
			return &"CARD_EFFECT_RITUAL_PER_KNOWLEDGE"
		EffectData.EffectType.DESTROY_KNOWLEDGE:
			return &"CARD_EFFECT_DESTROY_KNOWLEDGE"
	return &""
