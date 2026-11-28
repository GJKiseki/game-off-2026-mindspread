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
			var before := game_state.wisdom
			game_state.wisdom += effect.amount
			game_state.log_resource_change("智慧", before, game_state.wisdom)
			if game_state.wisdom > before:
				game_state.player_resource_gained.emit(effect.effect_type)
		EffectData.EffectType.GAIN_STRENGTH:
			var before := game_state.strength
			game_state.strength += effect.amount
			game_state.log_resource_change("力量", before, game_state.strength)
			if game_state.strength > before:
				game_state.player_resource_gained.emit(effect.effect_type)
		EffectData.EffectType.DRAW_CARDS:
			game_state.draw_cards(effect.amount)
		EffectData.EffectType.ADD_RITUAL_PROGRESS:
			return game_state.add_ritual_progress(effect.amount)
		EffectData.EffectType.ADD_INVESTIGATION_PROGRESS:
			return game_state.change_investigation_progress(effect.amount)
		EffectData.EffectType.FORCE_DISCARD_HAND, EffectData.EffectType.FORCE_REMOVE_FROM_DISCARD, \
		EffectData.EffectType.SACRIFICE_HAND, EffectData.EffectType.TOPDECK_KNOWLEDGE, \
		EffectData.EffectType.COPY_PLAYED_CARD, EffectData.EffectType.CHOOSE_EFFECTS, \
		EffectData.EffectType.DESTROY_KNOWLEDGE, EffectData.EffectType.TOPDECK_DISCARDED_CARD:
			return game_state.request_card_selection(effect)
		EffectData.EffectType.DRAW_IF_KNOWLEDGE:
			if game_state.knowledge_cards().size() >= effect.knowledge_threshold:
				game_state.draw_cards(effect.amount)
		EffectData.EffectType.RITUAL_PER_KNOWLEDGE:
			return game_state.add_ritual_progress(effect.amount * game_state.knowledge_cards().size())
		EffectData.EffectType.INVESTIGATION_PER_INVESTIGATOR:
			return game_state.change_investigation_progress(effect.amount * game_state.investigation.active_investigators.size())
		EffectData.EffectType.INVESTIGATION_IF_RITUAL_AHEAD:
			if game_state.ritual_progress > game_state.investigation_progress:
				return game_state.change_investigation_progress(effect.amount)
		EffectData.EffectType.DISCARD_PER_INVESTIGATOR:
			var discard := EffectData.new()
			discard.effect_type = EffectData.EffectType.FORCE_DISCARD_HAND
			discard.amount = effect.base_discard_count + effect.amount * game_state.investigation.active_investigators.size()
			return game_state.request_card_selection(discard)
		EffectData.EffectType.SUMMON_FROM_INVESTIGATION_DECK:
			if not game_state.investigation.has_free_slot():
				return game_state.change_investigation_progress(effect.full_slots_investigation_progress)
			game_state.investigation.summon_from_deck(effect.amount, game_state)
		EffectData.EffectType.TURN_MARKET_SURCHARGE:
			game_state.market.turn_surcharge += maxi(effect.amount, 0)
			var revealed := game_state.investigation.latest_revealed_card
			if game_state.current_phase == TurnManager.Phase.INVESTIGATOR_ACTION and revealed != null:
				game_state.market.turn_surcharge_name_key = revealed.card_data.name_key
			game_state.log_event("本回合市场购买费用额外 +%d 智慧。" % effect.amount)
		EffectData.EffectType.ADD_PLAYER_CARD_TO_DISCARD, EffectData.EffectType.ADD_PLAYER_CARD_TO_DECK:
			return game_state.add_player_cards(effect.player_card_data, effect.amount, effect.effect_type == EffectData.EffectType.ADD_PLAYER_CARD_TO_DECK)
		_:
			push_warning("当前效果结算器尚不支持效果类型：%s，已中断该卡后续效果。" % effect.effect_type)
			return false
	return true


func resolve_play(card: PlayerCardInstance, state: GameState) -> void:
	resolve_card(card, state)
	if card.card_data == null:
		return
	if card.card_data.sacrifice_after_play:
		state.after_selection(_sacrifice_played_card.bind(card))
	if card.card_data.is_knowledge:
		state.after_selection(resolve_knowledge_event.bind(KnowledgeTriggerData.Event.FIRST_KNOWLEDGE))
	if card.card_data.faction == PlayerCardData.Faction.OCEAN and state.ocean_plays_this_turn >= 2:
		state.after_selection(_resolve_echo)


func _sacrifice_played_card(state: GameState, card: PlayerCardInstance) -> void:
	state.sacrifice_played_card(card)
	resolve_knowledge_event(state, KnowledgeTriggerData.Event.FIRST_SACRIFICE)


func _resolve_echo(state: GameState) -> void:
	var effects: Array[EffectData] = []
	for card in state.played_cards:
		if card.played_turn != state.turn_number or card.echo_turn == state.turn_number:
			continue
		if card.card_data == null or card.card_data.faction != PlayerCardData.Faction.OCEAN:
			continue
		card.echo_turn = state.turn_number
		effects.append_array(card.card_data.echo_effects)
	state.log_event("结算海洋派系回声。")
	resolve_effects(effects, state)
	state.after_selection(resolve_knowledge_event.bind(KnowledgeTriggerData.Event.FIRST_ECHO))


func resolve_knowledge_event(state: GameState, event: KnowledgeTriggerData.Event) -> void:
	if not state.claim_turn_event(event):
		return
	var effects: Array[EffectData] = []
	for card in state.knowledge_cards():
		for trigger in card.card_data.knowledge_triggers:
			if trigger != null and trigger.event == event:
				effects.append_array(trigger.effects)
	if not effects.is_empty():
		state.log_event("结算留场知识：%s。" % KnowledgeTriggerData.Event.keys()[event])
		resolve_effects(effects, state)


func resolve_purchase(card: PlayerCardData, state: GameState) -> void:
	resolve_effects(card.purchase_effects, state)
	state.after_selection(_finish_purchase.bind(card.ritual_progress_on_purchase))


func _finish_purchase(state: GameState, ritual_bonus: int) -> void:
	state.add_ritual_progress(ritual_bonus)
	state.after_selection(resolve_knowledge_event.bind(KnowledgeTriggerData.Event.FIRST_PURCHASE))


static func copyable_effects(card: PlayerCardInstance) -> Array[EffectData]:
	var result: Array[EffectData] = []
	if card.card_data == null:
		return result
	result.assign(card.card_data.effects)
	for trigger in card.card_data.knowledge_triggers:
		if trigger != null and trigger.event in [KnowledgeTriggerData.Event.TURN_START, KnowledgeTriggerData.Event.MANUAL]:
			result.append_array(trigger.effects)
	return result.filter(func(effect): return effect != null and effect.effect_type != EffectData.EffectType.COPY_PLAYED_CARD)
