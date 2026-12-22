class_name SkillExec
extends Node
## Thực thi kỹ năng tấn công của người chơi (data/skills.json). Mỗi lần tung là một node tạm thêm vào thế giới,
## chạy các bước theo thời gian (nhịp đánh, lướt...) rồi tự xoá. Player._cast gọi SkillExec.start().
##
## Loại kỹ năng (kind):
##   target_hit  chém một mục tiêu trong tầm "range".
##   projectile  bắn đạn ("count", "spread_deg", "pierce", "speed", "range").
##   aoe_self / aoe_target  nổ vùng "radius" quanh người / quanh mục tiêu; "delay" = thời gian rơi trước khi nổ.
##   beam        tia thẳng dài "length", dày "width", trúng mọi kẻ địch trên đường.
##   dash        lướt xuyên qua mục tiêu ("range", "overshoot", "dash_time"), chém kẻ địch trên đường lướt.
##   chain_dash  lướt xuyên qua từng kẻ địch trong "radius" (tối đa "max_targets"), chém mỗi tên một nhát.
##   area        vùng "radius" (center: "self" | "target"), đánh "ticks" nhịp cách nhau "interval" giây,
##               mỗi nhịp trúng tối đa "max_targets" kẻ địch gần nhất; "fx" chọn hình ảnh.
##               Có thể kèm "slow", "root_dur" (trói), "dot_pct" + "dot_dur" (mất % HP tối đa mỗi giây).
##   volley      bắn từng mũi tên vào từng kẻ địch trong "radius", mỗi "interval" giây một mũi.
## Các loại nâng cao (xem README, mục "Kỹ năng nâng cao"):
##   spike_line         phóng một đường thẳng "length", gai nhọn ("spikes" cái, bán kính "spike_radius") trồi lên lần lượt cách nhau "interval" giây sau "delay" giây cảnh báo.
##   lightning_strike   sét giáng xuống tối đa "max_targets" kẻ địch gần nhất trong "radius", "bolts" tia mỗi tên, sau "delay" giây cảnh báo.
##   chain_lightning    sét nảy từ mục tiêu sang kẻ địch gần đó "jumps" lần trong "jump_range", sát thương nhân "decay" sau mỗi lần nảy.
##   turret             gọi trụ / cổ thụ ("look") đứng yên "duration" giây, bắn "shot" vào kẻ địch gần nhất mỗi "interval" giây (SkillObject).
##   meteor             thiên thạch khổng lồ "radius" giáng xuống mục tiêu sau "delay" giây; "count" quả rải trong "spread".
##   shockwave          vòng sóng lan từ người ra "radius" với "speed", "rings" vòng cách nhau "interval" giây.
##   cone               chém quạt tầm "range", góc "angle" độ, "hits" nhát cách nhau "interval" giây.
##   orbit              "count" tinh cầu xoay quanh người "duration" giây, chạm kẻ địch là gây sát thương (SkillObject).
##   vortex             hố hút bán kính "radius" kéo kẻ địch về tâm trong "duration" giây (SkillObject).
##   boomerang          ném lưỡi bay ra "range" rồi quay về, trúng mỗi kẻ địch một lần lúc đi, một lần lúc về (SkillObject).
##   leap               nhảy bổ tới mục tiêu trong "range" rồi nổ vùng "radius" chỗ tiếp đất.
## Trạng thái dùng được cho MỌI loại tấn công: "slow" + "slow_duration", "root_dur" (trói), "stun_dur" (choáng), "paralyze_dur" (tê liệt: giảm phòng thủ + tốc độ, 50% trượt đòn; chỉnh thêm bằng "paralyze_def", "paralyze_speed", "paralyze_miss"), "dot_pct" + "dot_dur" (mất % HP/giây), "knockback" (hất lùi, px).
## "damage_mult" là hệ số sát thương MỖI lần trúng; cấp kỹ năng nhân thêm (PlayerData.skill_damage_mult).
##
## Hiệu ứng đặc biệt cấp 10 ("special" trong skills.json) được áp trong hit(); các khoá hỗ trợ:
##   lifesteal / manaleech (tỉ lệ sát thương -> hồi HP / MP), force_crit, crit_add, crit_dmg_add,
##   weaken_chance + weaken_pct + weaken_dur, dot_chance + dot_pct + dot_dur,
##   freeze_chance + freeze_dur (+ chill_pct + chill_dur), kill_normal / kill_elite / kill_boss,
##   mark_delay + mark_mult + mark_force_crit + mark_crit_dmg_add.
## Các hiệu ứng theo xác suất được tung MỘT lần cho mỗi kẻ địch trong mỗi lần dùng kỹ năng, lần trúng đầu tiên.

var p: Player = null
var sid: String = ""
var s: Dictionary = {}
var kind: String = ""
var mult: float = 1.0
var col: Color = Color.WHITE
var ctx: Dictionary = {}
var _target: Monster = null
var _center: Vector2 = Vector2.ZERO
var _list: Array = []
var _status_done: Dictionary = {}  ## id quái -> true: đã gây trạng thái của chính kỹ năng (trói, mất máu...)
var _hit_ids: Dictionary = {}  ## id quái -> true: đã trúng (kỹ năng "mỗi kẻ địch một lần", ví dụ đường gai)
var _pending: int = 0  ## số việc hẹn giờ chưa xong (xem _later); kỹ năng chỉ tự xoá khi hết việc

const STATUS_KEYS := ["slow", "root_dur", "stun_dur", "paralyze_dur", "dot_pct", "poison_def_pct", "knockback"]


