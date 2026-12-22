class_name TouchJoystick  ## không đặt là "VirtualJoystick": tên đó trùng với node có sẵn trong Godot mới
extends Control
## Joystick ảo dạng "nổi": đặt ngón tay vào vùng bên trái màn hình thì cần điều khiển xuất hiện tại đó.
## Hỗ trợ cảm ứng đa điểm. Trên máy tính, kéo chuột trong vùng này cũng điều khiển được.

var value: Vector2 = Vector2.ZERO
var radius: float = 58.0

var _touch: int = -1
var _origin: Vector2 = Vector2.ZERO  ## toạ độ màn hình của tâm cần điều khiển
var _knob: Vector2 = Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _touch == -1 and is_visible_in_tree() and not Game.ui_blocking and get_global_rect().has_point(event.position):
				_touch = event.index
				_origin = event.position
				_update(event.position)
		elif event.index == _touch:
			_touch = -1
			value = Vector2.ZERO
			queue_redraw()
	elif event is InputEventScreenDrag and event.index == _touch:
		_update(event.position)


## Nhả cần điều khiển ngay (khi bị tắt trong Menu): không còn đang giữ hướng nào.
func reset() -> void:
	_touch = -1
	value = Vector2.ZERO
	queue_redraw()


func _update(pos: Vector2) -> void:
	var d := pos - _origin
	value = (d / radius).limit_length(1.0)
	_knob = value * radius
	queue_redraw()


## Vẽ bằng ảnh joystick_base.png (đế) và joystick_knob.png (núm) nếu có; kích thước đặt trong ui_skin.json -> joystick.base_size / knob_size (px).
func _draw_skin(center: Vector2, knob_center: Vector2, alpha: float) -> bool:
	var base := UISkin.tex("joystick_base")
	var knob := UISkin.tex("joystick_knob")
	if base == null and knob == null:
		return false
	var bs := float(UISkin.opt("joystick", "base_size", radius * 2.0))
	var ks := float(UISkin.opt("joystick", "knob_size", radius * 0.84))
	var col := Color(1, 1, 1, alpha)
	if base != null:
		draw_texture_rect(base, Rect2(center - Vector2(bs, bs) * 0.5, Vector2(bs, bs)), false, col)
	if knob != null:
		draw_texture_rect(knob, Rect2(knob_center - Vector2(ks, ks) * 0.5, Vector2(ks, ks)), false, col)
	return true


func _draw() -> void:
	if _touch == -1:
		# gợi ý vị trí cần điều khiển khi chưa chạm
		var rest := size * Vector2(0.5, 0.6)
		if _draw_skin(rest, rest, 0.5):
			return
		draw_arc(rest, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.18), 3.0)
		draw_circle(rest, radius * 0.38, Color(1, 1, 1, 0.12))
		return
	var o := _origin - global_position
	if _draw_skin(o, o + _knob, 1.0):
		return
	draw_circle(o, radius, Color(0, 0, 0, 0.25))
	draw_arc(o, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
	draw_circle(o + _knob, radius * 0.42, Color(1, 1, 1, 0.55))
