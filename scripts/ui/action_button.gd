class_name ActionButton
extends Control
## Nút tròn trên màn hình (đánh, kỹ năng, bình thuốc). Xử lý cảm ứng đa điểm
## (vừa giữ joystick vừa bấm kỹ năng). Trên máy tính, chuột được giả lập thành cảm ứng.

signal pressed
signal released

var icon_path: String = ""
var label_text: String = ""
var sub_text: String = ""
var badge_text: String = ""  ## huy hiệu nhỏ ở góc trên phải (cấp kỹ năng)
var badge_color: Color = Color(0.25, 0.3, 0.45)
var color: Color = Color(0.3, 0.4, 0.7)
var cooldown_text: String = ""  ## chữ đếm ngược (giây còn lại) vẽ giữa nút khi đang hồi chiêu; để trống = không vẽ (kỹ năng)
var cooldown: float = 0.0  ## 0..1 (1 = vừa dùng xong)
var locked: bool = false
var held: bool = false

var _touch: int = -1


func _init(diameter: float = 56.0) -> void:
	custom_minimum_size = Vector2(diameter, diameter)
	size = Vector2(diameter, diameter)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch):
		return
	if event.pressed:
		if _touch == -1 and is_visible_in_tree() and not Game.ui_blocking and _hit(event.position):
			_touch = event.index
			held = true
			pressed.emit()
			queue_redraw()
	elif event.index == _touch:
		_touch = -1
		held = false
		released.emit()
		queue_redraw()


func _hit(p: Vector2) -> bool:
	# tính theo phép biến đổi của node để vẫn đúng khi bố cục HUD phóng to / thu nhỏ nút (scale)
	var local: Vector2 = get_global_transform().affine_inverse() * p
	return (local - size * 0.5).length() <= size.x * 0.5


func set_cooldown(v: float) -> void:
	if not is_equal_approx(v, cooldown):
		cooldown = v
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := size.x * 0.5
	var base := color.darkened(0.45)
	if held:
		base = color.lightened(0.1)
	# ảnh nút (assets/ui/action_btn.png, action_btn_pressed.png khi đang giữ) thay cho hình tròn vẽ bằng code
	var skin: Texture2D = UISkin.tex("action_btn")
	var skin_held: Texture2D = UISkin.tex("action_btn_pressed") if held else null
	if skin_held != null:
		skin = skin_held
	if skin != null:
		var mod := Color.WHITE
		if bool(UISkin.opt("action_btn", "tint", false)):  # tint: ảnh nút là ảnh sáng / xám, pha màu riêng của từng nút (đánh, kỹ năng, bình thuốc...)
			mod = Color.WHITE.lerp(color, 0.55)
		if held and skin_held == null:
			mod = mod.darkened(0.2)
		draw_texture_rect(skin, Rect2(Vector2.ZERO, size), false, mod)
	else:
		draw_circle(c, r, Color(0, 0, 0, 0.55))
		draw_circle(c, r - 2.0, base)
	var tex := Assets.tex(icon_path)
	if tex != null:
		draw_texture_rect(tex, Rect2(c - Vector2(r, r) * 0.72, Vector2(r, r) * 1.44), false, Color(1, 1, 1, 0.5 if locked else 1.0))
	elif label_text != "":
		var font := Assets.font()
		var fs := int(r * 0.62) if label_text.length() <= 2 else int(r * 0.38)
		var w := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.5 if locked else 1.0))
	if cooldown > 0.0:
		var pts := PackedVector2Array([c])
		var steps := 24
		var a0 := -PI * 0.5
		for i in steps + 1:
			var a := a0 + TAU * cooldown * float(i) / float(steps)
			pts.append(c + Vector2.from_angle(a) * (r - 2.0))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
		if cooldown_text != "":
			var fc := Assets.font()
			var fcs := int(r * 0.62)
			var tw := fc.get_string_size(cooldown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fcs).x
			draw_string(fc, c + Vector2(-tw * 0.5 + 1.0, fcs * 0.35 + 1.0), cooldown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fcs, Color(0, 0, 0, 0.9))
			draw_string(fc, c + Vector2(-tw * 0.5, fcs * 0.35), cooldown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fcs, Color(1, 1, 1))
	if locked:
		draw_circle(c, r - 2.0, Color(0, 0, 0, 0.35))
	if skin == null:
		draw_arc(c, r - 1.0, 0.0, TAU, 32, Color(0.8, 0.88, 1.0, 0.9) if held else Color(0.55, 0.62, 0.8, 0.9), 2.0)
	if badge_text != "":
		var fb := Assets.font()
		var bw := maxf(16.0, fb.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 8.0)
		var br := Rect2(size.x - bw + 2.0, -2.0, bw, 16.0)
		draw_rect(br, badge_color, true)
		draw_rect(br, Color(1, 1, 1, 0.7), false, 1.0)
		draw_string(fb, br.position + Vector2(4.0, 12.0), badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1))
	if sub_text != "":
		var font2 := Assets.font()
		var sw := font2.get_string_size(sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var sp := Vector2(c.x - sw * 0.5, size.y - 2.0)
		draw_string(font2, sp + Vector2(1, 1), sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.9))
		draw_string(font2, sp, sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.92, 1.0))