# ------------------------------------------------------------------ vào / ra
## Bắt đầu tung kỹ năng. Trả về false nếu chưa đủ điều kiện (không có mục tiêu...), khi đó không tốn MP / hồi chiêu.
static func start(player: Player, skill_id: String) -> bool:
	var ex := SkillExec.new()
	if not ex._prepare(player, skill_id):
		ex.free()
		return false
	Game.world.add_child(ex)
	ex._run()
	return true


## Ngữ cảnh một lần tung kỹ năng: hiệu ứng đặc biệt đang có hiệu lực (khi đủ cấp) và các mục tiêu đã tung hiệu ứng.
static func make_ctx(skill_id: String) -> Dictionary:
	var sk: Dictionary = DB.skills.get(skill_id, {})
	var sp: Dictionary = {}
	if Game.pd.special_active(skill_id):
		sp = sk.get("special", {})
	return {"sid": skill_id, "special": sp, "rolled": {}, "color": str(sk.get("color", "#ffffff"))}


## Gây trạng thái của kỹ năng lên một kẻ địch: làm chậm, trói, choáng, mất máu, hất lùi (hướng đẩy: từ "from" ra xa).
## Dùng chung cho mọi loại kỹ năng tấn công và cho vật thể (SkillObject).
static func apply_status(d: Dictionary, m: Monster, from: Vector2, tint: Color) -> void:
	if m == null or not is_instance_valid(m) or m.dead:
		return
	if d.has("slow"):
		m.apply_slow(float(d["slow"]), float(d.get("slow_duration", 2.0)))
	if d.has("root_dur"):
		m.apply_root(float(d["root_dur"]))
	if d.has("stun_dur"):
		m.apply_stun(float(d["stun_dur"]))
	if d.has("paralyze_dur"):
		m.apply_paralyze(float(d["paralyze_dur"]), float(d.get("paralyze_def", 0.5)), float(d.get("paralyze_speed", 0.5)), float(d.get("paralyze_miss", 0.5)))
	if d.has("dot_pct"):
		m.apply_dot(float(d["dot_pct"]), float(d.get("dot_dur", 5.0)), tint)
	# Trúng độc: mất HP bằng 100% giáp của người tung mỗi giây.
	if d.has("poison_def_pct"):
		var poison_per_sec := float(d["poison_def_pct"]) * float(Game.pd.defense())
		m.apply_flat_dot(poison_per_sec, float(d.get("poison_dur", 5.0)), Color(0.55, 0.95, 0.45), "poison", "Trúng độc")
	if d.has("knockback"):
		m.knock_back(m.global_position - from, float(d["knockback"]))


## Quái còn sống trong bán kính r quanh c (tính từ chân), gần nhất trước, tối đa max_n con.
static func near_monsters(c: Vector2, r: float, max_n: int) -> Array:
	var out: Array = []
	for m in Game.get_tree().get_nodes_in_group("monsters"):
		if not m.dead and m.global_position.distance_to(c) <= r + m.body_size:
			out.append(m)
	out.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_to(c) < b.global_position.distance_to(c))
	return out.slice(0, max_n)


# ------------------------------------------------------------------ đánh một mục tiêu bằng kỹ năng
## Gây sát thương kỹ năng lên một mục tiêu kèm hiệu ứng đặc biệt cấp 10. Trả về sát thương đã gây.
static func hit(player: Player, m: Monster, dmg_mult: float, cx: Dictionary) -> int:
	if player == null or m == null or not is_instance_valid(m) or m.dead:
		return 0
	var sp: Dictionary = cx.get("special", {})
	var opts: Dictionary = {}
	if bool(sp.get("force_crit", false)):
		opts["force_crit"] = true
	if sp.has("crit_add"):
		opts["crit_add"] = float(sp["crit_add"])
	if sp.has("crit_dmg_add"):
		opts["crit_dmg_add"] = float(sp["crit_dmg_add"])
	var dmg := player.deal_damage_to(m, dmg_mult, true, opts)
	if dmg > 0:
		SkillFx.play(str(cx.get("sid", "")), "hit", m.center_pos(), m.center_pos() - player.center_pos())  # hoạt ảnh "hit" của kỹ năng (nếu có)
	if dmg <= 0 or sp.is_empty():
		return dmg
	if sp.has("lifesteal"):
		var hp_gain := maxi(1, int(round(float(dmg) * float(sp["lifesteal"]))))
		Game.pd.heal(hp_gain, 0)
		Game.world.spawn_text(player.center_pos() + Vector2(randf_range(-8.0, 8.0), -22.0), "+%d" % hp_gain, Color(0.5, 1.0, 0.5), 12)
	if sp.has("manaleech"):
		var mp_gain := maxi(1, int(round(float(dmg) * float(sp["manaleech"]))))
		Game.pd.heal(0, mp_gain)
		Game.world.spawn_text(player.center_pos() + Vector2(randf_range(-8.0, 8.0), -22.0), "+%d MP" % mp_gain, Color(0.55, 0.75, 1.0), 12)
	var rolled: Dictionary = cx["rolled"]
	var key: int = m.get_instance_id()
	if not rolled.has(key):
		rolled[key] = true
		_first_hit(player, m, sp, Color.from_string(str(cx.get("color", "#ffffff")), Color.WHITE))
	return dmg


