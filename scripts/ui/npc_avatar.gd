class_name NpcAvatar
extends Control
## Khung ảnh chân dung 96x96 bên trái hộp thoại. Có ảnh thì vẽ ảnh (phủ kín khung, giữ tỉ lệ, cắt phần dưới);
## chưa có ảnh thì vẽ hình bán thân tạm theo màu của NPC kèm chữ cái đầu của tên.

const FRAME := Vector2(96, 96)

var tex: Texture2D = null
var tint: Color = Color(0.6, 0.75, 0.6)
var initial: String = "?"
var dimmed: bool = false  ## người đang nói là bên kia: làm tối nhẹ ảnh


func _init() -> void:
	custom_minimum_size = FRAME
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_portrait(p_tex: Texture2D, p_color: Color, p_name: String) -> void:
	tex = p_tex
	tint = p_color
	initial = p_name.substr(0, 1).to_upper() if p_name != "" else "?"
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, FRAME)
	var bg_top := tint.darkened(0.72)
	var bg_bot := tint.darkened(0.45)
	draw_rect(r, bg_top)
	draw_rect(Rect2(0, FRAME.y * 0.5, FRAME.x, FRAME.y * 0.5), bg_bot)
	if tex != null:
		var ts := tex.get_size()
		if ts.x > 0.0 and ts.y > 0.0:
			var k := maxf(FRAME.x / ts.x, FRAME.y / ts.y)
			var src_w := FRAME.x / k
			var src_h := FRAME.y / k
			var src := Rect2((ts.x - src_w) * 0.5, 0.0, src_w, src_h)  # giữa theo chiều ngang, sát mép trên (giữ khuôn mặt)
			draw_texture_rect_region(tex, r, src)
	else:
		_draw_bust()
	if dimmed:
		draw_rect(r, Color(0, 0, 0, 0.35))
	draw_rect(r, tint.lightened(0.15), false, 2.0)


## Hình bán thân tạm: vai, cổ, đầu, tóc, mắt và chữ cái đầu ở góc dưới.
func _draw_bust() -> void:
	var skin := Color(0.95, 0.80, 0.66)
	var cloth := tint.darkened(0.15)
	var cx := FRAME.x * 0.5
	# vai (nửa elip)
	var sh := PackedVector2Array()
	for i in 17:
		var a := PI + PI * float(i) / 16.0
		sh.append(Vector2(cx + cos(a) * 36.0, FRAME.y + sin(a) * 30.0))
	draw_colored_polygon(sh, cloth)
	draw_polyline(sh, cloth.darkened(0.4), 1.5)
	draw_rect(Rect2(cx - 5.0, 52.0, 10.0, 12.0), skin.darkened(0.12))  # cổ
	draw_circle(Vector2(cx, 38.0), 17.0, skin)  # đầu
	draw_arc(Vector2(cx, 36.0), 17.5, PI * 1.05, PI * 1.95, 18, tint.darkened(0.6), 7.0)  # tóc
	draw_circle(Vector2(cx - 6.0, 40.0), 1.8, Color(0.1, 0.1, 0.14))
	draw_circle(Vector2(cx + 6.0, 40.0), 1.8, Color(0.1, 0.1, 0.14))
	var font := Assets.font()
	draw_string(font, Vector2(6.0, FRAME.y - 6.0), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.85))
