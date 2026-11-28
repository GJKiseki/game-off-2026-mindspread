@tool
extends Control

# 所有子节点使用 800×1100 设计画布坐标，运行时统一等比缩放。
const CARD_TEXT = preload("res://scripts/game/player_card_text.gd")
const PLAYER_FRAME = preload("res://assets/art/card/background/player_card.png")
const INVESTIGATOR_FRAME = preload("res://assets/art/card/background/investigator_card.png")
const INVESTIGATOR_BACK = preload("res://assets/art/card/background/investigator_card_back.png")

var _player_definition: PlayerCardData
var _investigation_definition: InvestigationCardData
var _market_quote: Dictionary = {}
var _show_price_note: bool = false

const TYPE_KEYS := {
	PlayerCardData.CardType.UNSPECIFIED: &"UI_PLAYER_CARD",
	PlayerCardData.CardType.CULTIST: &"CARD_TYPE_CULTIST",
	PlayerCardData.CardType.MONSTER: &"CARD_TYPE_MONSTER",
	PlayerCardData.CardType.DEEP_ONE: &"CARD_TYPE_DEEP_ONE",
	PlayerCardData.CardType.KNOWLEDGE: &"UI_KNOWLEDGE_CARD",
	PlayerCardData.CardType.INVESTIGATOR: &"UI_INVESTIGATOR_CARD",
}
const ICON_TEMPLATES := {
	&"CARD_EFFECT_GAIN_WISDOM": "«wisdom:+{amount}»",
	&"CARD_EFFECT_GAIN_STRENGTH": "«strength:+{amount}»",
	&"CARD_EFFECT_ADD_RITUAL": "«ritual:+{amount}»",
	&"CARD_EFFECT_ADD_INVESTIGATION": "«investigation:+{amount}»",
	&"CARD_EFFECT_REDUCE_INVESTIGATION": "«investigation:−{amount}»",
}
const DESIGN_SIZE := Vector2(800, 1100)
const TITLE_FONT_OVERRIDE := &"_card_title_spacing_override"

# 编辑器预览所用的卡牌定义；仅影响场景预览，游戏内由 setup 传入真实卡牌。
@export var preview_card: PlayerCardData:
	set(value):
		preview_card = value
		if is_node_ready() and Engine.is_editor_hint():
			_refresh_preview()
# 编辑器专用：指定调查员资源可预览独立效果区，清空后恢复玩家卡预览。
@export var preview_investigator: AssistantData:
	set(value):
		preview_investigator = value
		if is_node_ready() and Engine.is_editor_hint():
			_refresh_preview()
# 单独打开卡面场景时的整卡预览尺寸（像素），如 800×1100 或 400×550；嵌入实例由父场景布局决定。
@export var preview_size: Vector2 = Vector2(800, 1100):
	set(value):
		preview_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		if is_node_ready():
			_apply_preview_size()

# 编辑器预览语言：简体中文或英文；仅影响预览，不更改游戏语言设置。
@export_enum("zh_CN", "en") var preview_language: String = "zh_CN"

@export_group("标题字间距")
## 玩家卡牌标题的额外字间距（卡面设计像素）。0 沿用原字体，正值加宽，负值收紧。
@export_range(-16, 32, 1) var player_title_glyph_spacing: int = 0:
	set(value):
		player_title_glyph_spacing = value
		if is_node_ready():
			_refresh_title_spacing()
## 调查员、行动卡和暴露行踪的标题字间距（卡面设计像素）。0 沿用原字体，正值加宽，负值收紧。
@export_range(-16, 32, 1) var investigation_title_glyph_spacing: int = 0:
	set(value):
		investigation_title_glyph_spacing = value
		if is_node_ready():
			_refresh_title_spacing()

var _translation: Translation
var _translation_language: String = ""

var _preview_signature: Array = [] # 仅缓存内容，保留手动布局

func _ready() -> void:
	if not resized.is_connected(_layout_face):
		resized.connect(_layout_face)
	_refresh_title_spacing()
	if Engine.is_editor_hint():
		# 等编辑器完成场景切换并设置当前场景根节点。
		_apply_preview_size.call_deferred()
		_refresh_preview()
	_layout_face()
	set_process(Engine.is_editor_hint())