## Các hiệu ứng theo xác suất / đánh dấu, tung lần trúng đầu tiên lên mỗi kẻ địch.
static func _first_hit(player: Player, m: Monster, sp: Dictionary, tint: Color) -> void:
	if m.dead:
		return
	var kill_chance := float(sp.get("kill_" + m.rank, 0.0))
	if kill_chance > 0.0 and not m.is_dummy and randf() < kill_chance:
		Game.world.spawn_text(m.center_pos() + Vector2(0, -30), "ĐỘT TỬ!", Color(0.85, 0.45, 1.0), 18)
		m.take_damage(m.hp, false, player)
		return
	if sp.has("weaken_chance") and randf() < float(sp["weaken_chance"]):
		m.apply_weaken(float(sp.get("weaken_pct", 0.5)), float(sp.get("weaken_dur", 6.0)))
	# Cháy: mất HP bằng 10% HP tối đa của người tung mỗi giây (kèm giảm sát thương nếu có weaken_pct).
	if sp.has("burn_chance") and randf() < float(sp["burn_chance"]):
		var burn_per_sec := float(sp.get("burn_hp_pct", 0.10)) * float(Game.pd.max_hp())
		m.apply_flat_dot(burn_per_sec, float(sp.get("burn_dur", 6.0)), Color(1.0, 0.55, 0.2), "burn", "Cháy")
		if sp.has("weaken_pct"):
			m.apply_weaken(float(sp["weaken_pct"]), float(sp.get("weaken_dur", 6.0)))
	if sp.has("dot_chance") and randf() < float(sp["dot_chance"]):
		m.apply_dot(float(sp.get("dot_pct", 1.0)), float(sp.get("dot_dur", 5.0)), tint)
	if sp.has("freeze_chance") and randf() < float(sp["freeze_chance"]):
		m.apply_freeze(float(sp.get("freeze_dur", 1.5)))
		# Bỏng lạnh: mất HP bằng 100% MP tối đa của người tung mỗi giây (đi kèm lần đóng băng).
		if sp.has("chill_mp_pct"):
			var chill_per_sec := float(sp["chill_mp_pct"]) * float(Game.pd.max_mp())
			m.apply_flat_dot(chill_per_sec, float(sp.get("chill_dur", 5.0)), Color(0.6, 0.9, 1.0), "chill", "Bỏng lạnh")
	# Trúng độc: mất HP bằng 100% giáp của người tung mỗi giây.
	if sp.has("poison_def_pct"):
		var poison_per_sec := float(sp["poison_def_pct"]) * float(Game.pd.defense())
		m.apply_flat_dot(poison_per_sec, float(sp.get("poison_dur", 5.0)), Color(0.55, 0.95, 0.45), "poison", "Trúng độc")
	if sp.has("mark_delay"):
		_mark(player, m, sp)


## Đánh dấu một kẻ địch: sau "mark_delay" giây bung gai gây sát thương lớn (chắc chắn chí mạng nếu cấu hình).
static func _mark(player: Player, m: Monster, sp: Dictionary) -> void:
	var delay := float(sp.get("mark_delay", 2.0))
	Game.world.spawn_text(m.center_pos() + Vector2(0, -26), "Dấu gai", Color(0.5, 1.0, 0.5), 12)
	m.apply_mark(delay)  # hiện ấn ký trên đầu quái, hết giờ bung gai nhọn (StatusFx "mark" / "burst")
	await Game.get_tree().create_timer(delay).timeout
	if player == null or not is_instance_valid(player) or player.dead or Game.world == null:
		return
	if m == null or not is_instance_valid(m) or m.dead:
		return
	var opts := {"force_crit": bool(sp.get("mark_force_crit", false)), "crit_dmg_add": float(sp.get("mark_crit_dmg_add", 0.0))}
	player.deal_damage_to(m, float(sp.get("mark_mult", 3.0)), true, opts)
	Game.world.spawn_effect("ring", m.global_position, 34.0, Color(0.4, 0.9, 0.3), 0.4)
	Game.world.spawn_effect("hit", m.center_pos(), 34.0, Color(0.5, 1.0, 0.4), 0.4)


# ------------------------------------------------------------------ chuẩn bị (kiểm tra điều kiện, chọn mục tiêu)
func _prepare(player: Player, skill_id: String) -> bool:
	p = player
	sid = skill_id
	s = DB.skills.get(sid, {})
	kind = str(s.get("kind", ""))
	mult = Game.pd.skill_damage_mult(sid)
	col = Color.from_string(str(s.get("color", "#ffffff")), Color.WHITE)
	ctx = make_ctx(sid)
	match kind:
		"target_hit":
			return _need_target(float(s.get("range", 55.0)))
		"aoe_self":
			_center = p.global_position
			return true
		"aoe_target":
			if not _need_target(float(s.get("range", 180.0))):
				return false
			_center = _target.global_position
			return true
		"projectile":
			_target = p.skill_target(float(s.get("range", 180.0)) + 40.0)  # không có mục tiêu thì bắn theo hướng đang nhìn
			return true
		"beam":
			return _need_target(float(s.get("length", 260.0)))
		"dash":
			return _need_target(float(s.get("range", 160.0)))
		"chain_dash", "volley":
			_list = _near(p.global_position, float(s.get("radius", 200.0)), int(s.get("max_targets", 8)))
			if _list.is_empty():
				return _fail("Không có kẻ địch trong tầm")
			return true
		"area":
			if str(s.get("center", "target")) == "self":
				if _near(p.global_position, float(s.get("radius", 100.0)), 1).is_empty():
					return _fail("Không có kẻ địch trong tầm")
				return true
			if not _need_target(float(s.get("range", 200.0))):
				return false
			_center = _target.global_position
			return true
		"spike_line":
			_target = p.skill_target(float(s.get("length", 260.0)))  # không có mục tiêu thì phóng theo hướng đang nhìn
			return true
		"lightning_strike":
			_list = _near(p.global_position, float(s.get("radius", 220.0)), int(s.get("max_targets", 4)))
			if _list.is_empty():
				return _fail("Không có kẻ địch trong tầm")
			return true
		"chain_lightning":
			return _need_target(float(s.get("range", 220.0)))
		"cone":
			return _need_target(float(s.get("range", 120.0)))
		"leap":
			return _need_target(float(s.get("range", 200.0)))
		"meteor":
			if not _need_target(float(s.get("range", 220.0))):
				return false
			_center = _target.global_position
			return true
		"turret", "vortex":
			return _prepare_place()
		"shockwave":
			if _near(p.global_position, float(s.get("radius", 200.0)), 1).is_empty():
				return _fail("Không có kẻ địch trong tầm")
			return true
		"orbit":
			return true
		"boomerang":
			_target = p.skill_target(float(s.get("range", 220.0)) + 40.0)  # không có mục tiêu thì ném theo hướng đang nhìn
			return true
	return _fail("Kỹ năng '%s' có loại chưa hỗ trợ: %s" % [sid, kind])


