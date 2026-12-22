class_name MonsterSkills
extends Node
## Bộ kỹ năng của Boss và quái Tinh Anh (định nghĩa trong data/monster_skills.json).
##
## Mỗi kỹ năng đi qua các pha:
##   "windup"  đứng yên, hiện vùng cảnh báo đỏ trên đất (người chơi có thời gian né)
##   ra đòn    gây sát thương những gì còn nằm trong vùng
##   "recover" đứng thở một chút (cửa sổ để người chơi phản công)
## Riêng "charge" có thêm pha "dash": lao thẳng theo đường đã báo trước.
##
## Hoạt ảnh (đều tuỳ chọn, thiếu thì dùng hình vẽ bằng code như cũ):
##  - Thân quái: gồng chiêu dùng sheet <sprite>_<id>_cast rồi _cast, ra đòn dùng <sprite>_<id> rồi _attack, lao tới dùng _<id>_dash / _dash (xem Assets.draw_entity)
##  - Hiệu ứng chiêu: assets/effects/monster_skills/<id chiêu>/{cast, warn, warn_line, area, projectile, beam, hit}.png (xem SkillFx)
##
## Loại kỹ năng (kind): aoe_self, aoe_target, charge, projectile, summon, buff.
## Monster gọi tick() mỗi khung hình, try_start() khi đang đuổi người chơi,
## và step() khi busy() là true.

const DEFAULT_COLOR := Color(1.0, 0.35, 0.25)
const NS := "monster_skills"  ## không gian tên hoạt ảnh (assets/effects/monster_skills/<id chiêu>/<giai đoạn>.png), xem SkillFx

var m: Monster = null
var cast_name: String = ""  ## tên kỹ năng đang tung (HUD hiện cho Boss), "" khi không tung

var _ids: Array = []
var _cd: Dictionary = {}  ## id kỹ năng -> giây hồi chiêu còn lại
var _gap: float = 2.0  ## khoảng nghỉ chung giữa hai kỹ năng liên tiếp
var _phase: String = ""  ## "", "windup", "dash", "recover"
var _id: String = ""
var _s: Dictionary = {}
var _t: float = 0.0
var _dir: Vector2 = Vector2.RIGHT
var _spots: Array = []  ## các điểm nổ của aoe_target
var _dash_left: float = 0.0
var _dash_t: float = 0.0
var _dash_hit: bool = false
var _teles: Array = []


func setup(monster: Monster, skill_ids: Array) -> void:
	m = monster
	for raw in skill_ids:
		var id := str(raw)
		if DB.monster_skills.has(id):
			_ids.append(id)
			_cd[id] = randf_range(0.0, 2.0)
		else:
			push_warning("Kỹ năng quái không tồn tại: " + id)
	_gap = randf_range(1.0, 2.5)


func busy() -> bool:
	return _phase != ""


func tick(delta: float) -> void:
	_gap = maxf(0.0, _gap - delta)
	for id in _cd.keys():
		_cd[id] = maxf(0.0, float(_cd[id]) - delta)


## Gọi khi đang đuổi người chơi: nếu có kỹ năng dùng được thì bắt đầu tung và trả về true.
func try_start(target: Actor, dist: float) -> bool:
	if _phase != "" or _gap > 0.0 or _ids.is_empty():
		return false
	var ratio := m.hp_ratio()
	var pool: Array = []
	for id in _ids:
		var s: Dictionary = DB.monster_skills[id]
		if float(_cd.get(id, 0.0)) > 0.0:
			continue
		if ratio > float(s.get("hp_below", 1.01)):
			continue
		if dist > float(s.get("cast_range", 90.0)) or dist < float(s.get("min_range", 0.0)):
			continue
		if str(s.get("kind", "")) == "summon" and _count_summons() >= int(s.get("max_alive", 4)):
			continue
		for i in maxi(1, int(s.get("weight", 1))):
			pool.append(id)
	if pool.is_empty():
		return false
	_begin(str(pool.pick_random()), target)
	return true


## Hủy kỹ năng đang tung (quái bỏ cuộc quay về, hoặc chết).
func cancel() -> void:
	_clear_teles()
	_spots.clear()
	m.clear_anim()
	_phase = ""
	_id = ""
	cast_name = ""
	_gap = 1.5


## Chạy khi busy(). Trả về vận tốc mà quái phải di chuyển trong khung hình này (đứng yên = ZERO).
func step(delta: float) -> Vector2:
	match _phase:
		"windup":
			_t -= delta
			if _t <= 0.0:
				_begin_release()
		"strike":  # hoạt ảnh ra đòn đã chạy, chờ tới khung "hit_frame" mới thật sự gây sát thương
			_t -= delta
			if _t <= 0.0:
				_resolve()
		"dash":
			return _dash(delta)
		"recover":
			_t -= delta
			if _t <= 0.0:
				_finish()
	return Vector2.ZERO


