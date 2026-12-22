class_name Pet
extends Actor
## Thú cưng đi theo người chơi (data/pets.json). Bất tử, không bị quái nhắm tới.
## - Kiểu di chuyển: "ground" đi bộ (bị tường chặn, kẹt quá lâu thì tự dịch chuyển tới chủ), "fly" bay lượn
##   (bay qua mọi vật cản, nâng thân lên khỏi mặt đất).
## - Tự đánh quái khi chủ có mục tiêu hoặc đang bị quái đuổi; không tự gây sự với quái đứng yên.
## - Chiêu thức riêng (mở theo cấp thú cưỡi): strike (lao tới cắn), bolt (bắn tia), nova (nổ vùng) để tấn công;
##   heal, mana, buff để hỗ trợ chủ nhân. Sát thương tính từ tấn công hiện tại của chủ x atk_ratio x hệ số cấp.
## Hoạt ảnh (tuỳ chọn): thân thú dùng sheet <sprite>_<id chiêu> / _attack / _cast / _walk / _idle (Assets.draw_entity),
## hiệu ứng chiêu dùng assets/effects/pet_skills/<id chiêu>/ và đòn đánh thường assets/effects/attacks/<id thú>/ (SkillFx).

var pet_id: String = ""
var def: Dictionary = {}
var master: Player = null  ## chủ nhân (không đặt tên "owner" vì trùng thuộc tính của Node)
var flying: bool = false
var level: int = 1

var _target: Monster = null
var _atk_cd: float = 0.0
var _skill_cd: Dictionary = {}  ## id chiêu -> giây còn lại
var _think_t: float = 0.0
var _stuck_t: float = 0.0
var _lunge_t: float = 0.0
var _lunge_vel: Vector2 = Vector2.ZERO
var _side: float = 1.0  ## đứng bên trái / phải chủ khi đi theo
var _slot_y: float = 0.0  ## lệch dọc khi đi theo (để nhiều đồng hành không chồng lên nhau)
var _hover: float = 0.0


func setup(p_id: String, p_master: Player) -> void:
	pet_id = p_id
	def = Companions.pet_def(p_id)
	master = p_master
	flying = str(def.get("move", "ground")) == "fly"
	sprite_spec = def.get("sprite", {})
	body_color = Color.from_string(str(def.get("color", "#ffffff")), Color.WHITE)
	body_size = float(def.get("size", 9.0))
	label_color = body_color.lightened(0.45)
	show_bars = false
	name_size = 10
	_hover = float(def.get("hover", 24.0)) if flying else 0.0
	_side = -1.0 if randf() < 0.5 else 1.0
	position = p_master.global_position + Vector2(-34.0 * _side, 8.0)
	if Game.pd != null:
		level = Game.pd.pet_level(p_id)


func _ready() -> void:
	super._ready()
	if flying:
		collision_mask = 0  # bay qua tường và vật cản
	add_to_group("pets")


func display_name() -> String:
	return "%s Lv.%d" % [str(def.get("name", "Thú cưng")), level]


func head_height() -> float:
	return body_size * 2.0 + _body_lift()


func _body_lift() -> float:
	if flying:
		return _hover + sin(anim_time * 3.2) * 3.0
	return absf(sin(anim_time * 11.0)) * 2.5 if moving else 0.0


# ------------------------------------------------------------------ điểm mở rộng (Ally ghi đè)
## Còn được giữ trong map không (thú cưng bị cất / đổi con thì tự biến mất).
func _still_active(pd: PlayerData) -> bool:
	return pd.active_pet == pet_id


func _current_level(pd: PlayerData) -> int:
	return pd.pet_level(pet_id)


func _skills() -> Array:
	return Companions.skills_of(pet_id)


## Tấn công gốc của một đòn (trước khi nhân hệ số chiêu).
func _attack_value() -> float:
	return Companions.pet_attack(master.get_attack(), pet_id, level)


