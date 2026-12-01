@tool
class_name GameController
extends Node

signal state_changed(snapshot: Dictionary)
signal game_finished(result: GameState.Result)
signal cards_drawn(cards: Array[PlayerCardInstance])
signal card_sacrificed(card: PlayerCardInstance, from_discard: bool)
signal card_played(card: PlayerCardInstance)
signal market_card_bought(index: int, card: PlayerCardInstance)
signal purchase_ritual_gained(card: PlayerCardInstance)
signal ritual_progress_gained
signal investigation_progress_gained
signal investigator_defeated
signal play_resources_gained(card: PlayerCardInstance, wisdom: bool, strength: bool)
signal player_resource_gained(resource: EffectData.EffectType)
signal investigator_cards_added(slot: int, amount: int, into_deck: bool)
signal tutorial_completed

# 指定此场景使用的静态规则与初始牌组 Resource。
@export var game_rules_data: GameRulesData
# 开启后在调试构建的 Godot 输出面板记录对局事件。下次开局时读取此设置。
@export var log_gameplay: bool = false

# 由对局画面开启。无画面的调用者仍在同一帧内完成结算。
var animate_investigation_progress := false
# 由对局场景设置回合间隔。未启用间隔时立即进入下一回合。
var round_transition_delay := 0.0

var _game_state: GameState
var _turn_manager := TurnManager.new()
var _effect_resolver := EffectResolver.new()
var _finish_notified: bool = false
var _playing_all_cards: bool = false
var _tutorial_run := false
var _tutorial_page: StringName = &""
var _pending_play_effect_card: PlayerCardInstance
var _round_transition: Tween


func start_game(tutorial: bool = false, goal: int = 0, investigation_offset: int = 0) -> void:
	if _round_transition != null:
		_round_transition.kill()
		_round_transition = null
	_finish_notified = false
	_playing_all_cards = false
	_pending_play_effect_card = null
	_tutorial_run = tutorial and game_rules_data != null and not game_rules_data.tutorial_opening_deck.is_empty()
	_tutorial_page = &"UI_TUTORIAL_INTRO" if _tutorial_run else &""
	_game_state = GameState.new()
	_game_state.animate_investigation_progress = animate_investigation_progress
	_game_state.cards_drawn.connect(cards_drawn.emit)
	_game_state.card_sacrificed.connect(card_sacrificed.emit)
	_game_state.market_card_bought.connect(market_card_bought.emit)
	_game_state.purchase_ritual_gained.connect(purchase_ritual_gained.emit)
	_game_state.ritual_progress_gained.connect(ritual_progress_gained.emit)
	_game_state.investigation_progress_gained.connect(investigation_progress_gained.emit)
	_game_state.player_resource_gained.connect(player_resource_gained.emit)
	_game_state.investigator_cards_added.connect(investigator_cards_added.emit)
	_game_state.debug_log_enabled = log_gameplay and OS.is_debug_build()
	var rules := game_rules_data
	if not tutorial and goal > 0 and rules != null:
		# 每局单独应用胜负阈值，保留正式规则资源及教程配置。
		rules = rules.duplicate() as GameRulesData
		rules.ritual_victory_target = goal
		rules.investigation_limit = maxi(1, goal + investigation_offset)
	_game_state.begin(rules, _tutorial_run)
	_game_state.log_event("开始新局。初始智慧 %d，力量 %d，玩家牌库 %d 张，行动牌库 %d 张，调查员牌库 %d 张。" % [
		_game_state.wisdom, _game_state.strength, _game_state.draw_pile.size(),
		_game_state.investigation.draw_pile.size(), _game_state.investigation.investigator_draw_pile.size()
	])
	_enter_phase(TurnManager.Phase.DRAW)
	_resolve_automatic_phases()
	_emit_state()


func advance_phase() -> bool:
	if _tutorial_page != &"" or _game_state == null or _game_state.is_finished() or _game_state.is_resolution_waiting():
		return false

	if _game_state.current_phase != TurnManager.Phase.PLAYER_ACTION:
		return false
	_enter_phase(TurnManager.Phase.DISCARD)
	_game_state.discard_hand_and_played_cards()
	_game_state.clear_turn_resources()
	_game_state.record_round_end_pressure()
	_game_state.after_selection(_game_state.investigation.resolve_round_end.bind(_effect_resolver))
	_game_state.after_selection(_schedule_next_turn)
	_emit_state()
	return true


func _schedule_next_turn(state: GameState) -> void:
	if round_transition_delay <= 0.0:
		_start_next_turn(state)
		return
	_round_transition = create_tween()
	_round_transition.tween_interval(round_transition_delay)
	_round_transition.tween_callback(func() -> void:
		_round_transition = null
		if not state.is_finished():
			_start_next_turn(state)
			_emit_state()
	)


