class_name CharacterView
extends Control
## Khung hiển thị nhân vật (góc trên bên trái tab Thông tin): vẽ nhân vật đang chơi với đúng diện mạo hiện tại
## (mũ / áo / quần / Ngụy trang đang mặc), đứng yên nhìn xuống, phóng to cho dễ nhìn và nhún nhẹ như đang thở.
## Chưa có sprite thì vẽ hình tạm bằng code giống ngoài game.

var _t: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(230, 132)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.box(Color(0.05, 0.07, 0.12), UIKit.COL_BORDER.darkened(0.35), 8, 2, 0), rect)
	var pd := Game.pd
	if pd == null:
		return
	var cdef := pd.class_def()
	var tint := Color.from_string(str(cdef.get("color", "#ffffff")), Color.WHITE)
	var foot := Vector2(size.x * 0.5, size.y - 18.0)

	# quầng sáng nền + bóng dưới chân
	draw_circle(Vector2(size.x * 0.5, size.y * 0.5), size.y * 0.55, Color(tint, 0.07))
	draw_set_transform(foot, 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 38.0, Color(0, 0, 0, 0.35))

	# nhân vật (diện mạo theo trang bị, xem Appearance / Paperdoll): hình ảnh pixel phóng theo số nguyên cho khỏi vỡ nét,
	# hình tạm vẽ bằng code thì phóng mượt theo khung
	var model := Appearance.current(pd)
	var height := float(model.get("height", 22.0))
	if height <= 0.0:
		height = 22.0
	var k := 96.0 / maxf(height, 1.0)
	if bool(model.get("vector", false)):
		k = clampf(k, 1.0, 4.0)
	else:
		k = clampf(floorf(k), 1.0, 6.0)
	var bob := sin(_t * 2.2) * 1.5
	draw_set_transform(foot + Vector2(0.0, bob), 0.0, Vector2(k, k))
	if not Paperdoll.draw(self, model, 0, _t, false):
		_draw_placeholder(tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Hình tạm giống Actor._draw_placeholder (nhìn xuống).
func _draw_placeholder(c: Color) -> void:
	var r := 11.0
	var centre := Vector2(0.0, -r)
	draw_circle(centre, r, c.darkened(0.4))
	draw_circle(centre, r - 1.5, c)
	for s in [-1.0, 1.0]:
		var eye := centre + Vector2(r * 0.32 * float(s), r * 0.4 - 2.0)
		draw_circle(eye, 2.2, Color.WHITE)
		draw_circle(eye + Vector2(0.0, 0.8), 1.1, Color.BLACK)