## Chỗ đặt trụ / hố hút: "place" = self (chân người), front (trước mặt "distance" px, mặc định), target (chỗ mục tiêu trong "range").
func _prepare_place() -> bool:
	match str(s.get("place", "front")):
		"self":
			_center = p.global_position
		"target":
			if not _need_target(float(s.get("range", 200.0))):
				return false
			_center = _target.global_position
		_:
			_center = p.global_position + p.face_vec.normalized() * float(s.get("distance", 70.0))
			var w := Game.world as World
			if w != null and w.is_solid_at(_center):
				_center = p.global_position
	return true


func _need_target(reach: float) -> bool:
	_target = p.skill_target(reach)
	if _target == null:
		return _fail("Không có mục tiêu trong tầm")
	return true


func _fail(text: String) -> bool:
	Game.msg(text, Color(1.0, 0.8, 0.6))
	return false


# ------------------------------------------------------------------ chạy
func _run() -> void:
	var face := p.face_vec
	if _target != null and is_instance_valid(_target):
		face = _target.center_pos() - p.center_pos()
	SkillFx.play(sid, "cast", p.center_pos(), face, 0.0, p)  # hoạt ảnh quanh người lúc tung (nếu có)
	match kind:
		"target_hit":
			_run_target_hit()
		"aoe_self", "aoe_target":
			await _run_aoe()
		"projectile":
			_run_projectile()
		"beam":
			_run_beam()
		"dash":
			await _run_dash()
		"chain_dash":
			await _run_chain()
		"area":
			await _run_area()
		"volley":
			await _run_volley()
		"spike_line":
			await _run_spike_line()
		"lightning_strike":
			await _run_lightning()
		"chain_lightning":
			await _run_chain_lightning()
		"cone":
			await _run_cone()
		"leap":
			await _run_leap()
		"meteor":
			await _run_meteor()
		"shockwave":
			await _run_shockwave()
		"turret":
			_run_turret()
		"vortex":
			_run_vortex()
		"orbit":
			_run_orbit()
		"boomerang":
			_run_boomerang()
	await _drain()
	queue_free()


func _alive() -> bool:
	return is_inside_tree() and p != null and is_instance_valid(p) and not p.dead and Game.world != null


## Chờ t giây; trả về false nếu trong lúc chờ người chơi chết / rời bản đồ (khi đó dừng kỹ năng).
func _wait(t: float) -> bool:
	if not is_inside_tree():
		return false
	await get_tree().create_timer(maxf(0.01, t)).timeout
	return _alive()


## Chạy fn sau t giây mà không chặn luồng chính; kỹ năng chờ mọi việc hẹn giờ xong (_drain) rồi mới tự xoá.
func _later(t: float, fn: Callable) -> void:
	_pending += 1
	var ok := true
	if t > 0.0:
		ok = await _wait(t)
	if ok:
		await fn.call()
	_pending -= 1


func _drain() -> void:
	while _pending > 0 and is_inside_tree():
		await get_tree().process_frame


## Sát thương kỹ năng + trạng thái của kỹ năng (mỗi kẻ địch một lần mỗi lần tung). "from" = nguồn đẩy cho hất lùi.
func _hit_status(m: Monster, from: Vector2) -> void:
	hit(p, m, mult, ctx)
	_apply_status_once(m, from)


func _apply_status_once(m: Monster, from: Vector2) -> void:
	var key: int = m.get_instance_id()
	if m.dead or _status_done.has(key):
		return
	_status_done[key] = true
	apply_status(s, m, from, col)


func _has_status() -> bool:
	for k in STATUS_KEYS:
		if s.has(k):
			return true
	return false


## Một đòn nổ tại c bán kính r: sát thương + trạng thái lên mọi kẻ địch trong vùng.
func _blast(c: Vector2, r: float) -> void:
	for m in _near(c, r, 99):
		_hit_status(m, c)


## Tia sét / tia sáng nối hai điểm: dùng sprite "beam" của kỹ năng nếu có, không thì vẽ tia sét bằng code.
func _bolt_link(a: Vector2, b: Vector2, wd: float = 3.5) -> void:
	if SkillFx.play(sid, "beam", a, b - a, 0.0, null, a.distance_to(b)):
		return
	SkillBurst.spawn("bolt", a, col, 18.0, 0.3, {"to_pos": b, "width": wd})


func _run_target_hit() -> void:
	p.set_facing_from(_target.global_position - p.global_position)
	_hit_status(_target, p.global_position)
	if not SkillFx.play(sid, "slash", _target.center_pos(), p.face_vec):
		Game.world.spawn_effect("slash", _target.center_pos(), 30.0, col, 0.25, p.face_vec)


