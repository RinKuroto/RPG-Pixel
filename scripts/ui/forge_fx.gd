class_name ForgeFx
extends Control
## Lớp hiệu ứng phủ lên bàn rèn (ForgeStage). Dùng cho Cường hóa, Đục lỗ, Khảm đá, Chế tạo cánh ("craft") và Cường hóa cánh ("wing").
## Chế tạo cánh và cường hóa cánh thành công có thêm lông vũ rơi xuống.
##   Giai đoạn 1 (nạp): nguyên liệu bay vào tâm, vòng phép xoay, đốm sáng hút về.
##   Giai đoạn 2 (lộ kết quả): loá sáng, rồi
##     thành công: sóng sáng, tia, đốm sáng bay lên và chữ "+N" nảy ra;
##     thất bại:   nứt vỡ, mảnh vụn bắn ra, ô trung tâm rung và chữ báo thất bại.
## Bấm chuột lên bàn khi đang chạy = tua nhanh tới kết quả.
## Lớp này là "top_level": không bị khung bàn rèn (clip_contents) cắt, sóng sáng và hạt tràn ra cả màn hình.
## Toạ độ vẫn tính theo bàn rèn: mỗi khung hình nó đặt lại vị trí, tỉ lệ cho trùng bàn rèn (`follow`).
## Phát tín hiệu `revealed` đúng lúc lộ kết quả (bảng đổi số "+N" hiển thị) và `finished` khi xong hẳn.

signal revealed
signal finished

const MAX_PARTS := 220

var speed: float = 1.0
var follow: Control = null  ## bàn rèn (ForgeStage): lớp hiệu ứng bám theo vị trí, tỉ lệ của nó

var _active: bool = false
var _t: float = 0.0
var _t_reveal: float = 0.85
var _t_end: float = 2.0
var _revealed: bool = false
var _kind: String = "enhance"
var _success: bool = true
var _col: Color = Color(1.0, 0.8, 0.3)
var _focus: Vector2 = Vector2.ZERO
var _anchor: Vector2 = Vector2.ZERO
var _src: Array = []
var _big: String = ""
var _small: String = ""
var _target: Control = null
var _target_base: Vector2 = Vector2.ZERO
var _radius: float = 60.0
var _big_fx: bool = true  ## cường hóa / chế tạo: hiệu ứng lớn; đục lỗ / khảm: nhỏ hơn
var _spark_acc: float = 0.0
var _parts: Array = []
var _cracks: Array = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	set_process(false)


func is_playing() -> bool:
	return _active


## kind: "enhance" | "drill" | "socket" | "craft" | "wing". focus = nơi lộ kết quả (tâm ô trung tâm, hoặc ô lỗ), anchor = tâm ô trung tâm (chỗ hiện chữ),
## sources = các Vector2 điểm xuất phát của nguyên liệu, target = ô trung tâm (rung khi nạp và khi thất bại).
func play(p_kind: String, p_success: bool, p_col: Color, p_focus: Vector2, p_anchor: Vector2, p_sources: Array, p_big: String, p_small: String, p_target: Control = null) -> void:
	stop()
	_kind = p_kind
	_success = p_success
	_col = p_col
	_focus = p_focus
	_anchor = p_anchor
	_src = p_sources
	_big = p_big
	_small = p_small
	_target = p_target
	if _target != null:
		_target_base = _target.position
	_big_fx = p_kind == "enhance" or p_kind == "craft" or p_kind == "wing"
	_radius = 70.0 if p_kind == "craft" else (60.0 if (p_kind == "enhance" or p_kind == "wing") else 34.0)
	match p_kind:
		"enhance", "wing":
			_t_reveal = 0.85
			_t_end = 2.0 if p_success else 1.75
		"craft":
			_t_reveal = 1.1
			_t_end = 2.6
		"drill":
			_t_reveal = 0.8
			_t_end = 1.75 if p_success else 1.5
		_:
			_t_reveal = 0.5
			_t_end = 1.3
	_t = 0.0
	_revealed = false
	_active = true
	_spark_acc = 0.0
	_sync_transform()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	queue_redraw()


## Dừng ngay, không phát tín hiệu.
func stop() -> void:
	if _target != null and is_instance_valid(_target):
		_target.position = _target_base
	_target = null
	_active = false
	_parts.clear()
	_cracks.clear()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	queue_redraw()


