class_name UISkin
extends RefCounted
## Skin giao diện bằng ảnh của bạn: đặt PNG vào assets/ui/ (tên cố định, xem NAMES) và khai báo viền cắt 9 mảnh trong data/ui_skin.json.
## Thiếu ảnh nào thì phần đó giữ kiểu vẽ bằng code như cũ, nên thay dần từng thứ một được. Hướng dẫn đầy đủ: README, mục "Giao diện (skin)".

const PATH := "res://data/ui_skin.json"
## Các tên ảnh hợp lệ trong assets/ui/ (tools/validate.py giữ một bản y hệt để bắt gõ sai tên: sửa ở cả hai nơi)
const NAMES := [
	"panel", "panel_inner",
	"button", "button_hover", "button_pressed", "button_disabled", "button_active",
	"input", "input_focus",
	"slot", "slot_selected",
	"bar_bg", "bar_fill", "bar_frame",
	"action_btn", "action_btn_pressed",
	"joystick_base", "joystick_knob",
	"title_bg",
]
## Nút thiếu ảnh riêng cho một trạng thái thì lấy button.png rồi nhân màu này
const BUTTON_MOD := {
	"normal": Color(1, 1, 1),
	"hover": Color(1.18, 1.18, 1.18),
	"pressed": Color(0.78, 0.78, 0.84),
	"disabled": Color(0.55, 0.55, 0.6, 0.9),
	"active": Color(1.25, 1.1, 0.7),
}

static var _cfg: Dictionary = {}
static var _loaded: bool = false
static var _cache: Dictionary = {}


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_cfg = parsed


static func tex(skin_name: String) -> Texture2D:
	return Assets.tex("ui/" + skin_name)


static func has(skin_name: String) -> bool:
	return tex(skin_name) != null


## Nhóm cấu hình của một ảnh: button_hover / button_pressed... dùng chung mục "button" trong ui_skin.json.
static func _group(skin_name: String) -> String:
	for g in ["button", "input", "slot", "bar", "action_btn", "joystick"]:
		if skin_name == g or skin_name.begins_with(g + "_"):
			return g
	return skin_name


## Một tuỳ chọn trong ui_skin.json: opt("slot", "quality_border", true).
static func opt(group: String, key: String, default_value: Variant) -> Variant:
	_ensure()
	var d: Variant = _cfg.get(group, {})
	if d is Dictionary:
		return (d as Dictionary).get(key, default_value)
	return default_value


static func color(key: String, default_value: Color) -> Color:
	_ensure()
	var d: Variant = _cfg.get("colors", {})
	if d is Dictionary and (d as Dictionary).has(key):
		return Color.from_string(str((d as Dictionary)[key]), default_value)
	return default_value


## [trái, trên, phải, dưới] từ một mảng 4 số hoặc một số dùng cho cả bốn cạnh; không hợp lệ thì lấy fallback.
static func four(v: Variant, fallback: PackedFloat32Array) -> PackedFloat32Array:
	if v is Array and (v as Array).size() == 4:
		var a: Array = v
		return PackedFloat32Array([float(a[0]), float(a[1]), float(a[2]), float(a[3])])
	if v is float or v is int:
		var f := float(v)
		return PackedFloat32Array([f, f, f, f])
	return fallback


## Khung 9 mảnh từ assets/ui/<tên>.png, hoặc null nếu chưa có ảnh.
## Viền cắt ("slice", px của ảnh), đệm nội dung ("padding"), "expand" (tràn ra ngoài) và "tile" lấy từ ui_skin.json; không khai thì viền = 1/3 cạnh ngắn của ảnh.
static func stylebox(skin_name: String, modulate: Color = Color.WHITE) -> StyleBoxTexture:
	var t := tex(skin_name)
	if t == null:
		return null
	var key := skin_name if modulate == Color.WHITE else skin_name + "|" + modulate.to_html()
	if _cache.has(key):
		return _cache[key]
	var g := _group(skin_name)
	var d := floorf(minf(float(t.get_width()), float(t.get_height())) / 3.0)
	var sl := four(opt(g, "slice", null), PackedFloat32Array([d, d, d, d]))
	var pad := four(opt(g, "padding", null), sl)
	var ex := four(opt(g, "expand", null), PackedFloat32Array([0.0, 0.0, 0.0, 0.0]))
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = sl[0]
	sb.texture_margin_top = sl[1]
	sb.texture_margin_right = sl[2]
	sb.texture_margin_bottom = sl[3]
	sb.content_margin_left = pad[0]
	sb.content_margin_top = pad[1]
	sb.content_margin_right = pad[2]
	sb.content_margin_bottom = pad[3]
	sb.expand_margin_left = ex[0]
	sb.expand_margin_top = ex[1]
	sb.expand_margin_right = ex[2]
	sb.expand_margin_bottom = ex[3]
	if bool(opt(g, "tile", false)):
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.modulate_color = modulate
	_cache[key] = sb
	return sb


## Kiểu nút theo trạng thái: "normal" | "hover" | "pressed" | "disabled" | "active" (tab đang mở).
## null nếu chưa có button.png. Thiếu ảnh riêng của trạng thái thì dùng button.png nhân màu (BUTTON_MOD).
static func button_box(state: String) -> StyleBoxTexture:
	if not has("button"):
		return null
	if state != "normal" and has("button_" + state):
		return stylebox("button_" + state)
	return stylebox("button", BUTTON_MOD.get(state, Color.WHITE))