# ------------------------------------------------------------------ vòng lặp
func _physics_process(delta: float) -> void:
	var pd := Game.pd
	if pd == null or master == null or not is_instance_valid(master) or not _still_active(pd):
		queue_free()
		return
	_atk_cd = maxf(0.0, _atk_cd - delta)
	for k in _skill_cd.keys():
		_skill_cd[k] = maxf(0.0, float(_skill_cd[k]) - delta)
	if master.dead:
		velocity = Vector2.ZERO
		moving = false
		return

	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = 0.2
		level = _current_level(pd)
		_choose_target()
		_cast_support()

	var vel := Vector2.ZERO
	if _lunge_t > 0.0:
		_lunge_t -= delta
		vel = _lunge_vel
	else:
		vel = _steer()
	velocity = vel
	moving = vel.length() > 8.0
	var before := global_position
	if moving:
		set_facing_from(vel)
	move_and_slide()
	_keep_in_map()
	_check_stuck(delta, before, vel)
	_fight()


# ------------------------------------------------------------------ di chuyển
func _speed() -> float:
	return maxf(master.current_speed() * float(def.get("speed", 1.1)), 90.0)


## Hướng và tốc độ muốn đi: tới sát mục tiêu (cận chiến), giữ tầm bắn (tầm xa) hoặc đi theo chủ.
func _steer() -> Vector2:
	var goal: Vector2
	var arrive := 10.0
	if _target != null:
		var a: Dictionary = def.get("attack", {})
		var reach := float(a.get("range", 34.0))
		goal = _target.global_position
		arrive = reach * (0.8 if str(a.get("kind", "melee")) == "melee" else 0.7)
	else:
		var follow := float(Companions.cfg().get("follow_distance", 46.0))
		goal = master.global_position + Vector2(follow * _side, 6.0 + _slot_y)
		arrive = 12.0
	var to := goal - global_position
	var d := to.length()
	if d <= arrive:
		return Vector2.ZERO
	var ease_out := clampf((d - arrive) / 50.0, 0.3, 1.0)
	return to / d * _speed() * ease_out * speed_factor()


## Quá xa chủ, hoặc thú cưng đi bộ bị kẹt vào tường quá lâu: dịch chuyển tới cạnh chủ.
func _check_stuck(delta: float, before: Vector2, wanted: Vector2) -> void:
	var dist := global_position.distance_to(master.global_position)
	if dist > float(Companions.cfg().get("teleport_distance", 480.0)):
		_teleport_to_master()
		return
	if not flying and wanted.length() > 20.0 and global_position.distance_to(before) < wanted.length() * delta * 0.25 and dist > 120.0:
		_stuck_t += delta
		if _stuck_t > 1.2:
			_teleport_to_master()
	else:
		_stuck_t = 0.0


func _teleport_to_master() -> void:
	_stuck_t = 0.0
	var world := Game.world
	var pos := master.global_position
	for attempt in 12:
		var cand := master.global_position + Vector2.from_angle(randf() * TAU) * randf_range(28.0, 52.0)
		if world == null or not world.is_solid_at(cand):
			pos = cand
			break
	global_position = pos
	_target = null
	if world != null:
		world.spawn_effect("ring", global_position, 20.0, body_color, 0.3)


func _keep_in_map() -> void:
	var world := Game.world
	if world == null:
		return
	var limit := Vector2(float(world.cols * world.tile_size), float(world.rows * world.tile_size))
	global_position = global_position.clamp(Vector2(10.0, 10.0), limit - Vector2(10.0, 10.0))


# ------------------------------------------------------------------ chọn mục tiêu
func _is_hostile_near(m: Monster, radius: float) -> bool:
	return m.global_position.distance_to(master.global_position) <= radius


## Chỉ tham chiến khi chủ đang đánh (có mục tiêu) hoặc đang bị quái đuổi; chủ đang cưỡi thú thì không đánh.
func _choose_target() -> void:
	_target = null
	if Game.pd.mounted:
		return
	var engage := float(Companions.cfg().get("engage_range", 300.0))
	var t: Variant = master.target
	if t != null and is_instance_valid(t) and not t.dead and _is_hostile_near(t, engage + 60.0):
		_target = t
		return
	var best: Monster = null
	var best_d := INF
	for m in get_tree().get_nodes_in_group("monsters"):
		var mon := m as Monster
		if mon == null or mon.dead or not mon.is_engaged() or not _is_hostile_near(mon, engage):
			continue
		var d := mon.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = mon
	_target = best