func _refresh_title_spacing() -> void:
	var player_spacing := player_title_glyph_spacing
	var investigation_spacing := investigation_title_glyph_spacing
	if _player_definition != null and _player_definition.title_glyph_spacing >= -16:
		if _player_definition.card_type == PlayerCardData.CardType.INVESTIGATOR:
			investigation_spacing = _player_definition.title_glyph_spacing
		else:
			player_spacing = _player_definition.title_glyph_spacing
	elif _investigation_definition != null and _investigation_definition.title_glyph_spacing >= -16:
		investigation_spacing = _investigation_definition.title_glyph_spacing
	_apply_title_spacing($Design/Name, player_spacing)
	_apply_title_spacing($Design/InvestigationName, investigation_spacing)


func _apply_title_spacing(label: Label, spacing: int) -> void:
	var font := label.get_theme_font(&"font")
	var had_override := label.has_theme_font_override(&"font")
	# 从标签现有字体恢复原设置，避免工具脚本重新加载时依赖已丢失的缓存。
	if font is FontVariation and font.has_meta(TITLE_FONT_OVERRIDE) and had_override:
		if spacing != 0 and font.spacing_glyph == spacing:
			return
		had_override = font.get_meta(TITLE_FONT_OVERRIDE)
		font = font.base_font
	elif spacing == 0:
		return
	if spacing == 0:
		if had_override:
			label.add_theme_font_override(&"font", font)
		else:
			label.remove_theme_font_override(&"font")
		return
	var variation := FontVariation.new()
	variation.base_font = font
	variation.set_meta(TITLE_FONT_OVERRIDE, had_override)
	variation.spacing_glyph = spacing
	label.add_theme_font_override(&"font", variation)

func _apply_preview_size() -> void:
	# 嵌入的卡面由父场景排版；预览尺寸只应用到当前编辑的独立卡面。
	if Engine.is_editor_hint() and is_inside_tree() and get_tree().edited_scene_root == self:
		size = preview_size

func _process(_delta: float) -> void:
	# Inspector 内修改资源字段也实时更新；只更新内容，不覆盖手工调整的节点位置和大小。
	if Engine.is_editor_hint():
		_refresh_preview()

func _refresh_preview() -> void:
	if preview_investigator != null:
		var definition := preview_investigator
		var signature: Array = [
			definition, definition.art, definition.name_key, definition.description_key,
			definition.face_effect_font_size, definition.title_glyph_spacing, definition.defeat_strength_cost, preview_language,
			definition.investigation_pressure_per_round, definition.market_surcharge_slot, definition.market_surcharge,
			definition.defeat_effects.map(func(effect): return [effect.effect_type, effect.amount] if effect != null else []),
			$Design/InvestigatorEffectBody.offset_right - $Design/InvestigatorEffectBody.offset_left,
		]
		if signature != _preview_signature:
			_preview_signature = signature
			setup_investigation(definition)
		return
	if preview_card == null:
		return
	var signature: Array = [
		preview_card.art, preview_card.frame_texture, preview_card.name_key, preview_card.wisdom_cost,
		preview_card.ritual_progress_on_purchase, preview_card.show_purchase_cost, preview_card.faction,
		preview_card.card_type, preview_card.face_effect_font_size, preview_card.title_glyph_spacing, _player_description(preview_card), preview_language,
	]
	if signature == _preview_signature:
		return
	_preview_signature = signature
	setup(preview_card)

func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or not is_node_ready() or Engine.is_editor_hint():
		return
	if _player_definition != null:
		_render_player()
	elif _investigation_definition != null:
		_render_investigation()


func setup(definition: PlayerCardData, market_quote: Dictionary = {}, show_price_note: bool = false) -> void:
	if definition == null:
		return
	_player_definition = definition
	_investigation_definition = null
	_market_quote = market_quote
	_show_price_note = show_price_note
	_render_player()
	if is_node_ready():
		_refresh_title_spacing()


