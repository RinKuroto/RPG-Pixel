class_name SkillObject
extends Node2D
## Vật thể do kỹ năng của người chơi tạo ra rồi ở lại một lúc (SkillExec.start tạo qua SkillObject.spawn):
##   turret     trụ / cổ thụ / tinh thể: đứng yên, mỗi "interval" giây bắn "max_targets" kẻ địch gần nhất trong "radius".
##              Loại đạn "shot": thorn (gai độc), bolt (cầu năng lượng), fire (cầu lửa), ice (mảnh băng), arrow (tên), beam (tia sáng, trúng ngay).
##   orbit      "count" tinh cầu xoay quanh người trong "duration" giây, chạm kẻ địch là gây sát thương (mỗi tên cách "tick" giây một lần).
##   vortex     hố hút: kéo kẻ địch trong "radius" về tâm với lực "pull" (px/giây) và gây sát thương mỗi "tick" giây.
##   boomerang  bay ra "range", quay lại với người chơi; mỗi kẻ địch bị trúng một lần lúc đi và một lần lúc về.
## Hình ảnh: giai đoạn "body" của kỹ năng (sprite sheet, xem SkillFx); chưa có thì vẽ hình tạm bằng code.
## Sát thương và hiệu ứng cấp 10 đi qua SkillExec.hit; trạng thái (làm chậm, trói, choáng, mất máu, hất lùi) qua SkillExec.apply_status.

const FADE := 0.35
const SHOT_SPEED := {"thorn": 520.0, "bolt": 420.0, "fire": 340.0, "ice": 480.0, "arrow": 560.0}
const LOOK_HEIGHT := {"tree": 82.0, "crystal": 54.0, "totem": 64.0, "statue": 70.0}

var p: Player = null
var sid: String = ""
var s: Dictionary = {}
var mode: String = "turret"
var mult: float = 1.0
var col: Color = Color.WHITE
var ctx: Dictionary = {}
var dir: Vector2 = Vector2.RIGHT
var life: float = 8.0

var _age: float = 0.0
var _gone: bool = false
var _fade: float = 0.0
var _cool: float = 0.0
var _flash: float = 0.0
var _phase: float = 0.0
var _body: Dictionary = {}
var _status_at: Dictionary = {}  ## id quái -> thời điểm (theo _age) được gây trạng thái lại
var _hit_at: Dictionary = {}  ## id quái -> thời điểm được đánh lại (tinh cầu, hố hút)
var _darts: Array = []  ## đạn của trụ đang bay
var _bm_start: Vector2 = Vector2.ZERO
var _bm_out: bool = true
var _bm_seen: Array = [{}, {}]  ## [lúc đi, lúc về]: id quái đã bị trúng


## Tạo một vật thể tại "at". Kỹ năng đã có vật thể cùng loại còn đang tồn tại thì cái cũ tan đi (trừ bumerang, ném được nhiều cái).
static func spawn(player: Player, skill_id: String, def: Dictionary, at: Vector2, md: String, cx: Dictionary, dmg_mult: float,
		d: Vector2 = Vector2.RIGHT) -> SkillObject:
	var w := Game.world as World
	if w == null or w.entities == null:
		return null
	if md != "boomerang":
		for o in Game.get_tree().get_nodes_in_group("skill_objects"):
			var other := o as SkillObject
			if other != null and other.sid == skill_id and other.p == player:
				other.dismiss()
	var ob := SkillObject.new()
	ob.p = player
	ob.sid = skill_id
	ob.s = def
	ob.mode = md
	ob.mult = dmg_mult
	ob.col = Color.from_string(str(def.get("color", "#ffffff")), Color.WHITE)
	ob.ctx = cx
	ob.dir = d.normalized() if d.length() > 0.01 else Vector2.RIGHT
	ob.life = maxf(0.5, float(def.get("duration", 8.0)))
	ob.position = at
	match md:
		"turret":
			w.entities.add_child(ob)  # tự sắp xếp theo trục Y cùng nhân vật
		"vortex":
			(w.fx_floor if w.fx_floor != null else w).add_child(ob)  # nằm dưới nhân vật
		_:
			ob.z_index = 85
			w.add_child(ob)
	return ob


func _ready() -> void:
	add_to_group("skill_objects")
	_body = SkillFx.stage(sid, "body")
	match mode:
		"turret":
			_cool = 0.4  # chờ trụ mọc lên xong mới bắn
			scale = Vector2(0.6, 0.05)
		"boomerang":
			_bm_start = global_position
			life = 8.0