## Tua nhanh tới kết quả rồi kết thúc.
func skip() -> void:
	if not _active:
		return
	if not _revealed:
		_do_reveal()
	_finish()


func _gui_input(event: InputEvent) -> void:
	if _active and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		skip()
		accept_event()


func _finish() -> void:
	stop()
	finished.emit()


## Đặt lớp hiệu ứng trùng vị trí, góc xoay và tỉ lệ của bàn rèn (vì là top_level nên không tự đi theo node cha).
func _sync_transform() -> void:
	if follow == null or not is_instance_valid(follow) or not follow.is_inside_tree():
		return
	var gt: Transform2D = follow.get_global_transform()
	global_position = gt.origin
	rotation = gt.get_rotation()
	scale = gt.get_scale()


func _process(delta: float) -> void:
	if not _active:
		return
	_sync_transform()
	var dt := delta * speed
	_t += dt
	if not _revealed:
		_charge_sparks(dt)
	if not _revealed and _t >= _t_reveal:
		_do_reveal()
	_step_particles(dt)
	_shake()
	if _t >= _t_end:
		_finish()
		return
	queue_redraw()


func _shake() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var amp := 0.0
	if not _revealed:
		if _kind != "socket":
			amp = 3.0 * (_t / _t_reveal)
	elif not _success and (_kind == "enhance" or _kind == "wing"):
		amp = 9.0 * maxf(0.0, 1.0 - (_t - _t_reveal) / 0.6)
	_target.position = _target_base + Vector2(_rng.randf_range(-amp, amp), _rng.randf_range(-amp, amp))


# ------------------------------------------------------------------ hạt
func _add_part(p: Vector2, v: Vector2, life: float, sz: float, col: Color, grav: float) -> void:
	if _parts.size() >= MAX_PARTS:
		return
	_parts.append({"p": p, "v": v, "life": life, "max": life, "sz": sz, "col": col, "grav": grav})


func _burst(n: int, sp_min: float, sp_max: float, col: Color, grav: float, up_bias: float) -> void:
	for i in n:
		var ang := _rng.randf() * TAU
		var sp := _rng.randf_range(sp_min, sp_max)
		_add_part(_focus, Vector2(cos(ang), sin(ang)) * sp + Vector2(0.0, -up_bias), _rng.randf_range(0.6, 1.3), _rng.randf_range(2.0, 4.5), col, grav)


## Lông vũ rơi lả tả quanh nơi lộ kết quả (chế tạo / cường hóa cánh thành công).
func _feathers(n: int) -> void:
	for i in n:
		if _parts.size() >= MAX_PARTS:
			return
		var ang := _rng.randf() * TAU
		var sp := _rng.randf_range(30.0, 240.0)
		var life := _rng.randf_range(1.0, 1.7)
		_parts.append({"p": _focus, "v": Vector2(cos(ang), sin(ang)) * sp + Vector2(0.0, -50.0), "life": life, "max": life,
				"sz": _rng.randf_range(6.0, 11.0), "col": _col.lerp(Color.WHITE, 0.7), "grav": 55.0,
				"feather": true, "rot": _rng.randf() * TAU, "spin": _rng.randf_range(-4.0, 4.0)})


func _charge_sparks(dt: float) -> void:
	_spark_acc += dt * (30.0 if _big_fx else 22.0)
	while _spark_acc >= 1.0:
		_spark_acc -= 1.0
		var ang := _rng.randf() * TAU
		var r := _radius * _rng.randf_range(1.2, 1.9)
		var p := _focus + Vector2(cos(ang), sin(ang)) * r
		_add_part(p, (_focus - p) * 2.2, 0.45, _rng.randf_range(1.5, 3.0), _col.lightened(0.4), 0.0)


func _step_particles(dt: float) -> void:
	var i := _parts.size() - 1
	while i >= 0:
		var q: Dictionary = _parts[i]
		var life := float(q["life"]) - dt
		if life <= 0.0:
			_parts.remove_at(i)
		else:
			q["life"] = life
			var v: Vector2 = q["v"]
			v.y += float(q["grav"]) * dt
			q["v"] = v
			var pp: Vector2 = q["p"]
			q["p"] = pp + v * dt
			if q.has("feather"):
				q["rot"] = float(q["rot"]) + float(q["spin"]) * dt
		i -= 1