# ------------------------------------------------------------------ bắt đầu: hiện vùng cảnh báo
func _begin(id: String, target: Actor) -> void:
	_id = id
	_s = DB.monster_skills[id]
	_phase = "windup"
	_t = float(_s.get("windup", 0.8))
	cast_name = str(_s.get("name", id))
	var col := _color()
	var to_t := target.global_position - m.global_position
	_dir = to_t.normalized() if to_t.length() > 1.0 else m.face_vec
	m.set_facing_from(_dir)
	var world := Game.world
	world.spawn_text(m.center_pos() + Vector2(0, -28), cast_name, col, 14)
	m.play_anim([_id + "_cast", "cast"], true)  # gồng chiêu: giữ khung cuối cho tới khi ra đòn
	SkillFx.play(_id, "cast", m.center_pos(), _dir, 0.0, m, 0.0, NS)
	match str(_s.get("kind", "")):
		"aoe_self":
			_add_circle(m.global_position, float(_s.get("radius", 60.0)), col)
		"aoe_target":
			_spots.clear()
			var count := maxi(1, int(_s.get("count", 1)))
			var spread := float(_s.get("spread", 0.0))
			for i in count:
				var spot := target.global_position  # điểm đầu nhắm đúng chỗ người chơi đang đứng
				if i > 0:
					spot += Vector2.from_angle(randf() * TAU) * randf_range(0.3, 1.0) * spread
				_spots.append(spot)
				_add_circle(spot, float(_s.get("radius", 48.0)), col)
		"charge":
			_add_line(m.global_position, _dir, float(_s.get("length", 180.0)), float(_s.get("width", 36.0)), col)
		_:
			if not SkillFx.has(_id, "cast", NS):
				world.spawn_effect("ring", m.center_pos(), 22.0, col, maxf(0.1, _t))  # chỉ báo hiệu bằng vòng sáng


func _add_circle(pos: Vector2, radius: float, col: Color) -> void:
	var t := Telegraph.new()
	Game.world.add_telegraph(t)
	t.setup_circle(pos, radius, col, _t)
	if SkillFx.play(_id, "warn", pos, Vector2.RIGHT, radius * 2.0, null, 0.0, NS, _t):  # có sprite cảnh báo: vùng đỏ giảm còn viền (hoặc ẩn)
		t.zone = str(SkillFx.stage(_id, "warn", NS)["zone"])
	_teles.append(t)


func _add_line(pos: Vector2, dir: Vector2, length: float, width: float, col: Color) -> void:
	var t := Telegraph.new()
	Game.world.add_telegraph(t)
	t.setup_line(pos, dir, length, width, col, _t)
	if SkillFx.play(_id, "warn_line", pos, dir, width, null, length, NS, _t):
		t.zone = str(SkillFx.stage(_id, "warn_line", NS)["zone"])
	_teles.append(t)


# ------------------------------------------------------------------ ra đòn
## Hết gồng chiêu: phát hoạt ảnh ra đòn của thân quái. Hoạt ảnh có "hit_frame" thì chờ tới khung đó mới thật sự gây sát thương (pha "strike").
func _begin_release() -> void:
	var kind := str(_s.get("kind", ""))
	if kind in ["aoe_self", "aoe_target", "projectile"]:
		m.play_anim([_id, "attack"])
	elif kind != "charge":
		m.play_anim([_id])  # triệu hồi / buff: chỉ dùng sheet riêng của chiêu nếu có, không thì giữ dáng gồng
	if kind != "charge" and m.anim_hit_time > 0.0:
		_phase = "strike"
		_t = m.anim_hit_time
		return
	_resolve()


func _resolve() -> void:
	_clear_teles()
	var world := Game.world
	var col := _color()
	match str(_s.get("kind", "")):
		"aoe_self":
			var r := float(_s.get("radius", 60.0))
			if not SkillFx.play(_id, "area", m.global_position, Vector2.RIGHT, r * 2.0, null, 0.0, NS):
				world.spawn_effect("ring", m.global_position, r, col, 0.4)
			_hit_circle(m.global_position, r)
		"aoe_target":
			var r2 := float(_s.get("radius", 48.0))
			for spot in _spots:
				if not SkillFx.play(_id, "area", spot, Vector2.RIGHT, r2 * 2.0, null, 0.0, NS):
					world.spawn_effect("ring", spot, r2, col, 0.4)
				_hit_circle(spot, r2)
			_spots.clear()
		"charge":
			_phase = "dash"
			_dash_left = float(_s.get("length", 180.0))
			_dash_t = 0.0
			_dash_hit = false
			m.play_anim([_id + "_dash", "dash", _id, "attack"], true)  # lao tới: giữ / lặp hoạt ảnh cho tới hết pha dash
			SkillFx.play(_id, "beam", m.center_pos(), _dir, float(_s.get("width", 36.0)), null, float(_s.get("length", 180.0)), NS)
			return
		"projectile":
			_fire()
		"summon":
			world.summon_minions(m, str(_s.get("monster", "")), int(_s.get("count", 2)))
			if not SkillFx.play(_id, "area", m.global_position, Vector2.RIGHT, 100.0, null, 0.0, NS):
				world.spawn_effect("ring", m.global_position, 50.0, col, 0.5)
		"buff":
			m.apply_buff(str(_s.get("stat", "atk")), float(_s.get("amount", 0.3)), float(_s.get("duration", 8.0)))
			if not SkillFx.play(_id, "area", m.global_position, Vector2.RIGHT, 80.0, null, 0.0, NS):
				world.spawn_effect("ring", m.global_position, 40.0, col, 0.5)
	_enter_recover()


