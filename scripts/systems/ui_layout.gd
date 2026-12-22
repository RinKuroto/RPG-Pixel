class_name UiLayout
extends RefCounted
## Bố cục tuỳ chỉnh của các BẢNG UI (không phải HUD cố định trên màn hình; HUD là HudLayout):
##  - vị trí, điểm neo, tỉ lệ của từng bảng ngoài (nhân vật, cửa hàng, kho đồ, đá dịch chuyển, cường hóa, khảm đá, cánh, hội thoại, menu);
##  - bảng nhân vật: kích thước vùng nội dung, tên / thứ tự / ẩn của tab, vị trí và kích thước các KHỐI trong từng tab.
## Dữ liệu: data/ui_panels.json (danh mục + MẶC ĐỊNH, không sửa tay) và data/ui_layout.json (phần đã chỉnh, sửa bằng map editor -> Thiết kế Bảng UI).
## Chọn bố cục "pc" hay "touch" theo HudLayout.mode(). Hướng dẫn đầy đủ: README, mục "Thiết kế Bảng UI".
## Khối trong tab: x, y, w, h tính bằng px từ góc trên trái vùng nội dung; w hoặc h bằng 0 thì khối tự co theo nội dung.

const PANELS_PATH := "res://data/ui_panels.json"
const LAYOUT_PATH := "res://data/ui_layout.json"
const CONTENT_MIN := Vector2(200.0, 150.0)
const CONTENT_MAX := Vector2(1400.0, 900.0)

static var _panels: Dictionary = {}
static var _blocks: Dictionary = {}
static var _layout: Dictionary = {}
static var _loaded: bool = false
static var _pcache: Dictionary = {}
static var _bcache: Dictionary = {}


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
	var cat := _read(PANELS_PATH)
	var p: Variant = cat.get("panels", {})
	if p is Dictionary:
		_panels = p
	var b: Variant = cat.get("blocks", {})
	if b is Dictionary:
		_blocks = b
	if _panels.is_empty():
		push_error("Thiếu data/ui_panels.json: bảng UI dùng bố cục dự phòng")
	_layout = _read(LAYOUT_PATH)


## Phần đã chỉnh của một bảng trong bố cục đang dùng (rỗng nếu chưa chỉnh).
static func _ov(panel_id: String) -> Dictionary:
	var modes: Variant = _layout.get(HudLayout.mode(), {})
	if modes is Dictionary:
		var d: Variant = modes.get(panel_id, null)
		if d is Dictionary:
			return d
	return {}


## Vị trí của bảng ngoài sau khi gộp mặc định với phần đã chỉnh: anchor, x, y, scale.
static func panel(id: String) -> Dictionary:
	_ensure()
	if _pcache.has(id):
		return _pcache[id]
	var e: Dictionary = {"anchor": "c", "x": 0.0, "y": 0.0, "scale": 1.0}
	var raw: Variant = _panels.get(id, null)
	if raw is Dictionary:
		for k in ["anchor", "x", "y"]:
			if raw.has(k):
				e[k] = raw[k]
	else:
		push_error("UiLayout: không có bảng \"%s\" trong data/ui_panels.json" % id)
	var ov := _ov(id)
	for k in ["anchor", "x", "y", "scale"]:
		if ov.has(k):
			e[k] = ov[k]
	if not HudLayout.ANCHORS.has(str(e["anchor"])):
		e["anchor"] = "c"
	e["scale"] = clampf(float(e["scale"]), HudLayout.SCALE_MIN, HudLayout.SCALE_MAX)
	_pcache[id] = e
	return e


## Đặt bảng ngoài theo bố cục (kích thước vẫn tự theo nội dung, neo đứng yên khi bảng đổi cỡ).
static func place_panel(c: Control, id: String) -> void:
	var e := panel(id)
	HudLayout.place_at(c, str(e["anchor"]), float(e["x"]), float(e["y"]), 0.0, 0.0, float(e["scale"]))


