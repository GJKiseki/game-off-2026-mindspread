@tool
extends Control

# 所有子节点使用 800×1100 设计画布坐标，运行时统一等比缩放。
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
	var signature: Array = [preview_card.art, preview_card.frame_texture, preview_card.name_key, preview_card.description_key, preview_card.wisdom_cost, preview_language]
	if signature == _preview_signature:
		return
	_preview_signature = signature
	setup(preview_card)

func setup(definition: PlayerCardData) -> void:
	if definition == null:
		return
	$Design/Illustration.texture = definition.art
	$Design/Frame.texture = definition.frame_texture
	$Design/Name.text = _text(definition.name_key)
	$Design/Description.text = _text(definition.description_key)
	$Design/Cost.text = str(definition.wisdom_cost)
	$Design/Kind.text = _text(&"UI_PLAYER_CARD")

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
