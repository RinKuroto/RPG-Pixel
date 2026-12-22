class_name SkillBurst
extends Node2D
## Hình ảnh tạm vẽ bằng code cho các kỹ năng mới (gai đất, sét, vật rơi, vòng sóng, quạt chém). SkillExec tạo ra, phát hết thì tự xoá.
## Đây chỉ là hình thay thế để kỹ năng chạy được ngay: khi bạn vẽ sprite (giai đoạn area, hit, projectile, beam...) thì SkillExec dùng
## sprite thay cho hình này. Kích thước lấy từ chính thông số của kỹ năng (bán kính, độ dài...), nên không cần khai gì thêm.
##
## Các kiểu (style):
##   spike  gai nhọn trồi lên từ mặt đất rồi lún xuống.
##   bolt   tia sét ngoằn ngoèo từ node tới "to_pos" (toạ độ thế giới), nhấp nháy.
##   drop   vật nặng rơi chéo từ trên cao xuống node (thiên thạch); có "fx" thì vẽ sprite thay hình tạm.
##   wave   vòng sóng lan từ tâm ra bán kính "radius".
##   fan    quạt chém hướng "dir", góc "arc" (radian), tầm "radius".

var style: String = "spike"
var color: Color = Color.WHITE
var radius: float = 30.0
var dur: float = 0.4
var height: float = 56.0
var dir: Vector2 = Vector2.RIGHT
var to_pos: Vector2 = Vector2.ZERO
var arc: float = 1.5
var width: float = 4.0
var fx: Dictionary = {}  ## sprite của vật rơi (SkillFx.stage(id, "projectile")); rỗng = hình tạm
var _age: float = 0.0
var _seed: int = 0
var _pts: PackedVector2Array = PackedVector2Array()
var _flick: float = 0.0


## Tạo và thêm vào thế giới. floor = true thì nằm dưới nhân vật (vòng sóng, vệt đất).
static func spawn(st: String, pos: Vector2, col: Color, r: float, duration: float, opts: Dictionary = {}) -> SkillBurst:
	var w := Game.world as World
	if w == null:
		return null
	var b := SkillBurst.new()
	b.style = st
	b.position = pos
	b.color = col
	b.radius = r
	b.dur = maxf(0.05, duration)
	b.z_index = 80
	b.height = float(opts.get("height", 56.0))
	b.dir = Vector2(opts.get("dir", Vector2.RIGHT))
	b.to_pos = Vector2(opts.get("to_pos", pos))
	b.arc = float(opts.get("arc", 1.5))
	b.width = float(opts.get("width", 4.0))
	b.fx = opts.get("fx", {})
	b._seed = randi()
	if bool(opts.get("floor", false)) and w.fx_floor != null:
		w.fx_floor.add_child(b)
	else:
		w.add_child(b)
	return b


func _ready() -> void:
	if style == "bolt":
		_regen()


func _process(delta: float) -> void:
	_age += delta
	if _age >= dur:
		queue_free()
		return
	if style == "bolt":
		_flick += delta
		if _flick >= 0.045:
			_flick = 0.0
			_regen()
	queue_redraw()


## Dựng lại đường sét ngoằn ngoèo (gọi vài lần mỗi giây để nhấp nháy).
func _regen() -> void:
	var a := Vector2.ZERO
	var b := to_pos - global_position
	var n := clampi(int(b.length() / 22.0), 4, 14)
	var side := b.orthogonal().normalized()
	_pts = PackedVector2Array()
	_pts.append(a)
	for i in range(1, n):
		var f := float(i) / float(n)
		_pts.append(a.lerp(b, f) + side * randf_range(-1.0, 1.0) * minf(18.0, b.length() * 0.09))
	_pts.append(b)


func _draw() -> void:
	var u := clampf(_age / dur, 0.0, 1.0)
	match style:
		"spike":
			_draw_spike(u)
		"bolt":
			_draw_bolt(u)
		"drop":
			_draw_drop(u)
		"wave":
			_draw_wave(u)
		"fan":
			_draw_fan(u)


