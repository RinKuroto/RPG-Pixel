class_name HudLayout
extends RefCounted
## Bố cục HUD tuỳ chỉnh: vị trí, tỉ lệ, ẩn / hiện từng thành phần, riêng cho máy tính ("pc") và cảm ứng ("touch").
## - data/hud_elements.json: danh mục thành phần và MẶC ĐỊNH (khớp bố cục gốc của game). Không sửa tay.
## - data/hud_layout.json: phần bạn đã chỉnh, chỉ ghi những gì khác mặc định. Sửa bằng map editor -> "Thiết kế HUD".
## Cách tính vị trí: anchor là điểm neo trên màn hình (tl tc tr ml c mr bl bc br); x, y là khoảng cách (px) từ mép màn hình tới
## mép tương ứng của thành phần, dương = vào trong (neo ở giữa thì dương = sang phải / xuống). Tỉ lệ (scale) phóng quanh chính điểm neo đó.
## Hướng dẫn đầy đủ: README, mục "Thiết kế HUD".

const ELEMENTS_PATH := "res://data/hud_elements.json"
const LAYOUT_PATH := "res://data/hud_layout.json"
const ANCHORS := {
	"tl": Vector2(0.0, 0.0), "tc": Vector2(0.5, 0.0), "tr": Vector2(1.0, 0.0),
	"ml": Vector2(0.0, 0.5), "c": Vector2(0.5, 0.5), "mr": Vector2(1.0, 0.5),
	"bl": Vector2(0.0, 1.0), "bc": Vector2(0.5, 1.0), "br": Vector2(1.0, 1.0),
}
const SCALE_MIN := 0.3
const SCALE_MAX := 3.0

static var _catalog: Dictionary = {}
static var _layout: Dictionary = {}
static var _loaded: bool = false
static var _mode: String = ""
static var _cache: Dictionary = {}


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("File JSON sai cú pháp: " + path)
	return {}


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var cat := _read(ELEMENTS_PATH)
	var els: Variant = cat.get("elements", {})
	if els is Dictionary:
		_catalog = els
	else:
		push_error("Thiếu data/hud_elements.json: HUD dùng bố cục dự phòng")
	_layout = _read(LAYOUT_PATH)


## "pc" hoặc "touch": config.json -> hud_layout_mode ("auto" chọn "touch" khi có màn hình cảm ứng hoặc force_touch_ui, ngược lại "pc").
static func mode() -> String:
	_ensure()
	if _mode != "":
		return _mode
	var m := str(DB.cfg("hud_layout_mode", "auto"))
	if m != "pc" and m != "touch":
		m = "touch" if UserSettings.joystick_default() else "pc"
	_mode = m
	return _mode


## Một thành phần sau khi gộp mặc định với phần đã chỉnh của chế độ hiện tại: anchor, x, y, w, h, scale, visible.
static func element(id: String) -> Dictionary:
	_ensure()
	if _cache.has(id):
		return _cache[id]
	var e: Dictionary = {"anchor": "tl", "x": 10.0, "y": 10.0, "w": 0.0, "h": 0.0, "scale": 1.0, "visible": true}
	var cat: Dictionary = {}
	var raw: Variant = _catalog.get(id, null)
	if raw is Dictionary:
		cat = raw
		for k in ["anchor", "x", "y", "w", "h"]:
			if cat.has(k):
				e[k] = cat[k]
	else:
		push_error("HudLayout: không có thành phần \"%s\" trong data/hud_elements.json" % id)
	var modes: Variant = _layout.get(mode(), {})
	if modes is Dictionary:
		var ov_raw: Variant = modes.get(id, null)
		if ov_raw is Dictionary:
			var ov: Dictionary = ov_raw
			for k in ["anchor", "x", "y", "scale", "visible"]:
				if ov.has(k):
					e[k] = ov[k]
			if bool(cat.get("resize", false)):
				for k in ["w", "h"]:
					if ov.has(k):
						e[k] = ov[k]
	if not ANCHORS.has(str(e["anchor"])):
		e["anchor"] = "tl"
	e["scale"] = clampf(float(e["scale"]), SCALE_MIN, SCALE_MAX)
	e["visible"] = bool(e["visible"]) or not bool(cat.get("hideable", true))
	_cache[id] = e
	return e


static func shown(id: String) -> bool:
	return bool(element(id)["visible"])


## Điểm neo (0..1) của thành phần, ví dụ (1, 0) là góc trên phải.
static func anchor_of(id: String) -> Vector2:
	var a: Vector2 = ANCHORS[str(element(id)["anchor"])]
	return a