func _run_aoe() -> void:
	var r := float(s.get("radius", 60.0))
	var delay := float(s.get("delay", 0.0))
	var w := Game.world
	if delay > 0.0:
		if not SkillFx.play(sid, "warn", _center, Vector2.RIGHT, r * 2.0):  # cảnh báo vùng trước khi rơi
			w.spawn_effect("ring", _center, r, col, maxf(0.4, delay))
		w.spawn_beam(_center + Vector2(0, -150), _center, col, 10.0, delay)  # vật nặng rơi xuống
		if not await _wait(delay):
			return
		if not SkillFx.play(sid, "area", _center, Vector2.RIGHT, r * 2.0):  # nổ khi chạm đất
			w.spawn_effect("hit", _center, r, col, 0.35)
	elif not SkillFx.play(sid, "area", _center, Vector2.RIGHT, r * 2.0):  # nổ ngay
		w.spawn_effect("ring", _center, r, col, 0.4)
	for m in _near(_center, r, 99):
		_hit_status(m, _center)


func _run_projectile() -> void:
	var reach := float(s.get("range", 180.0)) + 40.0
	var dir := p.face_vec
	if _target != null:
		dir = _target.center_pos() - p.center_pos()
		p.set_facing_from(dir)
	var count := maxi(1, int(s.get("count", 1)))
	var spread := deg_to_rad(float(s.get("spread_deg", 0.0)))
	for i in count:
		var off := 0.0 if count == 1 else lerpf(-spread, spread, float(i) / float(count - 1))
		var shot := Projectile.new()
		Game.world.add_projectile(shot)
		shot.setup(p.center_pos(), dir.normalized().rotated(off), float(s.get("speed", 300.0)), reach, mult, int(s.get("pierce", 0)), col)
		shot.ctx = ctx
		shot.set_fx(SkillFx.stage(sid, "projectile"))
		if _has_status():  # trạng thái của kỹ năng áp lên mỗi kẻ địch bị đạn trúng
			var sd := s
			var tint := col
			var heading := dir.normalized()
			shot.on_hit = func(m: Monster) -> void:
				SkillExec.apply_status(sd, m, m.global_position - heading * 40.0, tint)


func _run_beam() -> void:
	var a := p.center_pos()
	var dir := (_target.center_pos() - a).normalized()
	p.set_facing_from(dir)
	var length := float(s.get("length", 260.0))
	var b := a + dir * length
	var half := float(s.get("width", 28.0)) * 0.5
	if not SkillFx.play(sid, "beam", a, dir, half * 2.0, null, length):
		Game.world.spawn_beam(a, b, col, float(s.get("width", 28.0)) * 0.3, 0.3)
	for m in _on_segment(a, b, half):
		_hit_status(m, a)
		if not SkillFx.has(sid, "hit"):
			Game.world.spawn_effect("hit", m.center_pos(), 20.0, col, 0.25)


func _run_dash() -> void:
	var a := p.global_position
	var to := _target.global_position - a
	var dir := to.normalized()
	var dest := a + dir * (to.length() + float(s.get("overshoot", 60.0)))
	var dt := float(s.get("dash_time", 0.16))
	var victims := _on_segment(a, dest, float(s.get("width", 36.0)) * 0.5)
	if not SkillFx.play(sid, "beam", p.center_pos(), dir, float(s.get("width", 36.0)), null, (dest - a).length()):
		Game.world.spawn_beam(p.center_pos(), p.center_pos() + (dest - a), col, 5.0, dt + 0.2)
	p.dash_to(dest, dt)
	if not await _wait(dt * 0.5):
		return
	for m in victims:
		if is_instance_valid(m) and not m.dead:
			_hit_status(m, a)
			if not SkillFx.play(sid, "slash", m.center_pos(), dir):
				Game.world.spawn_effect("slash", m.center_pos(), 32.0, col, 0.28, dir)


func _run_chain() -> void:
	var dt := float(s.get("dash_time", 0.12))
	for m in _list:
		if not _alive():
			return
		if not is_instance_valid(m) or m.dead:
			continue
		var to: Vector2 = m.global_position - p.global_position
		var dir := to.normalized() if to.length() > 1.0 else p.face_vec
		var dest: Vector2 = m.global_position + dir * 36.0
		if not SkillFx.play(sid, "beam", p.center_pos(), dir, float(s.get("width", 36.0)), null, (dest - p.global_position).length()):
			Game.world.spawn_beam(p.center_pos(), p.center_pos() + (dest - p.global_position), col, 4.0, dt + 0.15)
		p.dash_to(dest, dt)
		if not await _wait(dt * 0.6):
			return
		if is_instance_valid(m) and not m.dead:
			_hit_status(m, p.global_position)
			if not SkillFx.play(sid, "slash", m.center_pos(), dir):
				Game.world.spawn_effect("slash", m.center_pos(), 32.0, col, 0.28, dir)
		if not await _wait(dt * 0.4 + 0.03):
			return


func _run_area() -> void:
	var ticks := maxi(1, int(s.get("ticks", 1)))
	var interval := float(s.get("interval", 0.3))
	var r := float(s.get("radius", 100.0))
	var from_self := str(s.get("center", "target")) == "self"
	var max_t := int(s.get("max_targets", 99))
	for i in ticks:
		if not _alive():
			return
		var c := p.global_position if from_self else _center
		var list := _near(c, r, max_t)
		_area_fx(str(s.get("fx", "ring")), c, r, list, i)
		for m in list:
			_hit_status(m, c)
		if i < ticks - 1 and not await _wait(interval):
			return


func _run_volley() -> void:
	var interval := float(s.get("interval", 0.1))
	for m in _list:
		if not _alive():
			return
		if is_instance_valid(m) and not m.dead:
			p.set_facing_from(m.global_position - p.global_position)
			var to_m: Vector2 = m.center_pos() - p.center_pos()
			if not SkillFx.play(sid, "beam", p.center_pos(), to_m, 0.0, null, to_m.length()):
				Game.world.spawn_beam(p.center_pos(), m.center_pos(), col, 2.5, 0.2)
			_hit_status(m, p.global_position)
		if not await _wait(interval):
			return


