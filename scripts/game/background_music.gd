extends AudioStreamPlayer

## 主菜单的背景音乐音量（dB）。数值越低，音量越轻。
@export_range(-60.0, 0.0, 0.5) var menu_volume_db: float = -10.0
## 对局中的背景音乐音量（dB）。0 表示使用音源的默认音量。
@export_range(-60.0, 0.0, 0.5) var game_volume_db: float = -7.0


func _ready() -> void:
	set_menu_mode(true)
	play()


func set_menu_mode(in_menu: bool) -> void:
	volume_db = menu_volume_db if in_menu else game_volume_db
