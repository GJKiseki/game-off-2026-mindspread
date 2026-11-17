@tool
class_name GameState
extends RefCounted

enum Result {
	NONE,
	VICTORY,
	DEFEAT,
}

var rules_data: GameRulesData
var turn_number: int = 0
var current_phase: int = TurnManager.Phase.DRAW
var result: Result = Result.NONE
var wisdom: int = 0
var strength: int = 0
var ritual_progress: int = 0
var investigation_progress: int = 0
var draw_pile: Array[PlayerCardInstance] = []
var hand: Array[PlayerCardInstance] = []
var played_cards: Array[PlayerCardInstance] = []
var discard_pile: Array[PlayerCardInstance] = []
var investigator_a: InvestigatorState
var investigator_b: InvestigatorState
var _investigator_draw_turn: int = -1


func begin(new_rules_data: GameRulesData = null) -> void:
	rules_data = new_rules_data
	turn_number = 1
	current_phase = TurnManager.Phase.DRAW
	result = Result.NONE
	wisdom = 0
	strength = 0
	ritual_progress = 0
	investigation_progress = 0
	draw_pile.clear()
	hand.clear()
	played_cards.clear()
	discard_pile.clear()
	investigator_a = InvestigatorState.new()
	investigator_b = InvestigatorState.new()
	_investigator_draw_turn = -1
	if rules_data != null:
		wisdom = rules_data.initial_wisdom
		strength = rules_data.initial_strength
		_build_player_deck()
		investigator_a.begin(rules_data.investigator_a)
		investigator_b.begin(rules_data.investigator_b)
	else:
		investigator_a.begin(null)
		investigator_b.begin(null)


func draw_investigator_cards_for_turn() -> bool:
	if _investigator_draw_turn == turn_number:
		return false
	_investigator_draw_turn = turn_number
	# 固定按调查员 A、B 顺序翻牌；两个状态对象只操作自己的牌堆。
	if investigator_a != null:
		investigator_a.draw_one()
	if investigator_b != null:
		investigator_b.draw_one()
	return true


func draw_cards(requested_count: int) -> int:
	if requested_count <= 0:
		return 0

	var drawn_count: int = 0
	while drawn_count < requested_count:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			_reshuffle_discard_into_draw_pile()
		hand.append(draw_pile.pop_back())
		drawn_count += 1
	return drawn_count


func play_card(card_instance: PlayerCardInstance) -> bool:
	var card_index: int = hand.find(card_instance)
	if card_index < 0:
		return false
	played_cards.append(hand.pop_at(card_index))
	return true


func discard_hand_and_played_cards() -> int:
	var discarded_count: int = hand.size() + played_cards.size()
	discard_pile.append_array(hand)
	discard_pile.append_array(played_cards)
	hand.clear()
	played_cards.clear()
	return discarded_count


func clear_turn_resources() -> void:
	wisdom = 0
	strength = 0


func finish(final_result: Result) -> bool:
	if result != Result.NONE or final_result == Result.NONE:
		return false
	result = final_result
	return true


func is_finished() -> bool:
	return result != Result.NONE


func make_snapshot() -> Dictionary:
	return {
		"turn_number": turn_number,
		"current_phase": current_phase,
		"result": result,
		"is_game_over": is_finished(),
		"wisdom": wisdom,
		"strength": strength,
		"ritual_progress": ritual_progress,
		"investigation_progress": investigation_progress,
		"draw_pile_count": draw_pile.size(),
		"hand": hand.duplicate(),
		"played_cards": played_cards.duplicate(),
		"discard_pile_count": discard_pile.size(),
		"investigator_a": investigator_a.make_snapshot() if investigator_a != null else {},
		"investigator_b": investigator_b.make_snapshot() if investigator_b != null else {},
	}


func _build_player_deck() -> void:
	if rules_data == null:
		return
	for entry in rules_data.initial_player_deck:
		if entry == null or entry.card_data == null:
			push_warning("玩家初始牌组包含空卡牌定义，已跳过该条目。")
			continue
		if entry.quantity <= 0:
			continue
		for _copy_index in range(entry.quantity):
			draw_pile.append(PlayerCardInstance.new(entry.card_data))
	draw_pile.shuffle()


func _reshuffle_discard_into_draw_pile() -> void:
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	draw_pile.shuffle()