## Cho vật thể tan biến (hết giờ, bị thay bằng cái mới, người chơi chết).
func dismiss() -> void:
	if not _gone:
		_gone = true
		_fade = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _gone:
		_fade += delta
		if _fade >= FADE:
			queue_free()
			return
		modulate.a = 1.0 - _fade / FADE
		queue_redraw()
		return
	if p == null or not is_instance_valid(p) or p.dead or Game.world == null:
		dismiss()
		return
	if _age >= life:
		dismiss()
		return
	match mode:
		"turret":
			var k := clampf(_age / 0.35, 0.0, 1.0)
			scale = Vector2(lerpf(0.6, 1.0, k), maxf(0.05, 1.0 - pow(1.0 - k, 3.0)))  # mọc từ dưới đất lên
			_tick_turret(delta)
		"orbit":
			_tick_orbit(delta)
		"vortex":
			_tick_vortex(delta)
		"boomerang":
			_tick_boomerang(delta)
	_flash = maxf(0.0, _flash - delta * 4.0)
	queue_redraw()


# ------------------------------------------------------------------ gây sát thương
func _strike(m: Variant) -> void:
	if m == null or not is_instance_valid(m) or m.dead:
		return
	SkillExec.hit(p, m, mult, ctx)
	_status(m)


## Trạng thái của kỹ năng (làm chậm, trói, choáng, mất máu, hất lùi): mỗi kẻ địch tối đa một lần mỗi "status_gap" giây (mặc định 2).
func _status(m: Monster) -> void:
	if m.dead:
		return
	var key: int = m.get_instance_id()
	if _status_at.has(key) and _age < float(_status_at[key]):
		return
	_status_at[key] = _age + maxf(0.1, float(s.get("status_gap", 2.0)))
	SkillExec.apply_status(s, m, global_position, col)


# ------------------------------------------------------------------ trụ / cổ thụ
func _height() -> float:
	return float(LOOK_HEIGHT.get(str(s.get("look", "tree")), 80.0))


func _muzzle() -> Vector2:
	return global_position + Vector2(0.0, -_height() * 0.72)


func _tick_turret(delta: float) -> void:
	_move_darts(delta)
	_cool -= delta
	if _cool > 0.0:
		return
	var list := SkillExec.near_monsters(global_position, float(s.get("radius", 220.0)), maxi(1, int(s.get("max_targets", 3))))
	if list.is_empty():
		_cool = 0.15
		return
	_cool = maxf(0.1, float(s.get("interval", 1.0)))
	_flash = 1.0
	for m in list:
		_fire(m)


func _fire(m: Monster) -> void:
	var shot := str(s.get("shot", "thorn"))
	var a := _muzzle()
	var b := m.center_pos()
	if shot == "beam":  # tia sáng: trúng ngay, không bay
		if not SkillFx.play(sid, "beam", a, b - a, 0.0, null, a.distance_to(b)):
			Game.world.spawn_beam(a, b, col, 3.5, 0.22)
		_strike(m)
		return
	_darts.append({"pos": a, "tgt": m, "last": b, "dir": (b - a).normalized(), "age": 0.0})


func _move_darts(delta: float) -> void:
	var shot := str(s.get("shot", "thorn"))
	var speed := float(s.get("shot_speed", SHOT_SPEED.get(shot, 450.0)))
	var i := _darts.size() - 1
	while i >= 0:
		var dt: Dictionary = _darts[i]
		var tgt: Variant = dt["tgt"]
		if tgt != null and is_instance_valid(tgt) and not tgt.dead:
			dt["last"] = tgt.center_pos()
		var pos: Vector2 = dt["pos"]
		var to: Vector2 = Vector2(dt["last"]) - pos
		var step := speed * delta
		dt["age"] = float(dt["age"]) + delta
		if to.length() <= step + 4.0 or float(dt["age"]) > 3.0:
			_darts.remove_at(i)
			_arrive(dt)
		else:
			dt["dir"] = to.normalized()
			dt["pos"] = pos + to.normalized() * step
		i -= 1


