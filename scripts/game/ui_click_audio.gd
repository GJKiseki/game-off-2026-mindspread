extends AudioStreamPlayer


func bind_menu_buttons(menu: Node, can_play: Callable = Callable()) -> void:
	for button: BaseButton in menu.find_children("*", "BaseButton", true, false):
		button.pressed.connect(func() -> void:
			if not can_play.is_valid() or can_play.call():
				play()
		)
