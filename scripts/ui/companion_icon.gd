class_name CompanionIcon
extends Control
## Icon thú cưng / thú cưỡi: dùng ảnh "icon" trong định nghĩa nếu có (assets/icons/...), không thì vẽ hình tạm
## (vòng tròn màu, thú bay có thêm đôi cánh nhỏ). gray = true khi chưa sở hữu.

var def: Dictionary = {}
var gray: bool = false


func _init(p_size: float = 40.0) -> void:
	custom_minimum_size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(p_def: Dictionary, p_gray: bool = false) -> void:
	def = p_def
	gray = p_gray
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.08, 0.1, 0.16), true)
	var tint := Color(0.45, 0.45, 0.5) if gray else Color.WHITE
	var t := Assets.tex(str(def.get("icon", "")))
	if t != null:
		draw_texture_rect(t, r.grow(-2.0), false, tint)
	else:
		var c := Color.from_string(str(def.get("color", "#ffffff")), Color.WHITE)
		if gray:
			c = c.darkened(0.6)
		var centre := size * 0.5 + Vector2(0.0, 2.0)
		var rad := size.x * 0.28
		if str(def.get("move", "")) == "fly":
			for s in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([
					centre + Vector2(s * rad * 0.6, -rad * 0.3), centre + Vector2(s * rad * 1.7, -rad * 1.1), centre + Vector2(s * rad * 1.5, rad * 0.3)]), c.lightened(0.25))
		draw_circle(centre, rad, c.darkened(0.4))
		draw_circle(centre, rad - 1.5, c)
		for s in [-1.0, 1.0]:
			draw_circle(centre + Vector2(s * rad * 0.35, -rad * 0.15), 1.6, Color.WHITE)
	draw_rect(r, Color(0.55, 0.62, 0.8) if not gray else Color(0.3, 0.33, 0.4), false, 1.5)