# ------------------------------------------------------------------ các loại nâng cao
## Đường gai: gai nhọn trồi lên lần lượt dọc một đường thẳng. Mỗi kẻ địch chỉ trúng một lần ("rehit": true cho trúng nhiều gai).
func _run_spike_line() -> void:
	var a := p.global_position
	var dir := p.face_vec
	if _target != null and is_instance_valid(_target):
		dir = _target.global_position - a
	dir = dir.normalized() if dir.length() > 1.0 else Vector2.DOWN
	p.set_facing_from(dir)
	var length := float(s.get("length", 260.0))
	var n := maxi(1, int(s.get("spikes", 7)))
	var r := float(s.get("spike_radius", 28.0))
	var gap := float(s.get("interval", 0.07))
	var delay := float(s.get("delay", 0.3))
	var rehit := bool(s.get("rehit", false))
	var w := Game.world as World
	var first := 36.0
	var spots: Array = []
	for i in n:
		var pos := a + dir * (first + (length - first) * float(i + 1) / float(n))
		if w.is_solid_at(pos):
			break  # gai dừng ở chỗ tường chặn
		spots.append(pos)
	if spots.is_empty():
		return
	if delay > 0.0:  # vạch cảnh báo dọc đường gai sẽ mọc
		var last: Vector2 = spots[spots.size() - 1]
		if not SkillFx.play(sid, "warn_line", a, dir, r * 2.0, null, a.distance_to(last), "skills", delay):
			w.spawn_beam(a, last, col, 2.5, delay)
	for i in spots.size():
		_later(delay + gap * float(i), _spike_at.bind(spots[i], dir, r, rehit))
	await _drain()


func _spike_at(pos: Vector2, dir: Vector2, r: float, rehit: bool) -> void:
	if not SkillFx.play(sid, "area", pos, dir, r * 2.0):
		SkillBurst.spawn("spike", pos, col, r, 0.55, {"height": r * 2.4, "dir": dir})
	for m in _near(pos, r, 99):
		var key: int = m.get_instance_id()
		if not rehit and _hit_ids.has(key):
			continue
		_hit_ids[key] = true
		_hit_status(m, pos)


## Sét giáng: mỗi kẻ địch gần nhất bị đánh dấu rồi sét đánh xuống (có thể nhiều tia). "track": false thì sét đánh vào chỗ lúc đánh dấu.
func _run_lightning() -> void:
	var delay := float(s.get("delay", 0.5))
	var gap := float(s.get("interval", 0.12))
	var bolts := maxi(1, int(s.get("bolts", 1)))
	var sr := float(s.get("strike_radius", 40.0))
	var track := bool(s.get("track", true))
	var k := 0
	for m in _list:
		if not is_instance_valid(m) or m.dead:
			continue
		var spot: Vector2 = m.global_position
		if delay > 0.0:
			if not SkillFx.play(sid, "warn", spot, Vector2.RIGHT, sr * 2.0, null, 0.0, "skills", delay):
				Game.world.spawn_effect("ring", spot, sr, col, maxf(0.3, delay))
		for b in bolts:
			_later(delay + gap * float(k), _bolt_strike.bind(m, spot, sr, track))
			k += 1
	await _drain()


func _bolt_strike(m: Variant, spot: Vector2, sr: float, track: bool) -> void:
	var at := spot
	if track and m != null and is_instance_valid(m) and not m.dead:
		at = m.global_position
	var sky := at + Vector2(randf_range(-40.0, 40.0), -260.0)
	_bolt_link(sky, at, 4.5)
	if not SkillFx.play(sid, "area", at, Vector2.RIGHT, sr * 2.0):
		Game.world.spawn_effect("hit", at, sr, col, 0.3)
	_blast(at, sr)


## Sét lan: đánh mục tiêu rồi nảy sang kẻ địch gần nhất chưa bị trúng; mỗi lần nảy sát thương nhân thêm "decay".
func _run_chain_lightning() -> void:
	var jumps := maxi(0, int(s.get("jumps", 4)))
	var jr := float(s.get("jump_range", 150.0))
	var decay := float(s.get("decay", 0.85))
	var gap := float(s.get("interval", 0.1))
	var cur: Monster = _target
	var from := p.center_pos()
	var done: Dictionary = {}
	for j in jumps + 1:
		if not _alive():
			return
		if cur == null or not is_instance_valid(cur) or cur.dead:
			break
		var feet := cur.global_position
		var mid := cur.center_pos()
		done[cur.get_instance_id()] = true
		_bolt_link(from, mid)
		hit(p, cur, mult * pow(decay, float(j)), ctx)
		_apply_status_once(cur, from)
		from = mid
		var nxt: Monster = null
		var best := INF
		for m in Game.get_tree().get_nodes_in_group("monsters"):
			if m.dead or done.has(m.get_instance_id()):
				continue
			var d: float = m.global_position.distance_to(feet)
			if d <= jr + m.body_size and d < best:
				best = d
				nxt = m
		cur = nxt
		if cur == null:
			break
		if not await _wait(gap):
			return