func _arrive(dt: Dictionary) -> void:
	var at: Vector2 = dt["last"]
	var tgt: Variant = dt["tgt"]
	var blast := float(s.get("blast", 0.0))
	if blast > 0.0:  # đạn nổ lan
		var feet := at + Vector2(0.0, 14.0)
		if tgt != null and is_instance_valid(tgt) and not tgt.dead:
			feet = tgt.global_position
		if not SkillFx.play(sid, "area", feet, Vector2.RIGHT, blast * 2.0):
			Game.world.spawn_effect("hit", feet, blast, col, 0.3)
		for m in SkillExec.near_monsters(feet, blast, 99):
			_strike(m)
		return
	if tgt != null and is_instance_valid(tgt) and not tgt.dead:
		if not SkillFx.has(sid, "hit"):
			Game.world.spawn_effect("hit", at, 16.0, col, 0.2)
		_strike(tgt)


# ------------------------------------------------------------------ tinh cầu xoay quanh người
func _orb_pos(i: int, n: int) -> Vector2:
	return p.center_pos() + Vector2.from_angle(_phase + TAU * float(i) / float(n)) * float(s.get("orbit_radius", 70.0))


func _tick_orbit(delta: float) -> void:
	global_position = p.global_position
	_phase += float(s.get("rot_speed", 3.2)) * delta
	var n := maxi(1, int(s.get("count", 3)))
	var hit_r := float(s.get("orb_radius", 22.0))
	var tick := maxf(0.05, float(s.get("tick", 0.5)))
	var orbs: Array = []
	for i in n:
		orbs.append(_orb_pos(i, n))
	for m in Game.get_tree().get_nodes_in_group("monsters"):
		if m.dead:
			continue
		var reach: float = hit_r + float(m.body_size) * 0.6
		var c: Vector2 = m.center_pos()
		for op in orbs:
			if c.distance_to(op) > reach:
				continue
			var key: int = m.get_instance_id()
			if _hit_at.has(key) and _age < float(_hit_at[key]):
				break
			_hit_at[key] = _age + tick
			if not SkillFx.has(sid, "hit"):
				Game.world.spawn_effect("hit", c, 18.0, col, 0.2)
			_strike(m)
			break


# ------------------------------------------------------------------ hố hút
func _tick_vortex(delta: float) -> void:
	var r := float(s.get("radius", 120.0))
	var pull := float(s.get("pull", 90.0))
	var tick := maxf(0.05, float(s.get("tick", 0.5)))
	_cool -= delta
	var strike := _cool <= 0.0
	if strike:
		_cool = tick
	for m in SkillExec.near_monsters(global_position, r, 99):
		if pull > 0.0 and m.global_position.distance_to(global_position) > 8.0:
			m.pull_toward(global_position, pull * delta)
		if strike:
			_strike(m)


# ------------------------------------------------------------------ bumerang
func _tick_boomerang(delta: float) -> void:
	var w := Game.world as World
	var spd := float(s.get("speed", 360.0))
	if _bm_out:
		var np := global_position + dir * spd * delta
		if w.is_solid_at(np) or global_position.distance_to(_bm_start) >= float(s.get("range", 220.0)):
			_bm_out = false
		else:
			global_position = np
	else:
		var to := p.center_pos() - global_position
		if to.length() <= 18.0:
			dismiss()
			return
		global_position += to.normalized() * spd * 1.15 * delta
	var seen: Dictionary = _bm_seen[0 if _bm_out else 1]
	var hit_r := float(s.get("hit_radius", 26.0))
	for m in SkillExec.near_monsters(global_position, hit_r, 99):
		var key: int = m.get_instance_id()
		if seen.has(key):
			continue
		seen[key] = true
		if not SkillFx.has(sid, "hit"):
			Game.world.spawn_effect("hit", m.center_pos(), 18.0, col, 0.2)
		_strike(m)


# ------------------------------------------------------------------ hình ảnh
func _tint() -> Color:
	return Color(_body["color"]) if (not _body.is_empty() and bool(_body["tint"])) else Color.WHITE


func _draw() -> void:
	match mode:
		"turret":
			_draw_turret()
		"orbit":
			_draw_orbit()
		"vortex":
			_draw_vortex()
		"boomerang":
			_draw_boomerang()