# ------------------------------------------------------------------ chiêu thức
func _skill_ready(sk: Dictionary) -> bool:
	return Companions.skill_unlocked(sk, level) and float(_skill_cd.get(str(sk.get("id", "")), 0.0)) <= 0.0


func _start_cd(sk: Dictionary) -> void:
	_skill_cd[str(sk.get("id", ""))] = 0.0 if Game.cheat("no_cd") else float(sk.get("cooldown", 10.0))


func _skill_color(sk: Dictionary) -> Color:
	return Color.from_string(str(sk.get("color", "#ffffff")), body_color)


## Chiêu hỗ trợ: tự dùng khi chủ cần (máu / mana thấp) hoặc khi giao chiến (buff).
func _cast_support() -> void:
	var pd := Game.pd
	for raw in _skills():
		var sk: Dictionary = raw
		var kind := str(sk.get("kind", ""))
		if not (kind in Companions.SUPPORT_KINDS) or not _skill_ready(sk):
			continue
		var power := Companions.support_mult(level)
		var col := _skill_color(sk)
		match kind:
			"heal":
				if float(pd.hp) / float(pd.max_hp()) >= float(sk.get("hp_below", 0.6)):
					continue
				var amount := maxi(1, int(float(pd.max_hp()) * float(sk.get("heal_pct", 0.1)) * power))
				pd.heal(amount, 0)
				HealFx.play("heal", master)
				Game.world.spawn_text(master.center_pos() + Vector2(0, -16), "+%d" % amount, Color(0.5, 1.0, 0.5), 15)
			"mana":
				if float(pd.mp) / float(maxi(1, pd.max_mp())) >= float(sk.get("mp_below", 0.4)):
					continue
				var mp_amount := maxi(1, int(float(pd.max_mp()) * float(sk.get("mana_pct", 0.1)) * power))
				pd.heal(0, mp_amount)
				HealFx.play("mana", master)
				Game.world.spawn_text(master.center_pos() + Vector2(0, -16), "+%d MP" % mp_amount, Color(0.55, 0.7, 1.0), 14)
			"buff":
				if str(sk.get("when", "combat")) == "combat" and _target == null:
					continue
				var stat_name := str(sk.get("stat", "atk"))
				var amount_pct := float(sk.get("amount", 0.1)) * power
				var cur: Dictionary = master.buffs.get(stat_name, {})
				if float(cur.get("amount", 0.0)) >= amount_pct and float(cur.get("time", 0.0)) > 3.0:
					continue  # chủ đang có buff mạnh hơn, đừng ghi đè
				master.apply_buff(stat_name, amount_pct, float(sk.get("duration", 10.0)))
				Game.world.spawn_text(master.center_pos() + Vector2(0, -16), str(sk.get("name", "")), col, 13)
		var sid := str(sk.get("id", ""))
		play_anim([sid, "cast"])
		SkillFx.play(sid, "cast", center_pos(), face_vec, 0.0, self, 0.0, _fx_ns())
		if not SkillFx.play(sid, "area", master.global_position, Vector2.RIGHT, 68.0, null, 0.0, _fx_ns()):
			Game.world.spawn_effect("ring", master.global_position, 34.0, col, 0.45)
		Game.world.spawn_text(center_pos() + Vector2(0, -12), str(sk.get("name", "")), col, 12)
		_start_cd(sk)
		return  # mỗi lần suy nghĩ chỉ dùng một chiêu


