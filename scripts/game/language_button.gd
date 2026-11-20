extends Button


func _ready() -> void:
	pressed.connect(_switch_language)
	_refresh_label()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_label()


func _refresh_label() -> void:
	text = tr("UI_SWITCH_LANGUAGE")


func _switch_language() -> void:
	var current_language := TranslationServer.get_locale().get_slice("_", 0)
	TranslationServer.set_locale("en" if current_language == "zh" else "zh_CN")
