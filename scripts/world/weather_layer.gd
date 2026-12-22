class_name WeatherLayer
extends Control
## Mưa, tuyết, bão (mưa + sét), đom đóm, tàn lửa. Vẽ bằng code trong không gian màn hình nên không cần ảnh hay shader và chạy được
## ở mọi chế độ hiển thị. Hạt bám theo camera (đi xa thì hạt trôi ngược lại một phần) để cảm giác nằm trong thế giới.
## EnvironmentFX đặt đích bằng set_target(); đổi loại thời tiết thì mờ dần loại cũ rồi hiện loại mới.

const MAX_PARTS := 600
const BASE_COUNT := {"rain": 380, "storm": 520, "snow": 240, "fireflies": 36, "embers": 70}
const DEPTH := {"rain": 0.5, "storm": 0.5, "snow": 0.85, "fireflies": 1.0, "embers": 1.0}
const WIND_PUSH := {"rain": 150.0, "storm": 260.0, "snow": 28.0, "fireflies": 0.0, "embers": 40.0}

var wtype: String = "none"
var target_type: String = "none"
var target_intensity: float = 0.0
var target_wind: float = 0.0
var intensity: float = 0.0
var wind: float = 0.0
var tone: Color = Color.WHITE  ## nhân vào màu hạt (ban đêm tối đi)
var camera: Camera2D = null
var quality_factor: float = 1.0  ## 0-1: nhân số hạt (máy yếu giảm xuống)

var _pos: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()
var _aux: PackedFloat32Array = PackedFloat32Array()
var _splash: Array = []  ## mỗi phần tử [x, y, tuổi]
var _splash_acc: float = 0.0
var _flash: float = 0.0
var _flash_next: float = 6.0
var _flash_queue: float = -1.0
var _t: float = 0.0
var _last_cam: Vector2 = Vector2.ZERO
var _have_cam: bool = false
var _drawn: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_pos.resize(MAX_PARTS)
	_vel.resize(MAX_PARTS)
	_aux.resize(MAX_PARTS)
	_reset_type()  # phòng trường hợp snap() chạy trước khi nút vào cây


## Đặt thời tiết đích. Cùng loại thì chỉ đổi độ đậm; khác loại thì mờ dần loại cũ rồi đổi.
func set_target(type: String, p_intensity: float, p_wind: float) -> void:
	target_type = type if BASE_COUNT.has(type) else "none"
	target_intensity = clampf(p_intensity, 0.0, 1.0) if target_type != "none" else 0.0
	target_wind = clampf(p_wind, -1.0, 1.0)


## Đặt ngay không chờ mờ dần (dùng lúc dựng map).
func snap(type: String, p_intensity: float, p_wind: float) -> void:
	set_target(type, p_intensity, p_wind)
	wtype = target_type
	intensity = target_intensity
	wind = target_wind
	_reset_type()


func _area() -> Vector2:
	return size if size.x > 16.0 and size.y > 16.0 else Vector2(960.0, 540.0)


func _active() -> int:
	if wtype == "none" or _pos.size() < MAX_PARTS:
		return 0
	return clampi(int(float(BASE_COUNT.get(wtype, 0)) * intensity * quality_factor), 0, MAX_PARTS)


func _reset_type() -> void:
	_splash.clear()
	_flash = 0.0
	if _pos.size() < MAX_PARTS:
		return
	for i in MAX_PARTS:
		_init_particle(i, true)


func _init_particle(i: int, anywhere: bool) -> void:
	var a := _area()
	var x := randf_range(-40.0, a.x + 40.0)
	var y := randf_range(-40.0, a.y + 40.0)
	match wtype:
		"rain":
			_vel[i] = Vector2(0.0, randf_range(520.0, 760.0))
		"storm":
			_vel[i] = Vector2(0.0, randf_range(640.0, 900.0))
		"snow":
			_vel[i] = Vector2(0.0, randf_range(34.0, 78.0))
			_aux[i] = randf() * TAU
		"fireflies":
			_vel[i] = Vector2.from_angle(randf() * TAU) * randf_range(6.0, 18.0)
			_aux[i] = randf() * TAU
		"embers":
			_vel[i] = Vector2(0.0, -randf_range(26.0, 64.0))
			_aux[i] = randf() * TAU
			if not anywhere:
				y = a.y + randf_range(0.0, 40.0)
		_:
			pass
	_pos[i] = Vector2(x, y)