## Đánh mục tiêu: ưu tiên chiêu tấn công đã hồi, không thì đòn đánh thường theo tầm.
func _fight() -> void:
	if _target == null or not is_instance_valid(_target) or _target.dead:
		_target = null
		return
	var to := _target.global_position - global_position
	var d := to.length()
	if _lunge_t <= 0.0:
		set_facing_from(to)
	for raw in _skills():
		var sk: Dictionary = raw
		var kind := str(sk.get("kind", ""))
		if not (kind in Companions.ATTACK_KINDS) or not _skill_ready(sk):
			continue
		var col := _skill_color(sk)
		var mult := float(sk.get("mult", 1.5))
		var sid := str(sk.get("id", ""))
		match kind:
			"strike":
				if d > float(sk.get("range", 80.0)):
					continue
				_lunge_vel = to.normalized() * 380.0
				_lunge_t = 0.14
				play_anim([sid, "attack"])
				SkillFx.play(sid, "cast", center_pos(), to, 0.0, self, 0.0, _fx_ns())
				_after_anim(_land_strike.bind(_target, mult, col, sk))
			"bolt":
				if d > float(sk.get("range", 180.0)):
					continue
				play_anim([sid, "cast"])
				SkillFx.play(sid, "cast", center_pos(), to, 0.0, self, 0.0, _fx_ns())
				_after_anim(_land_bolt.bind(_target, mult, col, sk))
			"nova":
				var at_target := str(sk.get("at", "self")) == "target"
				if d > (float(sk.get("range", 200.0)) if at_target else float(sk.get("radius", 70.0)) + 20.0):
					continue
				var centre := _target.global_position if at_target else global_position
				play_anim([sid, "cast"])
				SkillFx.play(sid, "cast", center_pos(), to, 0.0, self, 0.0, _fx_ns())
				_after_anim(_land_nova.bind(centre, at_target, mult, col, sk))
		Game.world.spawn_text(center_pos() + Vector2(0, -12), str(sk.get("name", "")), col, 12)
		_start_cd(sk)
		_atk_cd = maxf(_atk_cd, 0.4)
		return
	var a: Dictionary = def.get("attack", {})
	if _atk_cd > 0.0 or d > float(a.get("range", 34.0)):
		return
	_atk_cd = float(a.get("cooldown", 1.0))
	var acol := Color.from_string(str(a.get("color", "#ffffff")), body_color)
	play_anim("attack")
	_after_anim(_land_basic.bind(_target, acol, str(a.get("kind", "melee")) == "melee"))


# ------------------------------------------------------------------ đòn trúng (ngay lúc đánh, hoặc chờ tới khung "hit_frame" của hoạt ảnh)
## Hoạt ảnh vừa phát có "hit_frame" thì chờ tới khung đó mới trúng đòn; không thì trúng ngay.
func _after_anim(fn: Callable) -> void:
	if anim_hit_time > 0.0:
		schedule(anim_hit_time, fn)
	else:
		fn.call()


## Không gian tên hoạt ảnh chiêu: thú cưng "pet_skills", đồng hành NPC "npc_skills" (Ally ghi đè).
func _fx_ns() -> String:
	return "pet_skills"


func _target_ok(m: Monster) -> bool:
	return m != null and is_instance_valid(m) and not m.dead


func _land_basic(m: Monster, acol: Color, melee: bool) -> void:
	if not _target_ok(m):
		return
	var to := m.global_position - global_position
	if melee:
		if not SkillFx.play(pet_id, "slash", m.center_pos(), to, 0.0, null, 0.0, "attacks"):
			Game.world.spawn_effect("slash", m.center_pos() - to.normalized() * 8.0, 18.0, acol, 0.16, to)
		_hit(m, 1.0, acol, "")
	else:
		if not SkillFx.play(pet_id, "beam", center_pos(), m.center_pos() - center_pos(), 0.0, null, (m.center_pos() - center_pos()).length(), "attacks"):
			Game.world.spawn_beam(center_pos(), m.center_pos(), acol, 2.5, 0.14)
		_hit(m, 1.0, acol, "hit")


func _land_strike(m: Monster, mult: float, col: Color, sk: Dictionary) -> void:
	if not _target_ok(m):
		return
	SkillFx.play(str(sk.get("id", "")), "slash", m.center_pos(), m.global_position - global_position, 0.0, null, 0.0, _fx_ns())
	_hit(m, mult, col, "slash", sk)


func _land_bolt(m: Monster, mult: float, col: Color, sk: Dictionary) -> void:
	if not _target_ok(m):
		return
	var v := m.center_pos() - center_pos()
	if not SkillFx.play(str(sk.get("id", "")), "beam", center_pos(), v, 0.0, null, v.length(), _fx_ns()):
		Game.world.spawn_beam(center_pos(), m.center_pos(), col, 4.0, 0.18)
	_hit(m, mult, col, "hit", sk)


