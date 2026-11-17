extends Control

signal restart_requested
signal menu_requested

func _ready() -> void:
	%RestartButton.text = tr("UI_RESTART_GAME")
	%ResultMenuButton.text = tr("UI_BACK_TO_MENU")
	%RestartButton.pressed.connect(func(): restart_requested.emit())
	%ResultMenuButton.pressed.connect(func(): menu_requested.emit())

func refresh(snapshot: Dictionary) -> void:
	var was_visible: bool = visible
	visible = snapshot["is_game_over"]
	if not visible:
		if was_visible:
			%RestartButton.release_focus()
		return
	%ResultTitle.text = tr("UI_VICTORY" if snapshot["result"] == GameState.Result.VICTORY else "UI_DEFEAT")
	var reason: StringName = &"UI_RESULT_INVESTIGATION"
	if snapshot["result"] == GameState.Result.VICTORY:
		reason = &"UI_RESULT_COMBAT" if snapshot["investigator_team"]["current_hp"] == 0 else &"UI_RESULT_RITUAL"
	%ResultReason.text = tr(reason)
	%ResultTurn.text = tr("UI_RESULT_TURN") % snapshot["turn_number"]
	%ResultProgress.text = tr("UI_RESULT_PROGRESS") % [snapshot["ritual_progress"], snapshot["ritual_victory_target"], snapshot["investigation_progress"], snapshot["investigation_limit"]]
	%ResultMilestones.text = tr("UI_RESULT_MILESTONES") % snapshot["claimed_milestone_ids"].size()
	if not was_visible:
		%RestartButton.grab_focus()