func _start_next_turn(state: GameState) -> void:
	state.market.clear_turn_surcharge()
	_game_state.turn_number += 1
	if _tutorial_run:
		match _game_state.turn_number:
			2:
				_game_state.market.open_tutorial_market(game_rules_data.market_pool)
				_tutorial_page = &"UI_TUTORIAL_MARKET"
			3:
				_game_state.investigation.prepare_tutorial_cards(game_rules_data.tutorial_action, game_rules_data.tutorial_investigator)
				_tutorial_page = &"UI_TUTORIAL_INVESTIGATORS"
	_enter_phase(TurnManager.Phase.DRAW)
	_resolve_automatic_phases()


func play_card(card_instance: PlayerCardInstance) -> bool:
	if not _play_hand_card(card_instance):
		return false
	_emit_state()
	return true


func play_all_cards() -> bool:
	if _playing_all_cards or not _can_play_hand_cards() or _game_state.hand.is_empty():
		return false
	_playing_all_cards = true
	_continue_playing_all_cards()
	_emit_state()
	return true


func _continue_playing_all_cards() -> void:
	if not _playing_all_cards:
		return
	# 手牌顺序与界面从左到右一致，抽到的牌会追加到右侧。
	while _can_play_hand_cards() and not _game_state.hand.is_empty():
		if not _play_hand_card(_game_state.hand[0]):
			break
	_playing_all_cards = _game_state.has_pending_selection()


func _can_play_hand_cards() -> bool:
	return (
		_game_state != null and not _game_state.is_finished()
		and _game_state.current_phase == TurnManager.Phase.PLAYER_ACTION
		and not _game_state.has_pending_selection()
		and _tutorial_page == &""
	)


func _play_hand_card(card_instance: PlayerCardInstance) -> bool:
	if not _can_play_hand_cards() or not _game_state.play_card(card_instance):
		return false
	card_played.emit(card_instance)
	var before := Vector2i(_game_state.wisdom, _game_state.strength)
	_effect_resolver.resolve_play(card_instance, _game_state)
	_report_play_resources(card_instance, before)
	_pending_play_effect_card = card_instance if _game_state.has_pending_selection() else null
	return true


func _report_play_resources(card: PlayerCardInstance, before: Vector2i) -> void:
	var gained_wisdom := _game_state.wisdom > before.x
	var gained_strength := _game_state.strength > before.y
	if gained_wisdom or gained_strength:
		play_resources_gained.emit(card, gained_wisdom, gained_strength)


func _manual_knowledge_effects(card: PlayerCardInstance) -> Array[EffectData]:
	var effects: Array[EffectData] = []
	if not _can_play_hand_cards() or card == null or card.card_data == null or not card.card_data.is_knowledge:
		return effects
	if card.knowledge_activated_turn == _game_state.turn_number or not _game_state.played_cards.has(card):
		return effects
	for trigger in card.card_data.knowledge_triggers:
		if trigger != null and trigger.event == KnowledgeTriggerData.Event.MANUAL:
			effects.append_array(trigger.effects.filter(func(effect): return effect != null))
	return effects if effects.any(_can_resolve_manual_effect) else []


func _can_resolve_manual_effect(effect: EffectData) -> bool:
	match effect.effect_type:
		EffectData.EffectType.DRAW_CARDS:
			return not _game_state.draw_pile.is_empty() or not _game_state.discard_pile.is_empty()
		EffectData.EffectType.SACRIFICE_HAND:
			return not _game_state.hand.is_empty() or not _game_state.discard_pile.is_empty()
	return true


func can_activate_knowledge(card: PlayerCardInstance) -> bool:
	return not _manual_knowledge_effects(card).is_empty()


func activate_knowledge(card: PlayerCardInstance) -> bool:
	var effects := _manual_knowledge_effects(card)
	if effects.is_empty():
		return false
	card.knowledge_activated_turn = _game_state.turn_number
	_game_state.log_event("发动知识「%s」。" % _game_state.log_card_name(card.card_data.name_key, card.card_data.card_id))
	var before := Vector2i(_game_state.wisdom, _game_state.strength)
	_effect_resolver.resolve_effects(effects, _game_state)
	_report_play_resources(card, before)
	_pending_play_effect_card = card if _game_state.has_pending_selection() else null
	_emit_state()
	return true


func has_available_player_actions() -> bool:
	if not _can_play_hand_cards():
		return false
	if not _game_state.hand.is_empty() or _game_state.knowledge_cards().any(can_activate_knowledge):
		return true
	var market := _game_state.market
	for index in range(market.slots.size() + market.repeatable_slots.size()):
		if _game_state.get_market_quote(index)["can_buy"]:
			return true
	return _game_state.can_defeat_investigator(market.repeatable_investigator) or _game_state.investigation.active_investigators.any(_game_state.can_defeat_investigator)


func finish_game(result: GameState.Result) -> bool:
	if _game_state == null or _game_state.has_pending_selection() or not _game_state.finish(result):
		return false
	_emit_state()
	return true


