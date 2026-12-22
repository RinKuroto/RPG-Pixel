class_name Telegraph
extends Node2D
## Vùng cảnh báo trên mặt đất trước khi Boss / quái Tinh Anh ra đòn.
## Viền đỏ cho biết đòn sẽ trúng đâu, phần tô đầy dần cho biết còn bao lâu nữa thì nổ.
## Hình dạng: "circle" (vòng tròn) hoặc "line" (dải chữ nhật dùng cho đòn lao tới).

var shape: String = "circle"
var radius: float = 48.0
var length: float = 160.0
var width: float = 32.0
var dir: Vector2 = Vector2.RIGHT
var color: Color = Color(1.0, 0.25, 0.2)
var duration: float = 1.0
## Cách vẽ vùng đỏ khi chiêu đã có hoạt ảnh "warn" bằng sprite: "full" = như cũ (tô đầy + viền), "edge" = chỉ viền mảnh (người chơi vẫn thấy ranh giới trúng đòn),
## "hide" = không vẽ gì (hoạt ảnh tự thể hiện vùng nguy hiểm). Xem SkillFx, giai đoạn warn / warn_line, khoá "zone".
var zone: String = "full"
var _t: float = 0.0


func setup_circle(pos: Vector2, p_radius: float, p_color: Color, p_duration: float) -> void:
	shape = "circle"
	position = pos
	radius = p_radius
	color = p_color
	duration = maxf(0.05, p_duration)


func setup_line(pos: Vector2, p_dir: Vector2, p_length: float, p_width: float, p_color: Color, p_duration: float) -> void:
	shape = "line"
	position = pos
	dir = p_dir
	length = p_length
	width = p_width
	color = p_color
	duration = maxf(0.05, p_duration)


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration + 0.1:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	var blink := 0.5 + 0.5 * sin(_t * 16.0)
	var edge := Color(color.r, color.g, color.b, 0.55 + 0.4 * blink * k)
	if zone == "hide":
		return
	var fill := zone == "full"
	if zone == "edge":
		edge.a *= 0.7
	if shape == "line":
		draw_set_transform(Vector2.ZERO, dir.angle(), Vector2.ONE)
		var full := Rect2(0.0, -width * 0.5, length, width)
		if fill:
			draw_rect(full, Color(color.r, color.g, color.b, 0.10))
			draw_rect(Rect2(0.0, -width * 0.5, length * k, width), Color(color.r, color.g, color.b, 0.32))
		draw_rect(full, edge, false, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if fill:
		draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, 0.10))
		draw_circle(Vector2.ZERO, radius * k, Color(color.r, color.g, color.b, 0.32))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, edge, 2.0)
