class_name UIKit
extends RefCounted
## Các hàm tiện ích dựng giao diện bằng code: theme chung, panel, nút, nhãn.
## Muốn đổi diện mạo giao diện: đặt ảnh của bạn vào assets/ui/ (xem UISkin, README mục "Giao diện (skin)"), hoặc sửa màu / viền ở đây.
## Phần nào có ảnh trong assets/ui/ thì dùng ảnh, phần nào chưa có thì vẫn vẽ bằng code theo các màu dưới đây.

const COL_BG := Color(0.08, 0.10, 0.16, 0.95)
const COL_BORDER := Color(0.45, 0.55, 0.80)
const COL_BTN := Color(0.20, 0.25, 0.38)
const COL_GOLD := Color(1.0, 0.88, 0.3)


static func box(bg: Color, border: Color, radius: int = 6, border_w: int = 2, margin: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


## Khung phụ (cột chi tiết, danh sách trong bảng): ảnh panel_inner.png nếu có, không thì vẽ bằng code theo tham số.
static func sub_box(bg: Color, border: Color, radius: int = 6, border_w: int = 1, margin: int = 8) -> StyleBox:
	var s: StyleBox = UISkin.stylebox("panel_inner")
	return s if s != null else box(bg, border, radius, border_w, margin)


## Kiểu "đang chọn" (tab đang mở): ảnh button_active.png (hoặc button.png nhân màu vàng) nếu có, không thì vẽ bằng code theo tham số.
static func active_box(bg: Color, border: Color, radius: int = 6, border_w: int = 2, margin: int = 8) -> StyleBox:
	var s: StyleBox = UISkin.button_box("active")
	return s if s != null else box(bg, border, radius, border_w, margin)


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = Assets.font()
	t.default_font_size = 14
	var panel: StyleBox = UISkin.stylebox("panel")
	if panel == null:
		panel = box(COL_BG, COL_BORDER, 8, 2, 10)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	var btn_normal: StyleBox = UISkin.button_box("normal")
	if btn_normal != null:
		t.set_stylebox("normal", "Button", btn_normal)
		t.set_stylebox("hover", "Button", UISkin.button_box("hover"))
		t.set_stylebox("pressed", "Button", UISkin.button_box("pressed"))
		t.set_stylebox("disabled", "Button", UISkin.button_box("disabled"))
	else:
		t.set_stylebox("normal", "Button", box(COL_BTN, COL_BORDER.darkened(0.3), 6, 2, 6))
		t.set_stylebox("hover", "Button", box(COL_BTN.lightened(0.18), COL_BORDER, 6, 2, 6))
		t.set_stylebox("pressed", "Button", box(COL_BTN.darkened(0.2), COL_BORDER.lightened(0.2), 6, 2, 6))
		t.set_stylebox("disabled", "Button", box(Color(0.15, 0.16, 0.2), Color(0.3, 0.3, 0.35), 6, 2, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", UISkin.color("button_text", Color.WHITE))
	t.set_color("font_disabled_color", "Button", UISkin.color("button_text_disabled", Color(0.5, 0.5, 0.55)))
	var input_normal: StyleBox = UISkin.stylebox("input")
	if input_normal != null:
		t.set_stylebox("normal", "LineEdit", input_normal)
		var input_focus: StyleBox = UISkin.stylebox("input_focus")
		if input_focus == null:
			input_focus = UISkin.stylebox("input", Color(1.15, 1.15, 1.25))
		t.set_stylebox("focus", "LineEdit", input_focus)
	else:
		t.set_stylebox("normal", "LineEdit", box(Color(0.05, 0.06, 0.1), COL_BORDER.darkened(0.3), 4, 2, 6))
		t.set_stylebox("focus", "LineEdit", box(Color(0.05, 0.06, 0.1), COL_BORDER.lightened(0.2), 4, 2, 6))
	# Khung tooltip mặc định để trống: ItemInfo tự vẽ khung (viền theo màu phẩm chất).
	t.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
	t.set_color("font_color", "TooltipLabel", Color.WHITE)
	return t


static func label(text: String, size: int = 14, color: Color = Color.WHITE, autowrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if autowrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, min_size: Vector2 = Vector2.ZERO) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	return b


## Đặt control theo neo (ax, ay ∈ 0..1) + độ lệch (ox, oy) + kích thước (w, h).
static func place(c: Control, ax: float, ay: float, ox: float, oy: float, w: float, h: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = ox
	c.offset_top = oy
	c.offset_right = ox + w
	c.offset_bottom = oy + h


static func item_color(id: String) -> Color:
	return Color.from_string(str(DB.item(id).get("color", "#ffffff")), Color.WHITE)


static func stat_name(stat: String) -> String:
	match stat:
		"atk": return "Tấn công"
		"def": return "Phòng thủ"
		"hp": return "HP"
		"mp": return "MP"
		"speed": return "Tốc độ"
	var d := ItemGen.stat_def(stat)
	if not d.is_empty():
		return str(d.get("name", stat))
	return stat


## Số thực gọn để hiển thị: 3.0 -> "3", 1.6 -> "1.6", 2.25 -> "2.25".
static func num(value: float) -> String:
	return str(snappedf(value, 0.01)).trim_suffix(".0")
