class_name ForgeSlot
extends Control
## Ô trong bảng rèn (Cường hóa, Đục lỗ & khảm đá): trang bị ở giữa, nguyên liệu và lỗ khảm xếp quanh.
## Gồm một ô vuông (sq x sq) và dòng chữ nhỏ bên dưới ("có / cần" của nguyên liệu, hoặc chú thích).
## kind: "item" (vật phẩm, dùng IconRect nên có tooltip), "gold" (đồng xu), "gems" (viên Gem), "hole" (lỗ khảm, có hoặc chưa có đá).

signal clicked

const LABEL_H := 18.0
const COL_OK := Color(0.55, 1.0, 0.6)
const COL_BAD := Color(1.0, 0.5, 0.45)

var sq: float = 52.0
var kind: String = "item"
var item_id: String = ""
var inst: Dictionary = {}
var have: int = -1  ## < 0: không hiện "có / cần"
var need: int = 0
var caption: String = ""  ## nếu không rỗng thì thay cho "có / cần"
var caption_col: Color = Color.WHITE
var selected: bool = false
var dim: bool = false
var clickable: bool = false:  ## bấm được: con trỏ hiện bàn tay, viền sáng khi rê chuột
	set(v):
		clickable = v
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
var pulse: bool = false  ## viền nhấp nháy (ô đang chờ)
var accent: Color = Color(1.0, 0.85, 0.3)
var stone_col: Color = Color.WHITE  ## màu viền của lỗ đã khảm đá
var link_key: String = ""  ## khoá trong data/forge_ui.json ("bone", "hole2"...), dùng để nối đường chòm sao
var _icon: IconRect = null
var _hover: bool = false
var _t: float = 0.0


func _init(p_sq: float = 52.0, p_kind: String = "item") -> void:
	sq = p_sq
	kind = p_kind
	var w := maxf(sq + 12.0, 64.0)
	custom_minimum_size = Vector2(w, sq + LABEL_H)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_icon = IconRect.new(sq)
	_icon.clickable = false
	_icon.mouse_filter = Control.MOUSE_FILTER_PASS  # vẫn hiện tooltip, còn chuột bấm chuyển lên ô cha
	_icon.size = Vector2(sq, sq)
	_icon.position = Vector2((w - sq) * 0.5, 0.0)
	_icon.hide()
	add_child(_icon)
	mouse_entered.connect(func() -> void:
		_hover = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hover = false
		queue_redraw())
	set_process(false)


## Đổi cạnh ô vuông (bố cục bàn rèn cho phép chỉnh cỡ ô).
func set_square(p_sq: float) -> void:
	sq = p_sq
	var w := maxf(sq + 12.0, 64.0)
	custom_minimum_size = Vector2(w, sq + LABEL_H)
	size = custom_minimum_size
	_icon.custom_minimum_size = Vector2(sq, sq)
	_icon.size = Vector2(sq, sq)
	_icon.position = Vector2((w - sq) * 0.5, 0.0)
	queue_redraw()


## Tâm ô vuông theo toạ độ của nút cha.
func sq_center() -> Vector2:
	return position + Vector2(size.x * 0.5, sq * 0.5)


## Hiển thị vật phẩm theo id; p_have / p_need >= 0 thì hiện "có / cần" bên dưới.
func set_item(p_id: String, p_have: int = -1, p_need: int = 0) -> void:
	kind = "item"
	item_id = p_id
	have = p_have
	need = p_need
	inst = {}
	_icon.visible = p_id != ""
	if p_id != "":
		_icon.set_item(p_id, 0)
	else:
		_icon.set_instance({})
	_sync_tooltip()
	queue_redraw()


## Hiển thị một instance đã roll (trang bị). Dict rỗng = ô trống.
func set_instance(p_inst: Dictionary) -> void:
	kind = "item"
	inst = p_inst
	item_id = str(p_inst.get("id", ""))
	have = -1
	need = 0
	_icon.visible = not p_inst.is_empty()
	_icon.set_instance(p_inst)
	_sync_tooltip()
	queue_redraw()


## Ô tiền: "gold" hoặc "gems".
func set_currency(p_kind: String, p_have: int, p_need: int) -> void:
	kind = p_kind
	item_id = ""
	inst = {}
	have = p_have
	need = p_need
	_icon.visible = false
	tooltip_text = "Vàng" if p_kind == "gold" else "Gem"
	queue_redraw()


## Lỗ khảm: stone_id rỗng = lỗ trống.
func set_hole(stone_id: String) -> void:
	kind = "hole"
	item_id = stone_id
	inst = {}
	have = -1
	need = 0
	_icon.visible = stone_id != ""
	if stone_id != "":
		_icon.set_item(stone_id, 0)
		stone_col = Forge.stone_color(stone_id)
		tooltip_text = ""
	else:
		_icon.set_instance({})
		tooltip_text = "Lỗ trống"
	queue_redraw()