func _render_player() -> void:
	var definition := _player_definition
	var description := _player_description(definition)
	$Design/PriceNote.text = ""
	if _show_price_note and _market_quote.get("surcharge", 0) > 0:
		var source_key: StringName = _market_quote["source_name_key"]
		var source := _text(source_key if source_key != &"" else &"UI_INVESTIGATOR_CARD")
		var names := PackedStringArray()
		for key in _market_quote.get("source_name_keys", []):
			names.append(_text(key))
		if not names.is_empty():
			source = " + ".join(names)
		var price_note := _text(&"UI_MARKET_PRICE_NOTE") % [source, _market_quote["base"], _market_quote["price"]]
		$Design/PriceNote.text = price_note
	var frame: Texture2D = definition.frame_texture if definition.frame_texture != null else PLAYER_FRAME
	var title := CARD_TEXT.localized_field(definition, definition.name_key, _text)
	var displayed_cost: int = _market_quote.get("price", definition.wisdom_cost)
	var kind := _text(TYPE_KEYS[definition.card_type])
	var investigator := definition.card_type == PlayerCardData.CardType.INVESTIGATOR
	var uses_investigator_back := frame == INVESTIGATOR_BACK
	_set_face(frame, definition.art, title, kind, str(displayed_cost) if definition.show_purchase_cost else "")
	$Design/Name.visible = not investigator
	$Design/InvestigationName.text = title
	$Design/InvestigationName.visible = investigator
	$Design/ActionTextBacking.visible = uses_investigator_back
	$Design/Kind.add_theme_color_override(&"font_color", Color(0.96, 0.92, 0.79) if investigator else Color(0.19, 0.15, 0.13))
	$Design/Kind.remove_theme_color_override(&"font_shadow_color")
	$Design/Frame.flip_h = false
	_render_effect_body(description, investigator, definition.face_effect_font_size, uses_investigator_back)
	$Design/Cost.modulate = Color(1.0, 0.8, 0.45) if _market_quote.get("surcharge", 0) > 0 else Color.WHITE
	$Design/CostIcon.visible = definition.show_purchase_cost
	$Design/PurchaseRitual.text = str(definition.ritual_progress_on_purchase)
	$Design/PurchaseRitual.visible = definition.ritual_progress_on_purchase > 0
	$Design/RitualIcon.visible = $Design/PurchaseRitual.visible
	$Design/InvestigatorPortrait.hide()
	$Design/DefeatIcon.hide()
	$Design/DefeatCost.hide()
	$Design/DefeatProgressIcon.hide()
	$Design/DefeatProgress.hide()


func setup_investigation(definition: InvestigationCardData) -> void:
	_player_definition = null
	_investigation_definition = definition
	_render_investigation()
	if is_node_ready():
		_refresh_title_spacing()


func _render_investigation() -> void:
	var definition := _investigation_definition
	var kind := _text(&"UI_ACTION_CARD")
	var title := CARD_TEXT.localized_field(definition, definition.name_key, _text)
	var cost := ""
	var defeat_progress := 0
	var lines := PackedStringArray()
	var is_action := definition is InvestigationActionData
	if definition is AssistantData:
		kind = _text(&"UI_INVESTIGATOR_CARD")
		cost = str(definition.defeat_strength_cost)
		if definition.investigation_pressure_per_round > 0:
			lines.append(_face_text(&"UI_CARD_ROUND_PRESSURE") % definition.investigation_pressure_per_round)
		if definition.market_surcharge_slot > 0 and definition.market_surcharge > 0:
			lines.append(_face_text(&"UI_CARD_MARKET_SURCHARGE") % [definition.market_surcharge_slot, definition.market_surcharge])
		var other_rewards: Array[EffectData] = []
		for effect in definition.defeat_effects:
			if effect == null:
				continue
			if effect.effect_type == EffectData.EffectType.ADD_INVESTIGATION_PROGRESS and effect.amount < 0:
				defeat_progress += effect.amount
			else:
				other_rewards.append(effect)
		for reward in CARD_TEXT.effect_lines(definition.card_id, other_rewards, _face_text):
			lines.append(_face_text(&"UI_CARD_DEFEAT_REWARD") % reward)
	elif is_action and definition.description_key == &"":
		lines = CARD_TEXT.effect_lines(definition.card_id, definition.effects, _face_text)
	if lines.is_empty() and defeat_progress == 0:
		lines.append(_text(&"UI_CARD_NO_EFFECT"))
	_set_face(INVESTIGATOR_BACK if is_action else INVESTIGATOR_FRAME, null, title if not title.is_empty() else kind, kind, "")
	$Design/Name.hide()
	$Design/InvestigationName.text = $Design/Name.text
	$Design/InvestigationName.show()
	$Design/ActionTextBacking.visible = is_action
	$Design/Kind.add_theme_color_override(&"font_color", Color(0.96, 0.92, 0.79))
	$Design/Frame.flip_h = false
	$Design/PriceNote.text = ""
	var description := _text(definition.description_key).replace("\\n", "\n") if definition.description_key != &"" else "\n".join(lines)
	_render_effect_body(description, not is_action, definition.face_effect_font_size)
	$Design/CostIcon.hide()
	$Design/PurchaseRitual.hide()
	$Design/RitualIcon.hide()
	$Design/DefeatCost.text = cost
	$Design/DefeatCost.visible = not cost.is_empty()
	$Design/DefeatIcon.visible = not cost.is_empty()
	$Design/DefeatProgress.text = str(defeat_progress)
	$Design/DefeatProgress.visible = defeat_progress < 0
	$Design/DefeatProgressIcon.visible = $Design/DefeatProgress.visible
	$Design/InvestigatorPortrait.texture = definition.art
	$Design/InvestigatorPortrait.visible = not is_action and definition.art != null


