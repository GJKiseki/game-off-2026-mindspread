extends Control

const PLAYER_CARD_VIEW_SCENE: PackedScene = preload("res://scenes/ui/player_card_view.tscn")

@onready var title_label: Label = %TitleLabel
@onready var phase_label: Label = %PhaseLabel
@onready var investigator_reveal_label: Label = %InvestigatorRevealLabel
@onready var wisdom_label: Label = %WisdomLabel
@onready var strength_label: Label = %StrengthLabel
@onready var draw_pile_back_label: Label = %DrawPileBackLabel
@onready var draw_pile_count_label: Label = %DrawPileCountLabel
@onready var played_header_label: Label = %PlayedHeaderLabel
@onready var played_cards_container: HBoxContainer = %PlayedCardsContainer
@onready var discard_pile_back_label: Label = %DiscardPileBackLabel
@onready var discard_pile_count_label: Label = %DiscardPileCountLabel
@onready var hand_header_label: Label = %HandHeaderLabel
@onready var hand_cards_container: HBoxContainer = %HandCardsContainer
@onready var advance_button: Button = %AdvanceButton
@onready var back_button: Button = %BackButton
@onready var game_controller: GameController = %GameController


func _ready() -> void:
	title_label.text = tr("UI_GAME_SCREEN_TITLE")
	draw_pile_back_label.text = tr("UI_CARD_BACK")
	played_header_label.text = tr("UI_PLAYED_CARDS")
	discard_pile_back_label.text = tr("UI_CARD_BACK")
	advance_button.text = tr("UI_END_TURN")
	back_button.text = tr("UI_BACK_TO_MENU")
	game_controller.state_changed.connect(_on_game_state_changed)
	advance_button.pressed.connect(_on_advance_button_pressed)
	back_button.pressed.connect(_on_back_button_pressed)
	%InvestigationPanel.defeat_requested.connect(_on_defeat_investigator_requested)
	%ResultPanel.restart_requested.connect(_on_restart_requested)
	%ResultPanel.menu_requested.connect(_on_back_button_pressed)
	%CardSelectionPanel.confirmed.connect(_on_card_selection_confirmed)
	game_controller.start_game()


func _on_game_state_changed(snapshot: Dictionary) -> void:
	var phase_name: String = tr(game_controller.get_phase_name_key(snapshot["current_phase"]))
	phase_label.text = tr("UI_TURN_PHASE_STATUS") % [snapshot["turn_number"], phase_name]
	if snapshot["result"] == GameState.Result.VICTORY:
		phase_label.text = tr("UI_VICTORY")
	elif snapshot["result"] == GameState.Result.DEFEAT:
		phase_label.text = tr("UI_DEFEAT")
	var investigation: Dictionary = snapshot["investigation"]
	var can_defeat: bool = not snapshot["is_game_over"] and snapshot["current_phase"] == TurnManager.Phase.PLAYER_ACTION
	%InvestigationPanel.refresh(investigation, snapshot["strength"], can_defeat)
	investigator_reveal_label.text = tr("UI_INVESTIGATION_REVEAL") % (
		tr(investigation["latest_card_name_key"]) if investigation["latest_card_name_key"] != &"" else tr("UI_NO_INVESTIGATION_CARD")
	)
	var breakdown: Dictionary = snapshot["last_investigation_breakdown"]
	if not breakdown.is_empty():
		var sources: PackedStringArray = [tr("UI_INVESTIGATION_BASE") % breakdown["base"]]
		for source in breakdown["sources"]:
			var key: StringName = source["name_key"]
			var source_name: String = tr(key if key != &"" else &"UI_INVESTIGATOR_CARD")
			sources.append(tr("UI_INVESTIGATION_SOURCE") % [source_name, source["amount"]])
		investigator_reveal_label.text = tr("UI_REVEAL_AND_PRESSURE") % [
			investigator_reveal_label.text, breakdown["total"], tr("UI_LIST_SEPARATOR").join(sources)
		]
	draw_pile_count_label.text = tr("UI_DRAW_PILE_COUNT") % snapshot["draw_pile_count"]
	discard_pile_count_label.text = tr("UI_DISCARD_PILE_COUNT") % snapshot["discard_pile_count"]
	wisdom_label.text = tr("UI_WISDOM_COUNT") % snapshot["wisdom"]
	strength_label.text = tr("UI_STRENGTH_COUNT") % snapshot["strength"]
	var hand_header_key: StringName = &"UI_HAND_HEADER_ACTION"
	if snapshot["current_phase"] != TurnManager.Phase.PLAYER_ACTION:
		hand_header_key = &"UI_HAND_HEADER"
	hand_header_label.text = tr(hand_header_key) % snapshot["hand"].size()
	advance_button.disabled = snapshot["is_game_over"] or snapshot["current_phase"] != TurnManager.Phase.PLAYER_ACTION
	_refresh_card_row(hand_cards_container, snapshot["hand"], not snapshot["is_game_over"] and snapshot["current_phase"] == TurnManager.Phase.PLAYER_ACTION)
	_refresh_card_row(played_cards_container, snapshot["played_cards"], false)
	_refresh_market(snapshot)
	%ResultPanel.refresh(snapshot)
	var selection: Dictionary = snapshot["pending_selection"]
	%CardSelectionPanel.refresh(selection)
	$MarginContainer.process_mode = Node.PROCESS_MODE_DISABLED if snapshot["is_game_over"] or not selection.is_empty() else Node.PROCESS_MODE_INHERIT