## Đổi cấp "+N" hiển thị trên trang bị (dùng khi hoạt ảnh vừa lộ kết quả).
func set_plus(p_plus: int) -> void:
	if inst.is_empty():
		return
	if p_plus > 0:
		inst["plus"] = p_plus
	else:
		inst.erase("plus")
	_icon.queue_redraw()
	queue_redraw()


## Đổi cấp cánh hiển thị (huy hiệu "+N" của cánh đọc từ "wing_lv").
func set_wing_level(p_lv: int) -> void:
	if inst.is_empty():
		return
	if p_lv > 0:
		inst["wing_lv"] = p_lv
	else:
		inst.erase("wing_lv")
	_icon.queue_redraw()
	queue_redraw()


func clear_slot() -> void:
	set_item("")
	caption = ""


func set_pulse(v: bool) -> void:
	pulse = v
	set_process(v)
	queue_redraw()


func _sync_tooltip() -> void:
	tooltip_text = ""  # tooltip chi tiết do IconRect bên trong đảm nhận


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
		accept_event()


static func short_num(n: int) -> String:
	if n >= 1000000:
		return "%sM" % UIKit.num(snappedf(float(n) / 1000000.0, 0.1))
	if n >= 10000:
		return "%sK" % UIKit.num(snappedf(float(n) / 1000.0, 0.1))
	return str(n)


func _draw() -> void:
	var r := Rect2(Vector2((size.x - sq) * 0.5, 0.0), Vector2(sq, sq))
	var a := 0.45 if dim else 1.0
	if kind != "item" or item_id == "":
		var skin := UISkin.stylebox("slot")
		if skin != null:
			draw_style_box(skin, r)
		else:
			draw_rect(r, Color(0.04, 0.05, 0.09, 0.9))
			draw_rect(r, Color(0.4, 0.45, 0.6, a), false, 1.0)
	var c := r.get_center()
	match kind:
		"gold":
			draw_circle(c, sq * 0.30, Color(0.95, 0.75, 0.15, a))
			draw_arc(c, sq * 0.30, 0.0, TAU, 28, Color(0.55, 0.38, 0.05, a), 2.0)
			draw_arc(c, sq * 0.19, 0.0, TAU, 24, Color(1.0, 0.95, 0.6, a * 0.8), 1.5)
		"gems":
			var rad := sq * 0.32
			var pts := PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad * 0.85, 0), c + Vector2(0, rad), c + Vector2(-rad * 0.85, 0)])
			draw_colored_polygon(pts, Color(Forge.GEM_COLOR, a))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.1, 0.35, 0.45, a), 2.0)
			draw_line(c + Vector2(-rad * 0.85, 0), c + Vector2(rad * 0.85, 0), Color(1, 1, 1, a * 0.5), 1.0)
		"hole":
			var rr := sq * 0.36
			draw_circle(c, rr, Color(0.02, 0.02, 0.05, 0.95 * a))
			var rim := Color(stone_col, a) if item_id != "" else Color(0.55, 0.6, 0.75, a)
			draw_arc(c, rr, 0.0, TAU, 32, rim, 2.5 if item_id != "" else 1.5)
			if item_id == "":
				draw_arc(c, rr * 0.55, 0.0, TAU, 24, Color(0.35, 0.4, 0.55, a * 0.7), 1.0)
	# viền trạng thái: đang chọn / đủ / thiếu nguyên liệu / chờ
	var frame := Color(0, 0, 0, 0)
	if selected:
		frame = accent
	elif need > 0 and kind != "hole":
		frame = Color(COL_OK, 0.8) if have >= need else Color(COL_BAD, 0.9)
	elif _hover and clickable:
		frame = Color(1, 1, 1, 0.5)
	if pulse:
		frame = Color(accent, 0.35 + 0.45 * (0.5 + 0.5 * sin(_t * 5.0)))
	if frame.a > 0.0:
		draw_rect(r.grow(2.5), frame, false, 2.0)
	# chữ dưới ô
	var font := Assets.font()
	var txt := caption
	var col := caption_col
	if txt == "" and have >= 0:
		txt = "%s / %s" % [short_num(have), short_num(need)] if need > 0 else short_num(have)
		col = COL_OK if have >= need else COL_BAD
		if need <= 0:
			col = Color(0.82, 0.87, 0.97) if have > 0 else COL_BAD
	if txt != "":
		var fs := 11
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp := Vector2((size.x - minf(tw, size.x)) * 0.5, sq + 14.0)
		draw_string(font, tp + Vector2(1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, size.x, fs, Color(0, 0, 0, 0.85))
		draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, size.x, fs, Color(col, a))
