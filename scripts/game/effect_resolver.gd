@tool
class_name EffectResolver
extends RefCounted


func resolve_card(card_instance: PlayerCardInstance, game_state: GameState) -> void:
	if card_instance == null or card_instance.card_data == null or game_state == null:
		return
	resolve_effects(card_instance.card_data.effects, game_state)


func resolve_effects(effects: Array[EffectData], game_state: GameState) -> bool:
	if game_state == null or game_state.is_finished():
		return false
	for effect in effects:
		if game_state.is_finished():
			return false
		if effect == null:
			continue
		if not resolve_effect(effect, game_state):
			return false
	return true


func resolve_effect(effect: EffectData, game_state: GameState) -> bool:
	if effect == null or game_state == null or game_state.is_finished():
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
		_:
			push_warning("当前效果结算器尚不支持效果类型：%s，已中断该卡后续效果。" % effect.effect_type)
			return false
	return true
