@tool
class_name GameController
extends Node

signal state_changed(snapshot: Dictionary)
signal game_finished(result: GameState.Result)

# 指定此场景使用的静态规则与初始牌组 Resource。
@export var game_rules_data: GameRulesData

var _game_state: GameState
var _turn_manager := TurnManager.new()
var _effect_resolver := EffectResolver.new()
var _finish_notified: bool = false


func start_game() -> void:
	_finish_notified = false
	_game_state = GameState.new()
	_game_state.begin(game_rules_data)
	_game_state.add_ritual_progress(0, _effect_resolver)
	if _game_state.is_finished():
		_emit_state()
		return
	if _game_state.current_phase == TurnManager.Phase.DRAW and game_rules_data != null:
		_game_state.draw_cards(game_rules_data.player_draw_count)
	_resolve_automatic_phases()
	_emit_state()


func advance_phase() -> bool:
	if _game_state == null or _game_state.is_finished():
		return false

	if _game_state.current_phase != TurnManager.Phase.PLAYER_ACTION:
		return false
	_game_state.current_phase = TurnManager.Phase.DISCARD
	_game_state.discard_hand_and_played_cards()
	_game_state.clear_turn_resources()
	_game_state.increase_investigation_at_discard()
	if _game_state.is_finished():
		_emit_state()
		return true
	_game_state.turn_number += 1
	_game_state.current_phase = TurnManager.Phase.DRAW
	if game_rules_data != null:
		_game_state.draw_cards(game_rules_data.player_draw_count)
	_resolve_automatic_phases()
	_emit_state()
	return true


func play_card(card_instance: PlayerCardInstance) -> bool:
	if _game_state == null or _game_state.is_finished():
		return false
	if _game_state.current_phase != TurnManager.Phase.PLAYER_ACTION:
		return false
	if not _game_state.play_card(card_instance):
		return false
	_effect_resolver.resolve_card(card_instance, _game_state)
	_emit_state()
	return true


func finish_game(result: GameState.Result) -> bool:
	if _game_state == null or not _game_state.finish(result):
		return false
	_emit_state()
	return true


func defeat_assistant(assistant: AssistantInstance) -> bool:
	return attack(assistant)


func attack(target: Variant) -> bool:
	if _game_state == null or not _game_state.attack(target):
		return false
	if target is AssistantInstance:
		_effect_resolver.resolve_effects(target.card_data.defeat_effects, _game_state)
	_emit_state()
	return true


func attack_investigator(slot: int) -> bool:
	if _game_state == null or (slot != 0 and slot != 1):
		return false
	return attack(_game_state.investigator_a if slot == 0 else _game_state.investigator_b)


func get_snapshot() -> Dictionary:
	if _game_state == null:
		return {}
	return _game_state.make_snapshot()


func buy_market_card(index: int, expected_card: PlayerCardInstance) -> bool:
	if _game_state == null or not _game_state.buy_market_card(index, expected_card):
		return false
	_emit_state()
	return true


func get_phase_name_key(phase: int) -> StringName:
	return _turn_manager.get_phase_name_key(phase)


func is_game_over() -> bool:
	return _game_state != null and _game_state.is_finished()


func _emit_state() -> void:
	state_changed.emit(_game_state.make_snapshot())
	if _game_state.is_finished() and not _finish_notified:
		_finish_notified = true
		game_finished.emit(_game_state.result)


func _resolve_automatic_phases() -> void:
	_game_state.current_phase = TurnManager.Phase.INVESTIGATOR_ACTION
	_game_state.draw_investigator_cards_for_turn(_effect_resolver)
	if _game_state.is_finished():
		return
	var investigator_a_snapshot: Dictionary = _game_state.investigator_a.make_snapshot()
	var investigator_b_snapshot: Dictionary = _game_state.investigator_b.make_snapshot()
	print("回合%d：调查员 A 翻开 %s；调查员 B 翻开 %s" % [
		_game_state.turn_number,
		String(investigator_a_snapshot["latest_card_id"]),
		String(investigator_b_snapshot["latest_card_id"]),
	])
	_game_state.current_phase = TurnManager.Phase.PLAYER_ACTION
	print("回合%d：玩家行动阶段" % _game_state.turn_number)