func _render_effect_body(description: String, investigator: bool, font_size: Variant, dark_background: bool = false) -> void:
	$Design/EffectBody.visible = not investigator
	$Design/InvestigatorEffectBody.visible = investigator
	var body = $Design/InvestigatorEffectBody if investigator else $Design/EffectBody
	var ink := Color(0.15, 0.13, 0.16) if investigator and not dark_background else Color(0.99, 0.97, 0.88)
	body.render(description, ink, font_size)


func make_card_preview() -> Control:
	if _investigation_definition == null:
		return null
	var preview = load("res://scenes/ui/art_card_face.tscn").instantiate()
	preview.setup_investigation(_investigation_definition)
	return preview


func keyword_help_text() -> String:
	if _player_definition == null:
		return ""
	var has_echo := not _player_definition.echo_effects.is_empty()
	var has_sacrifice := _player_definition.sacrifice_after_play or _has_sacrifice(_player_definition.effects) or _has_sacrifice(_player_definition.purchase_effects)
	for trigger in _player_definition.knowledge_triggers:
		if trigger != null:
			has_echo = has_echo or trigger.event == KnowledgeTriggerData.Event.FIRST_ECHO
			has_sacrifice = has_sacrifice or trigger.event == KnowledgeTriggerData.Event.FIRST_SACRIFICE or _has_sacrifice(trigger.effects)
	var entries := PackedStringArray()
	if has_echo:
		entries.append(_text(&"UI_CARD_KEYWORD_ECHO"))
	if has_sacrifice:
		entries.append(_text(&"UI_CARD_KEYWORD_SACRIFICE"))
	return "\n\n".join(entries)


func _has_sacrifice(effects: Array[EffectData]) -> bool:
	for effect in effects:
		if effect != null and effect.effect_type == EffectData.EffectType.SACRIFICE_HAND:
			return true
	return false


func set_illustration_only() -> void:
	var illustration: Texture2D
	if _player_definition != null:
		illustration = _player_definition.art
	elif _investigation_definition != null:
		illustration = _investigation_definition.art
	# 缺图时保留原卡面，方便辨认无插画的牌。
	$SmallIllustration.texture = illustration
	$SmallIllustration.visible = illustration != null
	$Design.visible = illustration == null


func get_small_illustration() -> TextureRect:
	return $SmallIllustration if $SmallIllustration.visible else null


func blend_hover_illustration(illustration: Texture2D, progress: float) -> void:
	$SmallIllustration.texture = illustration
	$SmallIllustration.visible = progress < 1.0
	$SmallIllustration.modulate.a = 1.0 - progress
	$Design.modulate.a = progress


func _set_face(frame: Texture2D, illustration: Texture2D, title: String, kind: String, cost: String) -> void:
	$Design/Illustration.texture = illustration
	$Design/Frame.texture = frame
	$Design/Name.text = title
	$Design/Cost.text = cost
	$Design/Kind.text = kind


func _layout_face() -> void:
	var factor: float = minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	$Design.scale = Vector2.ONE * factor
	$Design.position = (size - DESIGN_SIZE * factor) * 0.5

func _text(key: StringName) -> String:
	if not Engine.is_editor_hint():
		return tr(key)
	# 编辑器自身不加载项目翻译，单独读取项目表，避免把本地化 Key 当正文显示。
	if _translation_language != preview_language:
		_translation_language = preview_language
		_translation = load("res://localization/translations.%s.translation" % preview_language) as Translation
	if _translation != null:
		var message: StringName = _translation.get_message(key)
		if message != &"":
			return String(message)
	return String(key)


func _player_description(card: PlayerCardData) -> String:
	if card.face_description_key != &"":
		return _text(card.face_description_key).replace("\\n", "\n")
	return CARD_TEXT.description(card, _face_text)


func _face_text(key: StringName) -> String:
	if ICON_TEMPLATES.has(key):
		return ICON_TEMPLATES[key]
	var compact := StringName("FACE_" + String(key))
	var value := _text(compact)
	return value.replace("\\n", "\n") if value != String(compact) else _text(key)