func _draw_turret() -> void:
	var h := _height()
	var look := str(s.get("look", "tree"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))  # bóng dưới chân
	draw_circle(Vector2.ZERO, h * 0.3, Color(0.0, 0.0, 0.0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _body.is_empty():
		SkillFx.draw_frame(self, _body, _age, 0.0, false, 0.0, 0.0, _tint())
		_draw_darts()
		return
	var glow := Color(col.r, col.g, col.b, 0.35 + 0.5 * _flash)
	match look:
		"crystal":
			var bob := sin(_age * 3.0) * 3.0
			var cy := -h * 0.55 + bob
			var pts := PackedVector2Array([Vector2(0, cy - h * 0.5), Vector2(h * 0.22, cy), Vector2(0, cy + h * 0.5), Vector2(-h * 0.22, cy)])
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.85))
			draw_colored_polygon(PackedVector2Array([pts[0], pts[1], Vector2(0, cy)]), Color(1, 1, 1, 0.35))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1, 1, 1, 0.9), 1.5)
			draw_circle(Vector2(0, cy), h * 0.34, Color(col.r, col.g, col.b, 0.18 + 0.3 * _flash))
		"totem":
			for i in 3:
				var y0 := -float(i + 1) * h / 3.0
				draw_rect(Rect2(-12.0, y0, 24.0, h / 3.0 - 2.0), Color(0.42, 0.28, 0.16))
				draw_rect(Rect2(-12.0, y0, 24.0, 4.0), Color(col.r, col.g, col.b, 0.9))
			draw_circle(Vector2(-4.5, -h * 0.55), 2.5, glow)
			draw_circle(Vector2(4.5, -h * 0.55), 2.5, glow)
			draw_colored_polygon(PackedVector2Array([Vector2(-14, -h), Vector2(0, -h - 12), Vector2(14, -h)]), Color(col.r, col.g, col.b, 0.9))
		"statue":
			draw_rect(Rect2(-16.0, -12.0, 32.0, 12.0), Color(0.45, 0.45, 0.5))
			draw_rect(Rect2(-9.0, -h * 0.62, 18.0, h * 0.62 - 12.0), Color(0.6, 0.6, 0.66))
			draw_circle(Vector2(0, -h * 0.72), 9.0, Color(0.68, 0.68, 0.74))
			draw_circle(Vector2(-3.5, -h * 0.74), 1.8, glow)
			draw_circle(Vector2(3.5, -h * 0.74), 1.8, glow)
			draw_circle(Vector2(0, -h * 0.55), 6.0, glow)
		_:  # cổ thụ
			draw_colored_polygon(PackedVector2Array([Vector2(-14, 0), Vector2(-8, -h * 0.55), Vector2(8, -h * 0.55), Vector2(14, 0)]), Color(0.36, 0.24, 0.14))
			draw_colored_polygon(PackedVector2Array([Vector2(-14, 0), Vector2(-24, 3), Vector2(-9, -8)]), Color(0.3, 0.2, 0.12))
			draw_colored_polygon(PackedVector2Array([Vector2(14, 0), Vector2(24, 3), Vector2(9, -8)]), Color(0.3, 0.2, 0.12))
			var leaf := Color(0.16, 0.42, 0.18)
			draw_circle(Vector2(-20, -h * 0.66), h * 0.26, leaf.darkened(0.2))
			draw_circle(Vector2(20, -h * 0.66), h * 0.26, leaf.darkened(0.2))
			draw_circle(Vector2(0, -h * 0.84), h * 0.32, leaf)
			draw_circle(Vector2(-8, -h * 0.9), h * 0.18, leaf.lightened(0.15))
			draw_circle(Vector2(0, -h * 0.72), h * 0.12 + 5.0 * _flash, glow)  # lõi phát sáng khi bắn
			draw_circle(Vector2(-4.5, -h * 0.32), 2.2, glow)
			draw_circle(Vector2(4.5, -h * 0.32), 2.2, glow)
	_draw_darts()