static func _grow(v: float) -> Control.GrowDirection:
	if v < 0.25:
		return Control.GROW_DIRECTION_END
	if v > 0.75:
		return Control.GROW_DIRECTION_BEGIN
	return Control.GROW_DIRECTION_BOTH


## Đặt một Control theo bố cục của thành phần "id". w, h > 0 là kích thước cố định; bằng 0 thì Control tự co theo nội dung
## (và mọc ra phía ngược với điểm neo nên mép neo đứng yên).
static func place(c: Control, id: String) -> void:
	var e := element(id)
	place_at(c, str(e["anchor"]), float(e["x"]), float(e["y"]), float(e["w"]), float(e["h"]), float(e["scale"]))


## Như place() nhưng nhận thẳng số liệu (UiLayout dùng cho các bảng): anchor_key là tl tc tr ml c mr bl bc br.
static func place_at(c: Control, anchor_key: String, x: float, y: float, w: float, h: float, s: float) -> void:
	var a: Vector2 = ANCHORS.get(anchor_key, Vector2(0.0, 0.0))
	var px := x * (-1.0 if a.x > 0.75 else 1.0)
	var py := y * (-1.0 if a.y > 0.75 else 1.0)
	c.anchor_left = a.x
	c.anchor_right = a.x
	c.anchor_top = a.y
	c.anchor_bottom = a.y
	if w > 0.0:
		c.offset_left = px - a.x * w
		c.offset_right = c.offset_left + w
	else:
		c.offset_left = px
		c.offset_right = px
		c.grow_horizontal = _grow(a.x)
	if h > 0.0:
		c.offset_top = py - a.y * h
		c.offset_bottom = c.offset_top + h
	else:
		c.offset_top = py
		c.offset_bottom = py
		c.grow_vertical = _grow(a.y)
	var sc := clampf(s, SCALE_MIN, SCALE_MAX)
	c.scale = Vector2(sc, sc)
	c.pivot_offset = Vector2(w, h) * a
	if w <= 0.0 or h <= 0.0:  # kích thước tự theo nội dung: cập nhật điểm xoay mỗi lần đổi cỡ để điểm neo đứng yên khi phóng
		c.resized.connect(func() -> void: c.pivot_offset = c.size * a)
	c.set_meta("hud_base_top", c.offset_top)
	c.set_meta("hud_base_bottom", c.offset_bottom)


## Dịch thành phần đã đặt (bằng place) theo chiều dọc thêm dy px so với vị trí gốc. Dùng cho khung mục tiêu nhường chỗ thanh Boss.
static func shift_y(c: Control, dy: float) -> void:
	if not c.has_meta("hud_base_top"):
		return
	c.offset_top = float(c.get_meta("hud_base_top")) + dy
	c.offset_bottom = float(c.get_meta("hud_base_bottom")) + dy


## Vùng chạm joystick: [trái, trên, phải, dưới] theo tỉ lệ màn hình (0..1).
static func zone() -> Array:
	_ensure()
	var z: Array = [0.0, 0.38, 0.45, 1.0]
	var cat: Variant = _catalog.get("joystick", null)
	if cat is Dictionary and cat.get("rect", null) is Array:
		z = _valid_zone(cat.get("rect"), z)
	var modes: Variant = _layout.get(mode(), {})
	if modes is Dictionary:
		var ov: Variant = modes.get("joystick", null)
		if ov is Dictionary and ov.get("rect", null) is Array:
			z = _valid_zone(ov.get("rect"), z)
	return z


static func _valid_zone(v: Variant, fallback: Array) -> Array:
	var a: Array = v
	if a.size() != 4:
		return fallback
	var out: Array = []
	for n in a:
		out.append(clampf(float(n), 0.0, 1.0))
	if float(out[2]) <= float(out[0]) or float(out[3]) <= float(out[1]):
		return fallback
	return out


## Bán kính cần joystick (px).
static func joystick_radius() -> float:
	_ensure()
	var r := 58.0
	var cat: Variant = _catalog.get("joystick", null)
	if cat is Dictionary and cat.has("radius"):
		r = float(cat["radius"])
	var modes: Variant = _layout.get(mode(), {})
	if modes is Dictionary:
		var ov: Variant = modes.get("joystick", null)
		if ov is Dictionary and ov.has("radius"):
			r = float(ov["radius"])
	return clampf(r, 20.0, 200.0)
