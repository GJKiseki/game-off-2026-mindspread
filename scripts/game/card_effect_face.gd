@tool
extends VBoxContainer

const ICONS := {
	"wisdom": preload("res://assets/art/card/icon/wisdom.png"),
	"strength": preload("res://assets/art/card/icon/strength.png"),
	"ritual": preload("res://assets/art/card/icon/ritual.png"),
	"investigation": preload("res://assets/art/card/icon/investigation.png"),
}

const RESOURCE_NAMES := {
	"智慧": "wisdom", "智力": "wisdom", "wisdom": "wisdom",
	"力量": "strength", "strength": "strength",
	"仪式": "ritual", "仪式进度": "ritual", "进度": "ritual",
	"ritual": "ritual", "ritual progress": "ritual", "progress": "ritual",
	"调查": "investigation", "调查进度": "investigation",
	"investigation": "investigation", "investigation progress": "investigation",
}

enum EffectIconLayout { AFTER_NUMBER, OVERLAY }

# 所有卡面共用的效果字号（800×1100 设计像素），单卡可在资源上覆盖。
@export_range(1, 110, 1) var effect_font_size: int = 52:
	set(value):
		effect_font_size = value
		_refresh_if_ready()

# 资源效果的显示方式：数字后跟图标，或叠放在图标上。
@export var effect_icon_layout: EffectIconLayout = EffectIconLayout.AFTER_NUMBER:
	set(value):
		effect_icon_layout = value
		_refresh_if_ready()

# 效果区资源图标的边长（800×1100 设计像素），独立于效果文字和数字字号。
@export_range(1, 200, 1) var effect_icon_size: int = 64:
	set(value):
		effect_icon_size = value
		_refresh_if_ready()

var _description := ""
var _ink := Color.WHITE
var _font_override := 0
var _display_size := 52
var _token := RegEx.create_from_string(
	"«(wisdom|strength|ritual|investigation):([+−-]?[0-9]+)»"
	+ "|(?i:([+−-][0-9]+)[ \t]*(智慧|智力|力量|仪式进度|仪式|调查进度|调查|进度"
	+ "|wisdom\\b|strength\\b|ritual(?: progress)?\\b|investigation(?: progress)?\\b|progress\\b))"
)


func _refresh_if_ready() -> void:
	# 编辑器重载工具脚本时，属性 setter 可能先于卡文缓存恢复。
	if is_node_ready() and _token != null and typeof(_description) == TYPE_STRING and typeof(_ink) == TYPE_COLOR:
		render(_description, _ink, _font_override)


func render(description: String, ink: Color, font_override: Variant = 0) -> void:
	_description = description
	_ink = ink
	# 旧资源可能把未指定的单卡字号保存为 null，视为继承统一字号。
	_font_override = font_override if font_override is int and font_override > 0 else 0
	_display_size = _font_override if _font_override > 0 else effect_font_size
	_clear_lines()

	for line in description.replace("\\n", "\n").split("\n", false):
		var row := HFlowContainer.new()
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"h_separation", 4)
		row.add_theme_constant_override(&"v_separation", 0)
		add_child(row)
		var cursor := 0
		for token in _token.search_all(line):
			_add_phrase(row, line.substr(cursor, token.get_start() - cursor), ink)
			var resource := token.get_string(1)
			var amount := token.get_string(2)
			if resource.is_empty():
				resource = RESOURCE_NAMES[token.get_string(4).to_lower()]
				amount = token.get_string(3)
			_add_badge(row, resource, amount)
			cursor = token.get_end()
		_add_phrase(row, line.substr(cursor), ink)


func _add_phrase(row: HFlowContainer, phrase: String, ink: Color) -> void:
	phrase = phrase.strip_edges()
	if phrase.is_empty():
		return
	var label := Label.new()
	label.text = phrase
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override(&"font_color", ink)
	label.add_theme_font_size_override(&"font_size", _display_size)
	var width := label.get_theme_font(&"font").get_string_size(phrase, HORIZONTAL_ALIGNMENT_LEFT, -1, _display_size).x
	var available_width := offset_right - offset_left
	if width > available_width and available_width > 0.0:
		label.custom_minimum_size.x = available_width
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)


func _add_badge(row: HFlowContainer, resource: String, amount: String) -> void:
	var emblem := TextureRect.new()
	emblem.custom_minimum_size = Vector2.ONE * effect_icon_size
	emblem.texture = ICONS[resource]
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := Label.new()
	number.text = amount
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override(&"font_size", _display_size)

	# 数字与图标作为一个整体进入换行容器。
	if effect_icon_layout == EffectIconLayout.AFTER_NUMBER:
		var inline_badge := HBoxContainer.new()
		inline_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inline_badge.add_theme_constant_override(&"separation", 4)
		inline_badge.add_child(number)
		inline_badge.add_child(emblem)
		number.add_theme_color_override(&"font_color", _ink)
		row.add_child(inline_badge)
		return

	var overlay_badge := CenterContainer.new()
	overlay_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.add_theme_color_override(&"font_outline_color", Color(0.09, 0.07, 0.07))
	number.add_theme_constant_override(&"outline_size", roundi(_display_size * 7.0 / 52.0))
	overlay_badge.add_child(emblem)
	overlay_badge.add_child(number)
	row.add_child(overlay_badge)


func _clear_lines() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
