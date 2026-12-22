class_name UserSettings
extends RefCounted
## Cài đặt của người chơi (không thuộc dữ liệu nhân vật): lưu ở user://settings.json, dùng chung cho mọi nhân vật.
## Chưa chỉnh lần nào thì dùng mặc định của game. Thêm cài đặt mới: gọi get_value("khoá", mặc_định) / set_value("khoá", giá_trị).

const PATH := "user://settings.json"

static var _data: Dictionary = {}
static var _loaded: bool = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_data = parsed


static func get_value(key: String, default_value: Variant) -> Variant:
	_ensure_loaded()
	return _data.get(key, default_value)


static func set_value(key: String, value: Variant) -> void:
	_ensure_loaded()
	_data[key] = value
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data, "\t"))


## Mặc định của joystick ảo: bật trên thiết bị cảm ứng, hoặc khi config.json đặt force_touch_ui = true.
static func joystick_default() -> bool:
	return DisplayServer.is_touchscreen_available() or bool(DB.cfg("force_touch_ui", false))


## Joystick ảo đang bật? Người chơi chưa chỉnh trong Menu thì theo mặc định ở trên.
static func joystick_on() -> bool:
	return bool(get_value("joystick", joystick_default()))