## Kích thước vùng nội dung của một bảng có tab (hiện chỉ bảng nhân vật).
static func content_size(panel_id: String) -> Vector2:
	_ensure()
	var v := Vector2(690.0, 440.0)
	var raw: Variant = _panels.get(panel_id, null)
	if raw is Dictionary and raw.get("content", null) is Array:
		v = _vec(raw.get("content"), v)
	var ov := _ov(panel_id)
	if ov.get("content", null) is Array:
		v = _vec(ov.get("content"), v)
	return Vector2(clampf(v.x, CONTENT_MIN.x, CONTENT_MAX.x), clampf(v.y, CONTENT_MIN.y, CONTENT_MAX.y))


static func _vec(a_raw: Variant, fallback: Vector2) -> Vector2:
	var a: Array = a_raw
	if a.size() != 2:
		return fallback
	return Vector2(float(a[0]), float(a[1]))


## Tên hiển thị của tab (có thể đổi trong bố cục).
static func tab_name(panel_id: String, tab_id: String, fallback: String) -> String:
	var tabs: Variant = _ov(panel_id).get("tabs", {})
	if tabs is Dictionary:
		var t: Variant = tabs.get(tab_id, null)
		if t is Dictionary and str(t.get("name", "")).strip_edges() != "":
			return str(t.get("name"))
	return fallback


static func tab_visible(panel_id: String, tab_id: String) -> bool:
	var tabs: Variant = _ov(panel_id).get("tabs", {})
	if tabs is Dictionary:
		var t: Variant = tabs.get(tab_id, null)
		if t is Dictionary and t.has("visible"):
			return bool(t.get("visible"))
	return true


## Thứ tự tab theo bố cục: id không có trong danh sách mặc định bị bỏ qua, id thiếu được nối vào cuối.
static func tab_order(panel_id: String, default_order: Array) -> Array:
	_ensure()
	var out: Array = []
	var want: Variant = _ov(panel_id).get("order", null)
	if want is Array:
		for t in want:
			if t in default_order and not (t in out):
				out.append(t)
	for t in default_order:
		if not (t in out):
			out.append(t)
	return out


## Một khối trong tab sau khi gộp mặc định với phần đã chỉnh: x, y, w, h, visible.
static func block(block_id: String) -> Dictionary:
	_ensure()
	if _bcache.has(block_id):
		return _bcache[block_id]
	var e: Dictionary = {"x": 0.0, "y": 0.0, "w": 0.0, "h": 0.0, "visible": true}
	var panel_id := ""
	var raw: Variant = _blocks.get(block_id, null)
	if raw is Dictionary:
		panel_id = str(raw.get("panel", ""))
		for k in ["x", "y", "w", "h"]:
			if raw.has(k):
				e[k] = raw[k]
	else:
		push_error("UiLayout: không có khối \"%s\" trong data/ui_panels.json" % block_id)
	var bl: Variant = _ov(panel_id).get("blocks", {})
	if bl is Dictionary:
		var ov: Variant = bl.get(block_id, null)
		if ov is Dictionary:
			for k in ["x", "y", "w", "h", "visible"]:
				if ov.has(k):
					e[k] = ov[k]
	e["w"] = maxf(0.0, float(e["w"]))
	e["h"] = maxf(0.0, float(e["h"]))
	e["visible"] = bool(e["visible"])
	_bcache[block_id] = e
	return e


## Thêm một khối vào trang tab và đặt theo bố cục. parent là trang (Control thường, không phải Container).
static func add_block(parent: Control, block_id: String, c: Control) -> void:
	parent.add_child(c)
	var e := block(block_id)
	var w := float(e["w"])
	var h := float(e["h"])
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 0.0
	c.anchor_bottom = 0.0
	c.grow_horizontal = Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_END
	c.offset_left = float(e["x"])
	c.offset_top = float(e["y"])
	c.offset_right = c.offset_left + w  # w, h bằng 0: kích thước tự co về mức tối thiểu của nội dung
	c.offset_bottom = c.offset_top + h
	c.visible = bool(e["visible"])
	c.clip_contents = w > 0.0 and h > 0.0