func defeat_investigator(target: AssistantInstance) -> bool:
	if _tutorial_page != &"" or _game_state == null or not _game_state.defeat_investigator(target):
		return false
	investigator_defeated.emit()
	_effect_resolver.resolve_effects(target.card_data.defeat_effects, _game_state)
	_game_state.after_selection(_effect_resolver.resolve_knowledge_event.bind(KnowledgeTriggerData.Event.FIRST_DEFEAT))
	_emit_state()
	return true


func get_snapshot() -> Dictionary:
	if _game_state == null:
		return {}
	var snapshot := _game_state.make_snapshot()
	snapshot["tutorial_run"] = _tutorial_run
	snapshot["tutorial_page"] = _tutorial_page
	return snapshot


func get_player_draw_pile_for_display(card_order: Array[StringName]) -> Array[PlayerCardInstance]:
	if _game_state == null:
		return []
	var ranks: Dictionary[StringName, int] = {}
	for index in range(card_order.size() - 1, -1, -1):
		ranks[card_order[index]] = index
	var cards := _game_state.draw_pile.duplicate()
	# 仅排序展示副本，未登记的卡牌统一按 ID 排在末尾。
	cards.sort_custom(func(left: PlayerCardInstance, right: PlayerCardInstance) -> bool:
		var left_id := left.card_data.card_id
		var right_id := right.card_data.card_id
		var left_rank: int = ranks.get(left_id, card_order.size())
		var right_rank: int = ranks.get(right_id, card_order.size())
		return left_rank < right_rank if left_rank != right_rank else String(left_id) < String(right_id)
	)
	return cards


func get_player_discard_pile_for_display() -> Array[PlayerCardInstance]:
	if _game_state == null:
		return []
	var cards := _game_state.discard_pile.duplicate()
	cards.reverse()
	return cards


func confirm_tutorial_page() -> bool:
	if _tutorial_page == &"":
		return false
	var completed := _tutorial_page == &"UI_TUTORIAL_INVESTIGATORS"
	_tutorial_page = &"UI_TUTORIAL_PLAY" if _tutorial_page == &"UI_TUTORIAL_INTRO" else &""
	if completed:
		_tutorial_run = false
		tutorial_completed.emit()
	_emit_state()
	return true


func buy_market_card(index: int, expected_card: PlayerCardInstance) -> bool:
	if _tutorial_page != &"" or _game_state == null or not _game_state.buy_market_card(index, expected_card, _effect_resolver):
		return false
	_emit_state()
	return true


func confirm_card_selection(id: int, cards: Array[PlayerCardInstance], options: Array[int] = []) -> bool:
	if _tutorial_page != &"" or _game_state == null:
		return false
	var before := Vector2i(_game_state.wisdom, _game_state.strength)
	if not _game_state.confirm_card_selection(id, cards, options):
		return false
	if _pending_play_effect_card != null:
		_report_play_resources(_pending_play_effect_card, before)
		if not _game_state.has_pending_selection():
			_pending_play_effect_card = null
	_complete_investigation_action()
	_resolve_automatic_phases()
	_continue_playing_all_cards()
	_emit_state()
	return true


func complete_investigation_gain() -> void:
	if _game_state == null or not _game_state.complete_investigation_gain():
		return
	_complete_investigation_action()
	_resolve_automatic_phases()
	_emit_state()


func _complete_investigation_action() -> void:
	if _game_state.current_phase == TurnManager.Phase.INVESTIGATOR_ACTION and not _game_state.is_resolution_waiting():
		_game_state.investigation.complete_revealed_action(_game_state)


func get_phase_name_key(phase: int) -> StringName:
	return _turn_manager.get_phase_name_key(phase)


func is_game_over() -> bool:
	return _game_state != null and _game_state.is_finished()


func _emit_state() -> void:
	state_changed.emit(get_snapshot())
	if _game_state.is_finished() and not _finish_notified:
		_finish_notified = true
		game_finished.emit(_game_state.result)


func _resolve_automatic_phases() -> void:
	if _game_state.is_finished() or _game_state.is_resolution_waiting():
		return
	if _game_state.current_phase == TurnManager.Phase.DRAW:
		var opening := _tutorial_run and _game_state.turn_number < 3
		if game_rules_data != null:
			_game_state.draw_cards(game_rules_data.tutorial_draw_count if opening else game_rules_data.player_draw_count)
		_enter_phase(TurnManager.Phase.INVESTIGATOR_ACTION)
		if not opening:
			_game_state.draw_investigator_cards_for_turn(_effect_resolver)
	if _game_state.current_phase != TurnManager.Phase.INVESTIGATOR_ACTION or _game_state.is_finished() or _game_state.is_resolution_waiting():
		return
	_enter_phase(TurnManager.Phase.PLAYER_ACTION)
	_effect_resolver.resolve_knowledge_event(_game_state, KnowledgeTriggerData.Event.TURN_START)


func _enter_phase(phase: TurnManager.Phase) -> void:
	_game_state.current_phase = phase
	if phase == TurnManager.Phase.INVESTIGATOR_ACTION:
		_game_state.investigation_gain_slot = -1
	_game_state.log_event(_turn_manager.get_phase_debug_name(phase))