func _draw_darts() -> void:
	var shot := str(s.get("shot", "thorn"))
	var fxd := SkillFx.stage(sid, "projectile")
	for dt in _darts:
		var at: Vector2 = Vector2(dt["pos"]) - global_position
		var dv: Vector2 = dt["dir"]
		at = Vector2(at.x / maxf(scale.x, 0.01), at.y / maxf(scale.y, 0.01))  # bù độ co của trụ lúc đang mọc
		if not fxd.is_empty():
			var tint := Color(fxd["color"]) if bool(fxd["tint"]) else Color.WHITE
			SkillFx.draw_frame(self, fxd, float(dt["age"]), dv.angle() if bool(fxd["rotate"]) else 0.0, false, 0.0, 0.0, tint, at)
			continue
		var tail := at - dv * 18.0
		match shot:
			"thorn":
				var side := dv.orthogonal() * 3.0
				draw_colored_polygon(PackedVector2Array([at + dv * 9.0, at + side, tail, at - side]), Color(0.45, 0.85, 0.25))
				draw_line(tail, at + dv * 9.0, Color(0.85, 1.0, 0.6), 1.0)
			"fire":
				for k in 5:
					var f := float(k) / 5.0
					draw_circle(at - dv * f * 20.0, 7.0 * (1.0 - f * 0.7), Color(1.0, 0.5 + 0.3 * f, 0.1, 0.6 * (1.0 - f)))
				draw_circle(at, 6.0, Color(1.0, 0.85, 0.35))
			"ice":
				var sd := dv.orthogonal() * 3.5
				draw_colored_polygon(PackedVector2Array([at + dv * 10.0, at + sd, at - dv * 8.0, at - sd]), Color(0.7, 0.92, 1.0))
			"arrow":
				draw_line(tail, at, Color(0.9, 0.85, 0.7), 2.0)
				draw_colored_polygon(PackedVector2Array([at + dv * 5.0, at + dv.orthogonal() * 3.0 - dv * 3.0, at - dv.orthogonal() * 3.0 - dv * 3.0]), Color(0.9, 0.9, 0.95))
			_:  # bolt
				draw_line(tail, at, Color(col.r, col.g, col.b, 0.5), 5.0)
				draw_circle(at, 5.5, Color(col.r, col.g, col.b, 0.95))
				draw_circle(at, 2.5, Color(1, 1, 1))


func _draw_orbit() -> void:
	var n := maxi(1, int(s.get("count", 3)))
	var rr := float(s.get("orb_radius", 22.0))
	for i in n:
		var at := _orb_pos(i, n) - global_position
		for k in 6:  # vệt đuôi
			var f := float(k) / 6.0
			var tp := p.center_pos() - global_position + Vector2.from_angle(_phase - 0.14 * float(k) + TAU * float(i) / float(n)) * float(s.get("orbit_radius", 70.0))
			if _body.is_empty():
				draw_circle(tp, rr * 0.7 * (1.0 - f), Color(col.r, col.g, col.b, 0.3 * (1.0 - f)))
		if not _body.is_empty():
			SkillFx.draw_frame(self, _body, _age + float(i) * 0.07, _age * 8.0 if bool(_body["rotate"]) else 0.0, false, 0.0, 0.0, _tint(), at)
		else:
			draw_circle(at, rr, Color(col.r, col.g, col.b, 0.35))
			draw_circle(at, rr * 0.62, Color(col.r, col.g, col.b, 0.95))
			draw_circle(at, rr * 0.28, Color(1, 1, 1, 0.95))


func _draw_vortex() -> void:
	var r := float(s.get("radius", 120.0))
	var fade := clampf((life - _age) / 0.5, 0.0, 1.0)
	if not _body.is_empty():
		SkillFx.draw_frame(self, _body, _age, 0.0, false, r * 2.0, 0.0, _tint())
		return
	draw_circle(Vector2.ZERO, r, Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.22 * fade))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(col.r, col.g, col.b, 0.6 * fade), 2.5)
	for arm in 3:
		var pts := PackedVector2Array()
		for k in 21:
			var f := float(k) / 20.0
			pts.append(Vector2.from_angle(-_age * 2.6 + f * 3.4 + TAU * float(arm) / 3.0) * r * f)
		draw_polyline(pts, Color(col.r, col.g, col.b, 0.75 * fade), 3.0)
	draw_circle(Vector2.ZERO, r * 0.1, Color(0, 0, 0, 0.6 * fade))


func _draw_boomerang() -> void:
	if not _body.is_empty():
		SkillFx.draw_frame(self, _body, _age, _age * 16.0 if bool(_body["rotate"]) else 0.0, false, 0.0, 0.0, _tint())
		return
	var r := float(s.get("hit_radius", 26.0))
	draw_set_transform(Vector2.ZERO, _age * 16.0, Vector2.ONE)
	for k in 3:
		var a := TAU * float(k) / 3.0
		var tip := Vector2.from_angle(a) * r
		var side := Vector2.from_angle(a + 1.9) * r * 0.55
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, tip, tip * 0.7 + side]), Color(col.r, col.g, col.b, 0.95))
		draw_line(Vector2.ZERO, tip, Color(1, 1, 1, 0.9), 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(Vector2.ZERO, r * 0.22, Color(1, 1, 1, 0.9))