func _refresh_card_row(
	container: HBoxContainer,
	cards: Array,
	can_play: bool,
) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
	for card_instance in cards:
		var card_view := PLAYER_CARD_VIEW_SCENE.instantiate() as PlayerCardView
		container.add_child(card_view)
		card_view.setup(card_instance, can_play)
		if can_play:
			card_view.selected.connect(_on_card_selected)


func _on_card_selected(card_instance: PlayerCardInstance) -> void:
	game_controller.play_card(card_instance)


func _on_advance_button_pressed() -> void:
	game_controller.advance_phase()


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_defeat_investigator_requested(assistant: AssistantInstance) -> void:
	game_controller.defeat_investigator(assistant)


func _refresh_market(snapshot: Dictionary) -> void:
	_refresh_purchase_feedback(snapshot["last_purchase"])
	%MarketHeader.text = tr("UI_PROGRESS_MARKET_HEADER") % [snapshot["market"]["supply_count"], snapshot["ritual_progress"], snapshot["ritual_victory_target"], snapshot["investigation_progress"], snapshot["investigation_limit"], snapshot["claimed_milestone_ids"].size()]
	for child in %MarketCards.get_children():
		%MarketCards.remove_child(child)
		child.queue_free()
	var slots: Array = snapshot["market"]["slots"]
	for index in range(slots.size()):
		var card: PlayerCardInstance = slots[index]
		var quote: Dictionary = snapshot["market"]["quotes"][index]
		if quote["surcharge"] > 0:
			var source_key: StringName = quote["source_name_key"]
			var source := tr(source_key if source_key != &"" else &"UI_INVESTIGATOR_CARD")
			%MarketHeader.text += tr("UI_MARKET_SURCHARGE_SLOT") % [index + 1, source, quote["surcharge"]]
		if card == null:
			var empty := Label.new()
			empty.custom_minimum_size = Vector2(116.36364, 160)
			empty.text = tr("UI_MARKET_EMPTY")
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			%MarketCards.add_child(empty)
			continue
		var view := PLAYER_CARD_VIEW_SCENE.instantiate() as PlayerCardView
		%MarketCards.add_child(view)
		view.setup(card, quote["can_buy"], quote)
		view.selected.connect(_on_market_selected.bind(index))


func _on_market_selected(card: PlayerCardInstance, index: int) -> void:
	game_controller.buy_market_card(index, card)


func _on_restart_requested() -> void:
	game_controller.start_game()


func _refresh_purchase_feedback(receipt: Dictionary) -> void:
	%PurchaseFeedback.visible = not receipt.is_empty()
	if receipt.is_empty():
		%PurchaseFeedback.text = ""
		return
	var values: Array = [tr(receipt["name_key"]), receipt["wisdom_before"], receipt["cost"], receipt["wisdom_after_payment"], receipt["wisdom_after_rewards"]]
	if receipt["milestones"].is_empty():
		%PurchaseFeedback.text = tr("UI_PURCHASE_RECEIPT") % values
	else:
		var milestones: PackedStringArray = []
		for milestone in receipt["milestones"]:
			milestones.append(tr("UI_MILESTONE_REWARD_DETAIL") % [tr(milestone["name_key"]), tr(milestone["description_key"])])
		values.append(tr("UI_LIST_SEPARATOR").join(milestones))
		%PurchaseFeedback.text = tr("UI_PURCHASE_RECEIPT_REWARD") % values


func _on_card_selection_confirmed(request_id: int, cards: Array[PlayerCardInstance]) -> void:
	game_controller.confirm_card_selection(request_id, cards)
