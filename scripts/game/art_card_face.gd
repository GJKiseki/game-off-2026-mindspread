@tool
extends Control

# 所有子节点使用 800×1100 设计画布坐标，运行时统一等比缩放。
const CARD_TEXT = preload("res://scripts/game/player_card_text.gd")
const PLAYER_FRAME = preload("res://assets/art/card/background/Card.png")
const INVESTIGATOR_FRAME = preload("res://assets/art/card/background/Investigator_Card.png")

var _player_definition: PlayerCardData
var _investigation_definition: InvestigationCardData
var _market_quote: Dictionary = {}
var _show_price_note: bool = false
var _allow_investigation_preview: bool = false

const DESIGN_SIZE := Vector2(800, 1100)

# 编辑器预览所用的卡牌定义；仅影响场景预览，游戏内由 setup 传入真实卡牌。
@export var preview_card: PlayerCardData:
	set(value):
		preview_card = value
		if is_node_ready() and Engine.is_editor_hint():
			_refresh_preview()
# 编辑器预览的整卡尺寸（像素）；建议 800×1100 原尺寸或 400×550 半尺寸，均需为正数。
@export var preview_size: Vector2 = Vector2(800, 1100):
	set(value):
		preview_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		if is_node_ready() and Engine.is_editor_hint():
			size = preview_size
			_layout_face()

# 编辑器预览语言：简体中文或英文；仅影响预览，不更改游戏语言设置。
@export_enum("zh_CN", "en") var preview_language: String = "zh_CN"

var _translation: Translation
var _translation_language: String = ""

var _preview_signature: Array = [] # 仅缓存内容，保留手动布局

func _ready() -> void:
	if not resized.is_connected(_layout_face):
		resized.connect(_layout_face)
	if Engine.is_editor_hint():
		size = preview_size
		_refresh_preview()
	_layout_face()
	set_process(Engine.is_editor_hint())

func _process(_delta: float) -> void:
	# Inspector 内修改资源字段也实时更新；只更新内容，不覆盖手工调整的节点位置和大小。
	if Engine.is_editor_hint():
		_refresh_preview()

func _refresh_preview() -> void:
	if preview_card == null:
		return
	var signature: Array = [preview_card.art, preview_card.frame_texture, preview_card.name_key, preview_card.description_key, preview_card.wisdom_cost, preview_card.ritual_progress_on_purchase, preview_language]
	# Resource 引用本身不变时，子效果的类型或数值仍可能在 Inspector 被修改。
	for effect in preview_card.effects:
		if effect != null:
			signature.append([effect.effect_type, effect.amount])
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


func _render_player() -> void:
	var definition := _player_definition
	var description: String = CARD_TEXT.description(definition, _text)
	if _show_price_note and _market_quote.get("surcharge", 0) > 0:
		var source_key: StringName = _market_quote["source_name_key"]
		var source := _text(source_key if source_key != &"" else &"UI_INVESTIGATOR_CARD")
		var price_note := _text(&"UI_MARKET_PRICE_NOTE") % [source, _market_quote["base"], _market_quote["price"]]
		description = price_note if description.is_empty() else "%s\n%s" % [price_note, description]
	var frame: Texture2D = definition.frame_texture if definition.frame_texture != null else PLAYER_FRAME
	var title := CARD_TEXT.localized_field(definition, definition.name_key, _text)
	var displayed_cost: int = _market_quote.get("price", definition.wisdom_cost)
	_set_face(frame, definition.art, title, description, _text(&"UI_PLAYER_CARD"), str(displayed_cost))
	$Design/Cost.modulate = Color(1.0, 0.8, 0.45) if _market_quote.get("surcharge", 0) > 0 else Color.WHITE
	$Design/PurchaseRitual.text = str(definition.ritual_progress_on_purchase)
	$Design/PurchaseRitual.visible = definition.ritual_progress_on_purchase > 0


func setup_investigation(definition: InvestigationCardData, allow_preview: bool = false) -> void:
	_player_definition = null
	_investigation_definition = definition
	_allow_investigation_preview = allow_preview
	_render_investigation()
	if allow_preview:
		mouse_filter = Control.MOUSE_FILTER_PASS
		var fallback_key := &"UI_INVESTIGATOR_CARD" if definition is AssistantData else &"UI_ACTION_CARD"
		tooltip_text = definition.name_key if definition.name_key != &"" else fallback_key


func _render_investigation() -> void:
	var definition := _investigation_definition
	var kind := _text(&"UI_ACTION_CARD")
	var title := CARD_TEXT.localized_field(definition, definition.name_key, _text)
	var cost := ""
	var lines := PackedStringArray()
	if definition is AssistantData:
		kind = _text(&"UI_INVESTIGATOR_CARD")
		cost = str(definition.defeat_strength_cost)
		if definition.investigation_pressure_per_round > 0:
			lines.append(_text(&"UI_CARD_ROUND_PRESSURE") % definition.investigation_pressure_per_round)
		if definition.market_surcharge_slot > 0 and definition.market_surcharge > 0:
			lines.append(_text(&"UI_CARD_MARKET_SURCHARGE") % [definition.market_surcharge_slot, definition.market_surcharge])
		for reward in CARD_TEXT.effect_lines(definition.card_id, definition.defeat_effects, _text):
			lines.append(_text(&"UI_CARD_DEFEAT_REWARD") % reward)
	elif definition is InvestigationActionData:
		lines = CARD_TEXT.effect_lines(definition.card_id, definition.effects, _text)
	if lines.is_empty():
		lines.append(_text(&"UI_CARD_NO_EFFECT"))
	_set_face(INVESTIGATOR_FRAME, definition.art, title if not title.is_empty() else kind, "\n".join(lines), kind, cost)
	$Design/Cost.modulate = Color.WHITE
	$Design/PurchaseRitual.hide()


func _make_custom_tooltip(_for_text: String) -> Object:
	if not _allow_investigation_preview or _investigation_definition == null:
		return null
	var preview = load("res://scenes/ui/art_card_face.tscn").instantiate()
	preview.setup_investigation(_investigation_definition)
	return preview


func _set_face(frame: Texture2D, illustration: Texture2D, title: String, description: String, kind: String, cost: String) -> void:
	$Design/Illustration.texture = illustration
	$Design/Frame.texture = frame
	$Design/Name.text = title
	$Design/Description.text = description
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