func _process(delta: float) -> void:
	_t += delta
	_ease_state(delta)
	_update_lightning(delta)
	var n := _active()
	if n <= 0 and _flash <= 0.01 and _splash.is_empty():
		if _drawn:
			_drawn = false
			queue_redraw()
		return
	var a := _area()
	var shift := Vector2.ZERO
	if camera != null and is_instance_valid(camera):
		var c := camera.get_screen_center_position()
		if _have_cam:
			var dc := c - _last_cam
			if dc.length() < 300.0:
				shift = -dc * camera.zoom.x * float(DEPTH.get(wtype, 0.6))
		_last_cam = c
		_have_cam = true
	var push := wind * float(WIND_PUSH.get(wtype, 0.0))
	var wrap_w := a.x + 100.0
	var wrap_h := a.y + 100.0
	for i in n:
		var p: Vector2 = _pos[i]
		var v: Vector2 = _vel[i]
		match wtype:
			"snow":
				p.x += sin(_t * 1.3 + _aux[i]) * 18.0 * delta
			"fireflies":
				v = v.rotated(sin(_t * 0.7 + _aux[i]) * delta * 2.0)
				_vel[i] = v
			"embers":
				p.x += sin(_t * 1.8 + _aux[i]) * 22.0 * delta
			_:
				pass
		p += v * delta + shift + Vector2(push * delta, 0.0)
		p.x = fposmod(p.x + 50.0, wrap_w) - 50.0
		p.y = fposmod(p.y + 50.0, wrap_h) - 50.0
		_pos[i] = p
	if wtype == "rain" or wtype == "storm":
		_splash_acc += (60.0 if wtype == "storm" else 34.0) * intensity * quality_factor * delta
		while _splash_acc >= 1.0:
			_splash_acc -= 1.0
			if _splash.size() < 48:
				_splash.append([randf_range(0.0, a.x), randf_range(a.y * 0.3, a.y), 0.0])
	var k := 0
	while k < _splash.size():
		var s: Array = _splash[k]
		s[2] = float(s[2]) + delta
		if float(s[2]) > 0.35:
			_splash.remove_at(k)
		else:
			k += 1
	_drawn = true
	queue_redraw()


func _ease_state(delta: float) -> void:
	wind = move_toward(wind, target_wind, delta * 0.5)
	if target_type != wtype:
		intensity = move_toward(intensity, 0.0, delta * 0.45)
		if intensity <= 0.001:
			wtype = target_type
			_reset_type()
	else:
		intensity = move_toward(intensity, target_intensity, delta * 0.4)


func _update_lightning(delta: float) -> void:
	if wtype == "storm" and intensity > 0.3:
		_flash_next -= delta
		if _flash_next <= 0.0:
			_flash = 1.0
			_flash_queue = randf_range(0.12, 0.25)
			_flash_next = randf_range(4.0, 12.0)
	if _flash_queue > 0.0:
		_flash_queue -= delta
		if _flash_queue <= 0.0:
			_flash = 0.75
			_flash_queue = -1.0
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 3.0)


func _draw() -> void:
	var n := _active()
	var a := _area()
	if n > 0:
		match wtype:
			"rain", "storm":
				_draw_rain(n)
			"snow":
				_draw_snow(n)
			"fireflies":
				_draw_fireflies(n)
			"embers":
				_draw_embers(n)
			_:
				pass
	if _flash > 0.01:
		draw_rect(Rect2(Vector2.ZERO, a), Color(0.86, 0.9, 1.0, _flash * 0.5))


func _draw_rain(n: int) -> void:
	var storm := wtype == "storm"
	var push := wind * float(WIND_PUSH.get(wtype, 0.0))
	var pts := PackedVector2Array()
	pts.resize(n * 2)
	for i in n:
		var p: Vector2 = _pos[i]
		var v: Vector2 = _vel[i]
		pts[i * 2] = p
		pts[i * 2 + 1] = p - Vector2(push, v.y) * 0.03
	var base := Color(0.72, 0.8, 0.92, 0.5 if not storm else 0.58)
	draw_multiline(pts, Color(base.r * tone.r, base.g * tone.g, base.b * tone.b, base.a), 1.0)
	for s in _splash:
		var sp: Array = s
		var age := float(sp[2]) / 0.35
		draw_set_transform(Vector2(float(sp[0]), float(sp[1])), 0.0, Vector2(1.0, 0.4))
		draw_arc(Vector2.ZERO, 1.5 + age * 6.0, 0.0, TAU, 10, Color(0.8 * tone.r, 0.86 * tone.g, 0.95 * tone.b, 0.45 * (1.0 - age)), 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_snow(n: int) -> void:
	for i in n:
		var p: Vector2 = _pos[i]
		var sz := float(1 + i % 3) * 1.3
		var al := 0.6 + 0.12 * float(i % 3)
		draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(tone.r, tone.g, tone.b, al))


func _draw_fireflies(n: int) -> void:
	for i in n:
		var p: Vector2 = _pos[i]
		var pulse := 0.5 + 0.5 * sin(_t * 2.2 + _aux[i])
		draw_circle(p, 7.0, Color(0.85, 1.0, 0.45, 0.1 * pulse))
		draw_circle(p, 1.8, Color(0.9, 1.0, 0.55, 0.35 + 0.65 * pulse))


func _draw_embers(n: int) -> void:
	for i in n:
		var p: Vector2 = _pos[i]
		var fl := 0.55 + 0.45 * sin(_t * 7.0 + _aux[i] * 3.0)
		var col := Color(1.0, 0.55 + 0.25 * sin(_aux[i]), 0.2, 0.75 * fl)
		draw_circle(p, 5.0, Color(col.r, col.g, col.b, 0.1 * fl))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), col)
