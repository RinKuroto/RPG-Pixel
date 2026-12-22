class_name Effect
extends Node2D
## Hiệu ứng hình ảnh ngắn: "ring" (vòng lan toả), "slash" (nhát chém), "hit" (tia văng khi trúng đòn),
## "beam" (tia thẳng từ gốc hiệu ứng theo hướng dir, dài "radius", dày "width").
## Muốn dùng hình của bạn: đặt assets/effects/<kind>.png, hiệu ứng sẽ tự vẽ hình đó thay cho hình tạm.

var kind: String = "ring"
var radius: float = 40.0
var color: Color = Color.WHITE
var duration: float = 0.3
var dir: Vector2 = Vector2.RIGHT
var width: float = 4.0  ## độ dày của "beam"
var _t: float = 0.0


func setup(p_kind: String, p_radius: float, p_color: Color, p_duration: float, p_dir: Vector2 = Vector2.RIGHT) -> void:
	kind = p_kind
	radius = p_radius
	color = p_color
	duration = maxf(0.05, p_duration)
	dir = p_dir
	z_index = 90


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	var custom: Texture2D = null if kind == "beam" else Assets.tex("effects/" + kind)
	if custom != null:
		var s := custom.get_size() * (radius / maxf(1.0, custom.get_size().x * 0.5)) * 0.5
		draw_set_transform(Vector2.ZERO, dir.angle() if kind == "slash" else 0.0, Vector2.ONE)
		draw_texture_rect(custom, Rect2(-s * 0.5, s), false, Color(1, 1, 1, 1.0 - k))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	match kind:
		"ring":
			draw_circle(Vector2.ZERO, radius * k, Color(color, 0.22 * (1.0 - k)))
			draw_arc(Vector2.ZERO, radius * k, 0.0, TAU, 40, Color(color, 1.0 - k), 3.0)
		"slash":
			var a := dir.angle()
			var sweep := 1.8 * minf(1.0, k * 2.0)
			draw_arc(Vector2.ZERO, radius, a - 0.9, a - 0.9 + sweep, 18, Color(color, 1.0 - k), 5.0 * (1.0 - k) + 1.0)
		"beam":
			var d := dir.normalized() * radius
			draw_line(Vector2.ZERO, d, Color(color, 0.35 * (1.0 - k)), width * 2.4)
			draw_line(Vector2.ZERO, d, Color(color, 1.0 - k), width)
			draw_line(Vector2.ZERO, d, Color(1, 1, 1, 0.8 * (1.0 - k)), maxf(1.0, width * 0.35))
		"hit":
			for i in 7:
				var ang := TAU * float(i) / 7.0 + 0.4
				var from := Vector2.from_angle(ang) * radius * 0.3 * k
				var to := Vector2.from_angle(ang) * radius * (0.5 + 0.6 * k)
				draw_line(from, to, Color(color, 1.0 - k), 2.0)
		_:
			draw_circle(Vector2.ZERO, radius * (1.0 - k), Color(color, 0.6))