## Chém quạt: kẻ địch trong tầm "range" và góc "angle" (độ) quanh hướng tới mục tiêu.
func _run_cone() -> void:
	var rng := float(s.get("range", 120.0))
	var arc := deg_to_rad(float(s.get("angle", 100.0)))
	var hits := maxi(1, int(s.get("hits", 1)))
	var gap := float(s.get("interval", 0.12))
	var dir := (_target.center_pos() - p.center_pos()).normalized()
	p.set_facing_from(dir)
	for i in hits:
		if not _alive():
			return
		var o := p.global_position
		if not SkillFx.play(sid, "slash", p.center_pos(), dir):
			SkillBurst.spawn("fan", p.center_pos(), col, rng, 0.3, {"dir": dir, "arc": arc})
		for m in _near(o, rng, 99):
			var to: Vector2 = m.global_position - o
			var slack: float = m.body_size / maxf(to.length(), 1.0)  # kẻ địch to hơn thì dễ trúng hơn
			if to.length() <= 6.0 or absf(angle_difference(dir.angle(), to.angle())) <= arc * 0.5 + slack:
				_hit_status(m, o)
		if i < hits - 1 and not await _wait(gap):
			return


## Nhảy bổ: lao tới mục tiêu rồi nổ vùng chỗ tiếp đất.
func _run_leap() -> void:
	var r := float(s.get("radius", 90.0))
	var jt := float(s.get("jump_time", 0.35))
	var a := p.global_position
	var to := _target.global_position - a
	var dir := to.normalized() if to.length() > 1.0 else p.face_vec
	var dest := _target.global_position - dir * minf(24.0, to.length())
	var w := Game.world as World
	if w.is_solid_at(dest):
		dest = a
	if not SkillFx.play(sid, "beam", p.center_pos(), dir, 0.0, null, (dest - a).length()):
		w.spawn_beam(p.center_pos(), p.center_pos() + (dest - a), col, 4.0, jt + 0.15)
	p.dash_to(dest, jt)
	if not await _wait(jt + 0.03):
		return
	if not SkillFx.play(sid, "area", dest, Vector2.RIGHT, r * 2.0):
		w.spawn_effect("hit", dest, r, col, 0.35)
		w.spawn_effect("ring", dest, r, col, 0.5)
	_blast(dest, r)


## Thiên thạch: cảnh báo vùng rơi rồi thiên thạch giáng xuống nổ AoE. "count" quả: quả đầu trúng mục tiêu, các quả sau rải trong "spread".
func _run_meteor() -> void:
	var r := float(s.get("radius", 110.0))
	var delay := maxf(0.2, float(s.get("delay", 0.9)))
	var count := maxi(1, int(s.get("count", 1)))
	var spread := float(s.get("spread", r))
	var gap := float(s.get("fall_gap", 0.25))
	var w := Game.world as World
	for i in count:
		var pos := _center if i == 0 else _rand_point(_center, spread)
		if w.is_solid_at(pos):
			pos = _center
		_later(gap * float(i), _meteor_fall.bind(pos, r, delay))
	await _drain()


func _meteor_fall(pos: Vector2, r: float, delay: float) -> void:
	var w := Game.world as World
	if not SkillFx.play(sid, "warn", pos, Vector2.RIGHT, r * 2.0, null, 0.0, "skills", delay):
		w.spawn_effect("ring", pos, r, col, delay)
	SkillBurst.spawn("drop", pos, col, r, delay, {"fx": SkillFx.stage(sid, "projectile")})
	if not await _wait(delay):
		return
	if not SkillFx.play(sid, "area", pos, Vector2.RIGHT, r * 2.0):
		w.spawn_effect("hit", pos, r, col, 0.4)
		w.spawn_effect("ring", pos, r, col, 0.55)
	_blast(pos, r)


## Sóng xung kích: vòng sóng lan ra từ chỗ đứng, mỗi vòng chạm kẻ địch một lần khi quét qua.
func _run_shockwave() -> void:
	var rmax := float(s.get("radius", 200.0))
	var speed := maxf(60.0, float(s.get("speed", 420.0)))
	var rings := maxi(1, int(s.get("rings", 1)))
	var gap := float(s.get("interval", 0.25))
	var step := 0.04
	var thick := maxf(float(s.get("thickness", 44.0)), speed * step * 1.25)  # đủ dày để không bỏ sót giữa hai bước
	var c := p.global_position
	var travel := rmax / speed
	var done: Array = []
	for i in rings:
		done.append({})
		_later(gap * float(i), _wave_fx.bind(c, rmax, travel))
	var t := 0.0
	var total := travel + gap * float(rings - 1)
	while t < total:
		if not await _wait(step):
			return
		t += step
		for i in rings:
			var rr := (t - gap * float(i)) * speed
			if rr <= 0.0 or rr > rmax + thick * 0.5:
				continue
			var seen: Dictionary = done[i]
			for m in _near(c, rr + thick * 0.5, 99):
				var key: int = m.get_instance_id()
				if seen.has(key):
					continue
				if m.global_position.distance_to(c) < rr - thick * 0.5 - m.body_size:
					continue
				seen[key] = true
				_hit_status(m, c)
	await _drain()


func _wave_fx(c: Vector2, rmax: float, travel: float) -> void:
	if not SkillFx.play(sid, "area", c, Vector2.RIGHT, rmax * 2.0, null, 0.0, "skills", travel):
		SkillBurst.spawn("wave", c, col, rmax, travel, {"width": 5.0, "floor": true})


## Gọi trụ / cổ thụ, hố hút, tinh cầu, bumerang: tạo vật thể (SkillObject) rồi kỹ năng kết thúc; vật thể tự chạy.
func _run_turret() -> void:
	if not SkillFx.play(sid, "area", _center, Vector2.RIGHT, 90.0):  # vòng triệu hồi
		Game.world.spawn_effect("ring", _center, 44.0, col, 0.45)
	Game.world.spawn_effect("ring", _center, float(s.get("radius", 220.0)), Color(col.r, col.g, col.b, 0.45), 0.7)  # nhắc tầm bắn
	SkillObject.spawn(p, sid, s, _center, "turret", ctx, mult)