func _draw_spike(u: float) -> void:
	var grow := 1.0 - pow(1.0 - clampf(u / 0.22, 0.0, 1.0), 3.0)
	var sink := clampf((u - 0.65) / 0.35, 0.0, 1.0)
	var h := height * grow * (1.0 - sink)
	var a := 1.0 - sink * 0.8
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))  # vệt nứt trên mặt đất
	draw_arc(Vector2.ZERO, radius * (0.55 + 0.45 * grow), 0.0, TAU, 20, Color(color.r * 0.5, color.g * 0.5, color.b * 0.5, 0.55 * a), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if h < 3.0:
		return
	var lean := dir.x * 0.12
	var items := [[0.0, 1.0, 1.0], [-0.55, 0.62, 0.7], [0.55, 0.7, 0.72], [-0.2, 0.4, 0.5], [0.25, 0.48, 0.55]]
	for it in items:
		var ox := float(it[0]) * radius * 0.9 + rng.randf_range(-3.0, 3.0)
		var hh: float = h * float(it[1]) * rng.randf_range(0.9, 1.1)
		var bw: float = radius * 0.34 * float(it[2])
		var tip := Vector2(ox + lean * hh, -hh)
		var base_l := Vector2(ox - bw, 0.0)
		var base_r := Vector2(ox + bw, 0.0)
		var dark := Color(color.r * 0.55, color.g * 0.55, color.b * 0.55, a)
		var lite := Color(minf(color.r + 0.35, 1.0), minf(color.g + 0.35, 1.0), minf(color.b + 0.35, 1.0), a)
		draw_colored_polygon(PackedVector2Array([base_l, tip, base_r]), Color(color.r, color.g, color.b, a))
		draw_colored_polygon(PackedVector2Array([base_l, tip, Vector2(ox, 0.0)]), dark)  # nửa tối cho có khối
		draw_polyline(PackedVector2Array([base_l, tip, base_r]), lite, 1.5)


func _draw_bolt(u: float) -> void:
	if _pts.size() < 2:
		return
	var a := 1.0 - clampf((u - 0.55) / 0.45, 0.0, 1.0)
	draw_polyline(_pts, Color(color.r, color.g, color.b, 0.28 * a), width * 3.2)
	draw_polyline(_pts, Color(color.r, color.g, color.b, 0.85 * a), width * 1.3)
	draw_polyline(_pts, Color(1.0, 1.0, 1.0, a), maxf(1.0, width * 0.5))
	var end := _pts[_pts.size() - 1]
	draw_circle(end, radius * 0.35 * (1.0 - u * 0.6), Color(1.0, 1.0, 1.0, 0.55 * a))  # loé sáng chỗ sét đánh


func _draw_drop(u: float) -> void:
	var fall := u * u  # rơi nhanh dần
	var start := Vector2(-radius * 0.7, -300.0)
	var at := start.lerp(Vector2.ZERO, fall)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))  # bóng trên đất to dần
	draw_circle(Vector2.ZERO, radius * (0.25 + 0.75 * u), Color(0.0, 0.0, 0.0, 0.18 + 0.2 * u))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var ang := (Vector2.ZERO - start).angle()
	if not fx.is_empty():
		var tint := Color(fx["color"]) if bool(fx["tint"]) else Color.WHITE
		SkillFx.draw_frame(self, fx, _age, ang if bool(fx["rotate"]) else 0.0, false, 0.0, 0.0, tint, at)
		return
	var rr := radius * 0.42
	for i in 7:  # đuôi lửa phía sau
		var f := float(i) / 7.0
		var tp := at - Vector2.from_angle(ang) * f * 90.0
		draw_circle(tp, rr * (1.0 - f * 0.75), Color(1.0, 0.45 + 0.3 * f, 0.1, 0.5 * (1.0 - f)))
	draw_circle(at, rr, Color(0.32, 0.18, 0.12))
	draw_circle(at + Vector2(-rr * 0.25, -rr * 0.25), rr * 0.55, Color(0.5, 0.28, 0.16))
	draw_arc(at, rr, 0.0, TAU, 18, Color(1.0, 0.65, 0.2), 2.5)


func _draw_wave(u: float) -> void:
	var r := maxf(2.0, radius * (1.0 - pow(1.0 - u, 2.0)))
	var a := 1.0 - u
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color.r, color.g, color.b, 0.35 * a), width * 2.4)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color.r, color.g, color.b, 0.9 * a), width)
	draw_arc(Vector2.ZERO, maxf(1.0, r - width * 1.2), 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.5 * a), 1.5)


func _draw_fan(u: float) -> void:
	var r := radius * (1.0 - pow(1.0 - clampf(u * 2.0, 0.0, 1.0), 2.0))
	var a := 1.0 - clampf((u - 0.3) / 0.7, 0.0, 1.0)
	if r < 4.0:
		return
	var base := dir.angle()
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in 13:
		pts.append(Vector2.from_angle(base - arc * 0.5 + arc * float(i) / 12.0) * r)
	draw_colored_polygon(pts, Color(color.r, color.g, color.b, 0.32 * a))
	draw_arc(Vector2.ZERO, r, base - arc * 0.5, base + arc * 0.5, 20, Color(1.0, 1.0, 1.0, 0.9 * a), 3.0)
	draw_line(Vector2.ZERO, Vector2.from_angle(base - arc * 0.5) * r, Color(color.r, color.g, color.b, 0.7 * a), 2.0)
	draw_line(Vector2.ZERO, Vector2.from_angle(base + arc * 0.5) * r, Color(color.r, color.g, color.b, 0.7 * a), 2.0)