func _do_reveal() -> void:
	_revealed = true
	if _success:
		var n := (95 if _kind == "craft" else 70) if _big_fx else 40
		_burst(n, 40.0, 380.0 if _big_fx else 150.0, _col.lightened(0.35), 60.0, 40.0)
		if _kind == "craft" or _kind == "wing":
			_feathers(30 if _kind == "craft" else 18)
	else:
		_burst(36 if _big_fx else 22, 60.0, 260.0, Color(1.0, 0.4, 0.35), 420.0, 30.0)
		if _kind == "enhance" or _kind == "wing":
			for i in 7:
				var ang := TAU * float(i) / 7.0 + _rng.randf_range(-0.3, 0.3)
				var pts := PackedVector2Array()
				var cur := _focus
				pts.append(cur)
				for j in 4:
					var a2 := ang + _rng.randf_range(-0.5, 0.5)
					cur += Vector2(cos(a2), sin(a2)) * _rng.randf_range(14.0, 26.0)
					pts.append(cur)
				_cracks.append(pts)
	revealed.emit()


# ------------------------------------------------------------------ vẽ
static func _ease_out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)


static func _ease_in(k: float) -> float:
	return k * k * k


static func _ease_out_back(k: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)


func _draw() -> void:
	if not _active:
		return
	if _t < _t_reveal:
		_draw_charge(_t / _t_reveal)
	else:
		_draw_reveal(_t - _t_reveal)
	_draw_particles()
	if _revealed:
		_draw_text(_t - _t_reveal)


func _draw_runes(c: Vector2, radius: float, rot: float, a: float) -> void:
	draw_arc(c, radius, 0.0, TAU, 48, Color(_col, a), 2.0)
	draw_arc(c, radius * 0.78, 0.0, TAU, 40, Color(_col, a * 0.7), 1.0)
	for i in 12:
		var ang := rot + TAU * float(i) / 12.0
		var d := Vector2(cos(ang), sin(ang))
		draw_line(c + d * radius * 0.86, c + d * radius, Color(_col, a), 2.0)
	for k in 2:
		var pts := PackedVector2Array()
		for i in 4:
			var ang2 := (-rot if k == 0 else rot) + TAU * float(i % 3) / 3.0 + (PI / 3.0 if k == 1 else 0.0)
			pts.append(c + Vector2(cos(ang2), sin(ang2)) * radius * 0.78)
		draw_polyline(pts, Color(_col, a * 0.8), 1.5)


func _draw_charge(k: float) -> void:
	var f := _focus
	_draw_runes(f, _radius * _ease_out(k), _t * 2.4, 0.2 + 0.6 * k)
	draw_circle(f, _radius * 0.9 * k, Color(_col, 0.07 + 0.12 * k))
	draw_circle(f, _radius * 0.5 * k, Color(_col, 0.18 * k))
	for i in _src.size():
		var s: Vector2 = _src[i]
		var side := 1.0 if i % 2 == 0 else -1.0
		for j in 6:
			var kk := clampf(k - float(j) * 0.045, 0.0, 1.0)
			var dir := f - s
			var perp := Vector2(-dir.y, dir.x).normalized() * sin(kk * PI) * 22.0 * side
			var pos := s.lerp(f, _ease_in(kk)) + perp
			var al := (1.0 - float(j) / 6.0) * (0.9 if k < 0.95 else (1.0 - k) * 18.0)
			draw_circle(pos, 6.0 - float(j) * 0.7, Color(_col.lightened(0.3), clampf(al, 0.0, 1.0)))


