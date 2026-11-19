@tool
class_name EffectResolver
extends RefCounted


func resolve_card(card_instance: PlayerCardInstance, game_state: GameState) -> void:
	if card_instance == null or card_instance.card_data == null or game_state == null:
		return
	resolve_effects(card_instance.card_data.effects, game_state)


func resolve_effects(effects: Array[EffectData], game_state: GameState) -> bool:
	if game_state == null or game_state.is_finished() or game_state.has_pending_selection():
		return false
	return _resolve_from(game_state, effects, 0)


func _resolve_from(game_state: GameState, effects: Array[EffectData], from_index: int) -> bool:
	for index in range(from_index, effects.size()):
		if game_state.is_finished():
			return false
		var effect: EffectData = effects[index]
		if effect == null:
			continue
		if not resolve_effect(effect, game_state):
			return false
		if game_state.has_pending_selection():
			game_state.queue_resolution(_resolve_from.bind(effects, index + 1))
			return true
	return true


func resolve_effect(effect: EffectData, game_state: GameState) -> bool:
	if effect == null or game_state == null or game_state.is_finished() or game_state.has_pending_selection():
		return false
	match effect.effect_type:
		EffectData.EffectType.GAIN_WISDOM:
			game_state.wisdom += effect.amount
		EffectData.EffectType.GAIN_STRENGTH:
			game_state.strength += effect.amount
		EffectData.EffectType.DRAW_CARDS:
			game_state.draw_cards(effect.amount)
		EffectData.EffectType.ADD_RITUAL_PROGRESS:
			return game_state.add_ritual_progress(effect.amount, self)
		EffectData.EffectType.ADD_INVESTIGATION_PROGRESS:
			return game_state.change_investigation_progress(effect.amount)
		EffectData.EffectType.FORCE_DISCARD_HAND, EffectData.EffectType.FORCE_REMOVE_FROM_DISCARD:
			return game_state.request_card_selection(effect)
		_:
			push_warning("当前效果结算器尚不支持效果类型：%s，已中断该卡后续效果。" % effect.effect_type)
			return false
	return true


func resume_milestones(game_state: GameState, index: int) -> void:
	game_state.resolve_milestones_from(self, index)


func complete_purchase(game_state: GameState, receipt: Dictionary, claimed_before: Array) -> void:
	game_state.complete_purchase(receipt, claimed_before)