func _dash(delta: float) -> Vector2:
	var spd := float(_s.get("dash_speed", 380.0))
	_dash_t += delta
	_dash_left -= spd * delta
	var p := Game.player
	if not _dash_hit and p != null and is_instance_valid(p) and not p.dead:
		if p.global_position.distance_to(m.global_position) <= float(_s.get("width", 36.0)) * 0.5 + 10.0:
			_dash_hit = true
			_hurt(p, float(_s.get("damage_mult", 1.5)))
			if not SkillFx.has(_id, "hit", NS):  # có hoạt ảnh "hit" của chiêu thì _hurt đã phát
				Game.world.spawn_effect("hit", p.center_pos(), 20.0, _color(), 0.3)
	var blocked := _dash_t > 0.06 and m.get_slide_collision_count() > 0  # đụng tường thì dừng
	if _dash_left <= 0.0 or blocked:
		_enter_recover()
		return Vector2.ZERO
	return _dir * spd


func _fire() -> void:
	var from := m.center_pos()
	var base := _dir
	var p := Game.player
	if p != null and is_instance_valid(p):
		var aim := p.center_pos() - from
		if aim.length() > 1.0:
			base = aim.normalized()  # nhắm lại vào vị trí người chơi lúc bắn
	m.set_facing_from(base)
	var count := maxi(1, int(_s.get("count", 1)))
	var ring := str(_s.get("pattern", "fan")) == "ring"
	var spread := deg_to_rad(float(_s.get("spread_deg", 0.0)))
	var offset := randf() * TAU
	var col := _color()
	for i in count:
		var d := base
		if ring:
			d = Vector2.from_angle(offset + TAU * float(i) / float(count))
		elif count > 1:
			d = base.rotated(lerpf(-spread, spread, float(i) / float(count - 1)))
		var shot := EnemyProjectile.new()
		Game.world.add_projectile(shot)
		shot.source = m
		shot.set_fx(SkillFx.stage(_id, "projectile", NS), _id, NS)
		shot.setup(from, d, float(_s.get("speed", 200.0)), float(_s.get("range", 260.0)), m.get_attack(),
			float(_s.get("damage_mult", 1.0)), col, float(_s.get("radius", 7.0)),
			float(_s.get("slow", 0.0)), float(_s.get("slow_duration", 2.0)))


func _hit_circle(center: Vector2, radius: float) -> void:
	var p := Game.player
	if p == null or not is_instance_valid(p) or p.dead:
		return
	if p.global_position.distance_to(center) > radius + 6.0:
		return
	_hurt(p, float(_s.get("damage_mult", 1.5)))


func _hurt(p: Actor, mult: float) -> void:
	var res := Game.calc_damage(m.get_attack(), p.get_defense(), mult, false)
	p.take_damage(int(res["amount"]), false, m)
	SkillFx.play(_id, "hit", p.center_pos(), p.center_pos() - m.center_pos(), 0.0, null, 0.0, NS)  # hoạt ảnh "hit" lên người chơi (nếu có)
	if _s.has("slow"):
		p.apply_slow(float(_s["slow"]), float(_s.get("slow_duration", 2.0)))


# ------------------------------------------------------------------ kết thúc
func _enter_recover() -> void:
	_phase = "recover"
	_t = float(_s.get("recover", 0.5))
	cast_name = ""
	m.release_anim()  # thôi giữ dáng gồng / lao tới: hoạt ảnh chạy nốt rồi về dáng đứng


func _finish() -> void:
	_cd[_id] = float(_s.get("cooldown", 8.0))
	var g: Array = m.def.get("skill_gap", [2.5, 4.5])
	_gap = randf_range(float(g[0]), float(g[1])) * m.gap_scale()
	_phase = ""
	_id = ""
	cast_name = ""
	m.release_anim()  # hoạt ảnh ra đòn còn dang dở thì cho chạy nốt


# ------------------------------------------------------------------ tiện ích
func _color() -> Color:
	return Color.from_string(str(_s.get("color", "")), DEFAULT_COLOR)


func _clear_teles() -> void:
	for t in _teles:
		if is_instance_valid(t):
			t.queue_free()
	_teles.clear()


func _count_summons() -> int:
	var n := 0
	for s in get_tree().get_nodes_in_group("summons"):
		if is_instance_valid(s) and s.get("summoner") == m and not s.dead:
			n += 1
	return n