func _land_nova(centre: Vector2, at_target: bool, mult: float, col: Color, sk: Dictionary) -> void:
	var radius := float(sk.get("radius", 70.0))
	if not at_target:
		centre = global_position  # nova quanh người: tính theo chỗ thú đứng lúc trúng đòn
	for m in get_tree().get_nodes_in_group("monsters"):
		var mon := m as Monster
		if mon != null and not mon.dead and mon.global_position.distance_to(centre) <= radius + mon.body_size:
			_hit(mon, mult, col, "hit", sk)
	if not SkillFx.play(str(sk.get("id", "")), "area", centre, Vector2.RIGHT, radius * 2.0, null, 0.0, _fx_ns()):
		Game.world.spawn_effect("ring", centre, radius, col, 0.45)


## Gây sát thương lên quái m. fx: hiệu ứng trúng đòn ("" = không). sk: chiêu đang dùng (để áp làm chậm), rỗng = đòn đánh thường.
func _hit(m: Monster, mult: float, col: Color, fx: String, sk: Dictionary = {}) -> void:
	if m == null or not is_instance_valid(m) or m.dead:
		return
	var c := Companions.cfg()
	var atk := _attack_value()
	var res := Game.calc_damage(atk, m.get_defense(), mult * Game.cheat_num("dmg_x"), true,
			float(c.get("crit_chance", 0.05)), float(c.get("crit_multiplier", 1.5)))
	var hit_id := str(sk.get("id", "")) if not sk.is_empty() else pet_id  # hoạt ảnh "hit": của chiêu, hoặc của đòn đánh thường
	var hit_ns := _fx_ns() if not sk.is_empty() else "attacks"
	if SkillFx.play(hit_id, "hit", m.center_pos(), m.center_pos() - center_pos(), 0.0, null, 0.0, hit_ns):
		pass
	elif fx != "":
		Game.world.spawn_effect("hit", m.center_pos(), 14.0, col, 0.2)
	m.take_damage(int(res["amount"]), bool(res["crit"]), master)
	var slow_pct := float(sk.get("slow", 0.0))
	if slow_pct > 0.0 and not m.dead:
		m.apply_slow(slow_pct, float(sk.get("slow_duration", 2.0)))


# ------------------------------------------------------------------ vẽ
func _draw_placeholder() -> void:
	var c := body_color
	if flash_timer > 0.0:
		c = c.lerp(Color.WHITE, 0.7)
	var r := body_size
	var centre := Vector2(0.0, -r)
	var dark := c.darkened(0.4)
	if flying:  # cánh vỗ phía sau thân
		var flap := sin(anim_time * 16.0) * 0.55
		for s in [-1.0, 1.0]:
			var wing := PackedVector2Array([
				centre + Vector2(s * r * 0.5, -r * 0.1),
				centre + Vector2(s * r * 2.1, -r * (0.9 + flap)),
				centre + Vector2(s * r * 1.9, r * (0.2 - flap * 0.4)),
			])
			draw_colored_polygon(wing, c.lightened(0.25))
			draw_polyline(PackedVector2Array([wing[0], wing[1], wing[2], wing[0]]), dark, 1.0)
	else:  # đuôi và tai cho thú đi bộ
		var tail_dir := -face_vec
		draw_line(centre + tail_dir * r * 0.8, centre + tail_dir * r * 1.6 + Vector2(0, -r * 0.5 + sin(anim_time * 8.0) * 2.0), dark, 3.0)
		for s in [-1.0, 1.0]:
			var ear_base := centre + Vector2(s * r * 0.55, -r * 0.8)
			draw_colored_polygon(PackedVector2Array([ear_base + Vector2(-3, 0), ear_base + Vector2(3, 0), ear_base + Vector2(s * 1.0, -r * 0.7)]), dark)
	draw_circle(centre, r, dark)
	draw_circle(centre, r - 1.5, c)
	draw_circle(centre + Vector2(0, r * 0.25), r * 0.55, c.lightened(0.3))
	if facing != 3:
		var perp := Vector2(-face_vec.y, face_vec.x)
		var eye_c := centre + face_vec * (r * 0.35) + Vector2(0, -r * 0.15)
		for s in [-1.0, 1.0]:
			var p: Vector2 = eye_c + perp * (r * 0.3 * s)
			draw_circle(p, 1.9, Color.WHITE)
			draw_circle(p + face_vec * 0.7, 1.0, Color.BLACK)