func _draw_reveal(dt: float) -> void:
	var f := _focus
	var col := _col if _success else Color(1.0, 0.35, 0.3)
	if dt < 0.35:
		draw_circle(f, _radius * (0.8 + dt * 7.0), Color(1, 1, 1, (1.0 - dt / 0.35) * (0.85 if _success else 0.5)))
	if _success:
		var speed_w := 460.0 if _big_fx else 190.0
		var reach := 560.0 if _big_fx else 170.0
		for w in 3:
			var r := (dt - float(w) * 0.12) * speed_w
			if r > 0.0:
				draw_arc(f, r, 0.0, TAU, 64, Color(col, clampf(1.0 - r / reach, 0.0, 1.0) * 0.85), 3.0 - float(w) * 0.6)
		var ray_n := 14 if _big_fx else 9
		var ray_len := _radius * 0.7 + _radius * 1.3 * _ease_out(minf(dt / 0.5, 1.0))
		var ray_al := clampf(1.0 - dt / 1.1, 0.0, 1.0)
		for i in ray_n:
			var ang := TAU * float(i) / float(ray_n) + dt * 0.9
			var d := Vector2(cos(ang), sin(ang))
			draw_line(f + d * _radius * 0.6, f + d * (_radius * 0.6 + ray_len), Color(col.lightened(0.5), ray_al * 0.8), 3.0)
		draw_circle(f, _radius * (0.9 + 0.1 * sin(dt * 9.0)), Color(col, 0.16 * clampf(1.4 - dt, 0.0, 1.0)))
	else:
		var crack_al := clampf(1.0 - dt / 0.9, 0.0, 1.0)
		for c in _cracks:
			var pts: PackedVector2Array = c
			draw_polyline(pts, Color(1.0, 0.45, 0.4, crack_al), 2.0)
		draw_circle(f, _radius * 1.1, Color(0.6, 0.05, 0.05, 0.25 * clampf(1.0 - dt / 0.8, 0.0, 1.0)))


func _draw_particles() -> void:
	for q in _parts:
		var d: Dictionary = q
		var life_f := clampf(float(d["life"]) / float(d["max"]), 0.0, 1.0)
		var c: Color = d["col"]
		var pp: Vector2 = d["p"]
		if d.has("feather"):
			_draw_feather(pp, float(d["rot"]), float(d["sz"]) * (0.7 + 0.3 * life_f), Color(c, life_f))
		else:
			draw_circle(pp, float(d["sz"]) * (0.5 + 0.5 * life_f), Color(c, life_f))


func _draw_feather(p: Vector2, rot: float, ln: float, col: Color) -> void:
	var xf := Transform2D(rot, p)
	var pts := PackedVector2Array([
		xf * Vector2(ln, 0.0), xf * Vector2(ln * 0.35, ln * 0.22), xf * Vector2(-ln * 0.55, ln * 0.14),
		xf * Vector2(-ln * 0.8, 0.0), xf * Vector2(-ln * 0.55, -ln * 0.14), xf * Vector2(ln * 0.35, -ln * 0.22)])
	draw_colored_polygon(pts, col)
	draw_line(xf * Vector2(-ln * 0.8, 0.0), xf * Vector2(ln, 0.0), Color(1, 1, 1, col.a * 0.7), 1.0)


func _draw_text(dt: float) -> void:
	if _big == "":
		return
	var font := Assets.font()
	var pop := _ease_out_back(clampf(dt / 0.35, 0.0, 1.0))
	var rise := _ease_out(clampf(dt / 0.7, 0.0, 1.0)) * 16.0
	var fs := int(lerpf(18.0, 40.0, clampf(pop, 0.0, 1.2)))
	var fade := clampf((_t_end - _t) / 0.4, 0.0, 1.0)
	var col := Color(1.0, 0.92, 0.5) if _success else Color(1.0, 0.5, 0.45)
	# Bề rộng chữ đo thật: chữ dài không bị cắt cụt như khi cố định 220px; vẫn giữ chữ nằm trong khung bàn rèn.
	var w_big := maxf(220.0, font.get_string_size(_big, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x + 16.0)
	var w_small := 0.0
	if _small != "":
		w_small = font.get_string_size(_small, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14).x + 16.0
	var w := maxf(w_big, w_small)
	var x0 := clampf(_anchor.x - w * 0.5, 4.0, maxf(4.0, size.x - w - 4.0))
	var pos := Vector2(x0, _anchor.y - 66.0 - rise)
	draw_string_outline(font, pos, _big, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 6, Color(0, 0, 0, 0.85 * fade))
	draw_string(font, pos, _big, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(col, fade))
	if _small != "":
		var pos2 := pos + Vector2(0.0, 20.0)
		draw_string_outline(font, pos2, _small, HORIZONTAL_ALIGNMENT_CENTER, w, 14, 4, Color(0, 0, 0, 0.85 * fade))
		draw_string(font, pos2, _small, HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color(1, 1, 1, fade))