func _run_vortex() -> void:
	if not SkillFx.play(sid, "area", _center, Vector2.RIGHT, float(s.get("radius", 120.0)) * 2.0):
		Game.world.spawn_effect("ring", _center, float(s.get("radius", 120.0)), col, 0.5)
	SkillObject.spawn(p, sid, s, _center, "vortex", ctx, mult)


func _run_orbit() -> void:
	SkillObject.spawn(p, sid, s, p.global_position, "orbit", ctx, mult)


func _run_boomerang() -> void:
	var dir := p.face_vec
	if _target != null and is_instance_valid(_target):
		dir = _target.center_pos() - p.center_pos()
		p.set_facing_from(dir)
	SkillObject.spawn(p, sid, s, p.center_pos(), "boomerang", ctx, mult, dir)


# ------------------------------------------------------------------ hình ảnh của kỹ năng vùng
func _area_fx(fx: String, c: Vector2, r: float, list: Array, tick: int) -> void:
	var w := Game.world
	var has_area := SkillFx.has(sid, "area")  # hoạt ảnh vùng của kỹ năng: phát một lần ở nhịp đầu, thay vòng sáng mở đầu bằng code
	if tick == 0 and has_area:
		SkillFx.play(sid, "area", c, Vector2.RIGHT, r * 2.0)
	if SkillFx.has(sid, "tick"):  # hoạt ảnh mỗi nhịp thay toàn bộ hình tạm của "fx"
		_tick_fx(c, r, list)
		return
	match fx:
		"meteor":  # mưa lửa: mỗi nhịp vài quả rơi ngẫu nhiên trong vùng
			if tick == 0 and not has_area:
				w.spawn_effect("ring", c, r, col, 0.5)
			for k in 3:
				var pt := _rand_point(c, r)
				w.spawn_beam(pt + Vector2(30, -140), pt, col, 4.0, 0.18)
				w.spawn_effect("ring", pt, 26.0, col, 0.3)
		"slash_all":  # vết chém lửa đen lên từng kẻ địch
			if tick == 0 and not has_area:
				w.spawn_effect("ring", c, r, col, 0.4)
			for m in list:
				w.spawn_effect("slash", m.center_pos(), 36.0, col, 0.3, Vector2.from_angle(randf() * TAU))
		"beam":  # tia băng từ người bắn vào từng mục tiêu
			for m in list:
				w.spawn_beam(p.center_pos(), m.center_pos(), col, 3.0, 0.18)
		"hail":  # băng tảng rơi
			for k in 4:
				var pt2 := _rand_point(c, r)
				w.spawn_beam(pt2 + Vector2(0, -150), pt2, col, 7.0, 0.2)
				w.spawn_effect("hit", pt2, 24.0, col, 0.3)
		"circles":  # các vòng tròn phép nả tia băng, kèm mưa đá
			if tick % 4 == 0:
				for k in 3:
					w.spawn_effect("ring", _rand_point(c, r * 0.8), 38.0, col, 1.1)
			for m in list.slice(0, 5):
				w.spawn_beam(_rand_point(c, r * 0.8), m.center_pos(), col, 2.5, 0.16)
			var pt3 := _rand_point(c, r)
			w.spawn_beam(pt3 + Vector2(0, -150), pt3, col, 6.0, 0.2)
			w.spawn_effect("hit", pt3, 22.0, col, 0.3)
		"arrows":  # mưa tên
			if tick == 0 and not has_area:
				w.spawn_effect("ring", c, r, col, 0.4)
			for k in 4:
				var pt4 := _rand_point(c, r)
				w.spawn_beam(pt4 + Vector2(-20, -120), pt4, col, 2.0, 0.15)
				w.spawn_effect("hit", pt4, 12.0, col, 0.2)
		"vines":  # dây gai trồi lên quanh từng kẻ địch
			if not has_area:
				w.spawn_effect("ring", c, r, col, 0.5)
			for m in list:
				w.spawn_effect("ring", m.global_position, 24.0, col, 0.5)
				w.spawn_effect("hit", m.global_position, 30.0, col, 0.45)
		_:
			if not has_area:
				w.spawn_effect("ring", c, r, col, 0.4)


## Hoạt ảnh "tick" của kỹ năng vùng, phát mỗi nhịp. anim.tick.where: "random" (count điểm ngẫu nhiên trong vùng, mặc định 3),
## "targets" (giữa người từng kẻ địch trúng) hoặc "feet" (chân từng kẻ địch).
func _tick_fx(c: Vector2, r: float, list: Array) -> void:
	var d := SkillFx.stage(sid, "tick")
	match str(d.get("where", "random")):
		"targets":
			for m in list:
				SkillFx.play(sid, "tick", m.center_pos(), m.center_pos() - c)
		"feet":
			for m in list:
				SkillFx.play(sid, "tick", m.global_position, m.center_pos() - c)
		_:
			for k in int(d.get("count", 3)):
				SkillFx.play(sid, "tick", _rand_point(c, r))


func _rand_point(c: Vector2, r: float) -> Vector2:
	return c + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * r


# ------------------------------------------------------------------ tìm mục tiêu
## Quái còn sống trong bán kính r quanh c, gần nhất trước, tối đa max_n con.
func _near(c: Vector2, r: float, max_n: int) -> Array:
	return near_monsters(c, r, max_n)


## Quái còn sống nằm trong dải rộng 2*half quanh đoạn thẳng a -> b.
func _on_segment(a: Vector2, b: Vector2, half: float) -> Array:
	var out: Array = []
	for m in Game.get_tree().get_nodes_in_group("monsters"):
		if m.dead:
			continue
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(m.global_position, a, b)
		if q.distance_to(m.global_position) <= half + m.body_size * 0.6:
			out.append(m)
	return out
