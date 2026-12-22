class_name StatBar
extends Control
## Thanh chỉ số (HP / MP / EXP) vẽ bằng code.

var value: float = 0.0
var max_value: float = 1.0
var fill: Color = Color(0.85, 0.2, 0.2)
var show_text: bool = true
var font_size: int = 11
var prefix: String = ""  ## chữ đứng trước số, ví dụ "Đói "


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(120, 14)


func set_values(v: float, m: float) -> void:
	value = v
	max_value = maxf(1.0, m)
	queue_redraw()


## Có bar_bg / bar_fill / bar_frame trong assets/ui/ thì vẽ bằng ảnh: nền, rồi phần đầy (cắt theo tỉ lệ, không bị bóp méo), rồi khung đè lên trên.
func _skinned() -> bool:
	return UISkin.has("bar_bg") or UISkin.has("bar_fill") or UISkin.has("bar_frame")


func _draw_skinned(r: Rect2, ratio: float) -> void:
	var inset := UISkin.four(UISkin.opt("bar", "inset", null), PackedFloat32Array([2.0, 2.0, 2.0, 2.0]))  # trái, trên, phải, dưới: phần đầy nằm trong vùng này
	var inner := Rect2(inset[0], inset[1], size.x - inset[0] - inset[2], size.y - inset[1] - inset[3])
	var bg := UISkin.stylebox("bar_bg")
	if bg != null:
		draw_style_box(bg, r)
	else:
		draw_rect(inner, Color(0, 0, 0, 0.65))
	var ft := UISkin.tex("bar_fill")
	var col := fill if bool(UISkin.opt("bar", "tint_fill", true)) else Color.WHITE  # tint_fill: ảnh phần đầy là ảnh sáng / xám, game nhân với màu của thanh (đỏ HP, xanh MP...)
	if ratio > 0.0:
		if ft != null:
			var w := inner.size.x * ratio
			draw_texture_rect_region(ft, Rect2(inner.position, Vector2(w, inner.size.y)),
					Rect2(Vector2.ZERO, Vector2(float(ft.get_width()) * ratio, float(ft.get_height()))), col)
		else:
			draw_rect(Rect2(inner.position, Vector2(inner.size.x * ratio, inner.size.y)), fill)
	var frame := UISkin.stylebox("bar_frame")
	if frame != null:
		draw_style_box(frame, r)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var ratio := clampf(value / max_value, 0.0, 1.0)
	if _skinned():
		_draw_skinned(r, ratio)
	else:
		draw_rect(r, Color(0, 0, 0, 0.65))
		draw_rect(Rect2(1, 1, (size.x - 2.0) * ratio, size.y - 2.0), fill)
		draw_rect(r, Color(1, 1, 1, 0.35), false, 1.0)
	if show_text:
		var txt := "%s%d / %d" % [prefix, int(value), int(max_value)]
		var font := Assets.font()
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var p := Vector2((size.x - w) * 0.5, size.y * 0.5 + font_size * 0.36)
		draw_string(font, p + Vector2(1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.8))
		draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
