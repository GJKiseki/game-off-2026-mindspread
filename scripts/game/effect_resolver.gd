@tool
class_name EffectResolver
extends RefCounted


func resolve_card(card_instance: PlayerCardInstance, game_state: GameState) -> void:
	if card_instance == null or card_instance.card_data == null or game_state == null:
		return
	for effect in card_instance.card_data.effects:
		if effect == null:
			continue
		match effect.effect_type:
			EffectData.EffectType.GAIN_WISDOM:
				game_state.wisdom += effect.amount
			EffectData.EffectType.GAIN_STRENGTH:
				game_state.strength += effect.amount
			EffectData.EffectType.DRAW_CARDS:
				game_state.draw_cards(effect.amount)
			_:
				push_warning("当前效果结算器尚不支持效果类型：%s" % effect.effect_type)
