class_name Player
extends Actor
## Nhân vật người chơi: di chuyển (bàn phím / joystick ảo / bấm để đi), nhắm mục tiêu,
## đánh thường, 5 kỹ năng (thực thi trong SkillExec), dùng bình thuốc, nói chuyện với NPC.

signal target_changed(new_target: Monster)

var joystick: Vector2 = Vector2.ZERO  ## HUD gán mỗi khung hình
var attack_held: bool = false  ## HUD gán khi giữ nút đánh
var target: Monster = null
var skill_cd: Dictionary = {}  ## skill_id -> giây còn lại
var attack_cd: float = 0.0
var move_target: Variant = null  ## Vector2 hoặc null
var auto_chase: bool = false
var pending_npc: NPC = null  ## NPC đang đi tới để nói chuyện (double click)
var selected_npc: NPC = null  ## NPC đang chọn (click một lần): chỉ hiện vòng chọn, chưa nói chuyện
var camera: Camera2D = null
var death_t: float = 0.0  ## giây kể từ lúc gục (DeathScene cập nhật), dùng để vẽ hoạt ảnh gục
var revive_pending: bool = false  ## đang hỏi người chơi có dùng vật phẩm hồi sinh không (cảnh gục chờ ở pha REVIVE)
var _death: Dictionary = {}  ## trạng thái hoạt ảnh gục: {anim, dur, sprite, sign, dir}
var _last_killer: Dictionary = {}  ## quái gây sát thương gần nhất: {src, ms} (đạn / bẫy không có nguồn thì dùng cái này)

var mount_anim: String = ""  ## trạng thái hoạt ảnh của thú cưỡi đang phát (hurt), "" = idle / walk; xem mount_play
var mount_anim_t: float = 0.0
var _mount_anim_len: float = 0.0
var _regen_t: float = 0.0
var _rest_t: float = 0.0  ## giây kể từ lần đánh gần nhất: đủ rest_delay và đứng yên thì điểm đói hồi dần
var _hunger_warn_cd: float = 0.0  ## chống báo "quá đói" liên tục
var _auto_pause: float = 0.0  ## giây còn lại Auto tạm nhường cho người chơi (vừa tự điều khiển di chuyển)
var _auto_scan_t: float = 0.0
var _auto_skill_t: float = 0.0
var _loot_goal: LootDrop = null  ## món đồ Auto đang đi tới nhặt
var _loot_walk_t: float = 0.0
var _potion_cd: Dictionary = {"hp": 0.0, "mp": 0.0}  ## giây còn lại trước khi Auto được uống bình tiếp
var _potion_empty: Dictionary = {"hp": false, "mp": false}  ## đã báo hết bình trong đợt thấp máu / mana này
var _regen_hp_frac: float = 0.0  ## phần lẻ HP / Mana chưa hồi (hồi mượt mỗi giây dù chỉ số tính theo 5 giây)
var _regen_mp_frac: float = 0.0
var _dash_t: float = 0.0  ## đang lướt (kỹ năng Iai, Liên trảm): bỏ qua điều khiển cho đến khi hết
var _dash_vel: Vector2 = Vector2.ZERO

## Kỹ năng di chuyển của lớp (phím Shift): data/classes.json -> "movement".
const GHOST_LIFE := 0.3  ## thời gian tàn ảnh mờ dần (giây)
const REVIVE_PRELUDE := 1.3  ## phó bản / không có cảnh gục: giây phát hoạt ảnh ngã quỵ rồi mới hỏi dùng vật phẩm hồi sinh
var move_cd: float = 0.0  ## giây còn lại của kỹ năng di chuyển
var _inv_t: float = 0.0  ## bất tử ngắn khi vừa lướt / dịch chuyển
var _ghosting: bool = false  ## đang để lại tàn ảnh dọc đường lướt
var _ghost_t: float = 0.0
var _ghosts: Array = []  ## tàn ảnh: {"pos": Vector2, "face": int, "life": float, "max": float}


func _ready() -> void:
	super._ready()
	Game.player = self
	add_to_group("player")
	var cdef := Game.pd.class_def()
	sprite_spec = cdef.get("sprite", {})
	body_color = Color.from_string(str(cdef.get("color", "#ffffff")), Color.WHITE)
	body_size = 11.0
	bar_color = Color(0.3, 0.85, 0.3)
	label_color = Color(0.7, 0.9, 1.0)
	camera = Camera2D.new()
	camera.offset = Vector2(0, -16)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	add_child(camera)
	camera.make_current()
	if Game.pd.mounted and mount_blocker() != "":
		Game.pd.mounted = false  # thú cưỡi không còn dùng được (đổi / hạ cấp bằng GM)


func set_camera_limits(rect: Rect2) -> void:
	camera.limit_left = int(rect.position.x)
	camera.limit_top = int(rect.position.y)
	camera.limit_right = int(rect.end.x)
	camera.limit_bottom = int(rect.end.y)


# ------------------------------------------------------------------ chỉ số
func hp_ratio() -> float:
	return float(Game.pd.hp) / float(Game.pd.max_hp())


func display_name() -> String:
	return "%s  Lv.%d" % [Game.pd.player_name, Game.pd.level]


func get_attack() -> float:
	return float(Game.pd.atk()) * buff_mult("atk") * Game.pd.damage_buff_mult()


func get_defense() -> float:
	return float(Game.pd.defense()) * buff_mult("def")


func current_speed() -> float:
	return Game.pd.speed() * buff_mult("speed") * speed_factor() * Game.cheat_num("speed_x") * mount_speed_mult()


# ------------------------------------------------------------------ thú cưỡi
## Phát hoạt ảnh trạng thái của thú cưỡi (hiện dùng cho hurt: người cưỡi trúng đòn; đánh thường hay dùng kỹ năng thì người chơi tự xuống thú).
## Cần sheet <sprite thú cưỡi>_<trạng thái>.png, không có thì bỏ qua.
func mount_play(st: String) -> void:
	if not is_mounted():
		return
	var info := Assets.anim_info(Companions.mount_def(Game.pd.active_mount).get("sprite", {}), st)
	if info.is_empty() or (st == "hurt" and mount_anim != "" and mount_anim != "hurt"):
		return
	mount_anim = st
	mount_anim_t = 0.0
	_mount_anim_len = float(info["duration"])


func is_mounted() -> bool:
	return Game.pd != null and Game.pd.mounted


## Hệ số tốc độ khi cưỡi thú (1.0 nếu đang đi bộ).
func mount_speed_mult() -> float:
	if not is_mounted():
		return 1.0
	return 1.0 + Companions.mount_speed_pct(Game.pd.active_mount) / 100.0


## "" nếu cưỡi được thú đang chọn, ngược lại là lý do.
func mount_blocker() -> String:
	var pd := Game.pd
	if dead:
		return "Không thể cưỡi lúc này"
	if pd.active_mount == "" or not pd.owns_mount(pd.active_mount):
		return "Bạn chưa có thú cưỡi"
	var need := int(Companions.mount_def(pd.active_mount).get("req_level", 1))
	if pd.level < need:
		return "Cần cấp %d để cưỡi %s" % [need, str(Companions.mount_def(pd.active_mount).get("name", ""))]
	return ""


func mount_up() -> bool:
	var pd := Game.pd
	var why := mount_blocker()
	if why != "":
		Game.msg(why, Color(1.0, 0.7, 0.5))
		return false
	pd.mounted = true
	Game.world.spawn_effect("ring", global_position, 24.0, Color.from_string(str(Companions.mount_def(pd.active_mount).get("color", "#ffffff")), Color.WHITE), 0.35)
	pd.companions_changed.emit()
	return true


func dismount() -> void:
	if not is_mounted():
		return
	Game.pd.mounted = false
	Game.pd.companions_changed.emit()


func toggle_mount() -> void:
	if is_mounted():
		dismount()
	else:
		mount_up()


## Diện mạo hiện tại (đầu / thân / chân theo trang bị, Ngụy trang), xem Appearance.
func _look() -> Dictionary:
	return Appearance.current(Game.pd)


func _draw_sprite_body(dir: int, time: float, is_moving: bool, flash: bool, alpha: float) -> bool:
	return Paperdoll.draw(self, _look(), dir, time, is_moving, flash, alpha, _seat_crop())


## Đang cưỡi: người ngồi trên thú (hình vẽ bằng code đổi tư thế ngồi; sprite chỉ vẽ phần trên, giấu chân). -1 = đứng bình thường.
## "rider_crop" trong mounts.json: phần khung sprite bị cắt ở dưới (0 = không cắt), mặc định 0.3.
func _seat_crop() -> float:
	if not is_mounted():
		return -1.0
	return clampf(float(Companions.mount_def(Game.pd.active_mount).get("rider_crop", 0.3)), 0.0, 0.8)


## Chiều cao để đặt tên / thanh máu: theo diện mạo (mũ phù thủy, Ngụy trang to nhỏ khác nhau).
func head_height() -> float:
	var h := float(_look().get("height", 0.0))
	if h <= 0.0:
		return super.head_height()
	return h + _body_lift()


func _body_height() -> float:
	var h := float(_look().get("body_height", 0.0))
	if h <= 0.0:
		return head_height()
	return h + _body_lift()


func _body_lift() -> float:
	if not is_mounted():
		return 0.0
	return float(Companions.mount_def(Game.pd.active_mount).get("rider_lift", 6.0))


## Vẽ thú cưỡi dưới chân người chơi: dùng sprite "sprite" của thú cưỡi nếu có, không thì hình tạm.
func _draw_under_body() -> void:
	_draw_ghosts()
	if not is_mounted():
		return
	var md := Companions.mount_def(Game.pd.active_mount)
	if Assets.draw_entity(self, md.get("sprite", {}), facing, anim_time, moving, mount_anim, mount_anim_t):
		return
	_draw_mount_placeholder(Color.from_string(str(md.get("color", "#a9733f")), Color.WHITE), float(md.get("size", 12.0)))


## Lớp phủ phía trước của thú cưỡi ("sprite_front" trong mounts.json, vẽ SAU người cưỡi): che hông / đùi để người cưỡi như ngồi KẸP trên thú.
## Thú vẽ bằng hình tạm không cần lớp này.
func _draw_over_body() -> void:
	if not is_mounted():
		return
	var md := Companions.mount_def(Game.pd.active_mount)
	var front: Dictionary = md.get("sprite_front", {})
	if not front.is_empty():
		Assets.draw_entity(self, front, facing, anim_time, moving, mount_anim, mount_anim_t)


func _draw_mount_placeholder(c: Color, r: float) -> void:
	var dark := c.darkened(0.45)
	var step := sin(anim_time * 15.0) * 3.0 if moving else 0.0
	var side := facing == 1 or facing == 2
	var body_c := Vector2(0.0, -r * 0.9)
	if side:
		var dir := 1.0 if facing == 2 else -1.0
		for i in 4:  # 4 chân, chạy lệch pha
			var x := (-0.95 + float(i) * 0.63) * r
			var off := step * (1.0 if i % 2 == 0 else -1.0)
			draw_line(Vector2(x, -r * 0.5), Vector2(x + off, 0.0), dark, 3.0)
		draw_line(body_c + Vector2(-dir * r * 1.1, 0.0), body_c + Vector2(-dir * r * 1.7, r * 0.5), dark, 3.0)  # đuôi
		draw_set_transform(body_c, 0.0, Vector2(1.7, 1.0))
		draw_circle(Vector2.ZERO, r * 0.78, dark)
		draw_circle(Vector2.ZERO, r * 0.78 - 1.5, c)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var head := body_c + Vector2(dir * r * 1.45, -r * 0.35)
		draw_line(body_c + Vector2(dir * r * 0.9, -r * 0.1), head, dark, 5.0)
		draw_circle(head, r * 0.45, dark)
		draw_circle(head, r * 0.45 - 1.5, c.lightened(0.12))
		draw_circle(head + Vector2(dir * r * 0.15, -r * 0.1), 1.4, Color.BLACK)
	else:
		for s in [-1.0, 1.0]:
			for k in 2:
				var y := -r * (0.6 if k == 0 else 1.5)
				var off2: float = step * float(s) * (1.0 if k == 0 else -1.0)
				draw_line(Vector2(s * r * 0.55, y), Vector2(s * r * 0.55, y + r * 0.5 + off2), dark, 3.0)
		draw_set_transform(body_c, 0.0, Vector2(1.0, 1.45))
		draw_circle(Vector2.ZERO, r * 0.78, dark)
		draw_circle(Vector2.ZERO, r * 0.78 - 1.5, c)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if facing == 0:  # đang đi xuống: thấy đầu thú ở phía trước
			var head2 := body_c + Vector2(0.0, r * 0.95)
			draw_circle(head2, r * 0.5, dark)
			draw_circle(head2, r * 0.5 - 1.5, c.lightened(0.12))
			for s in [-1.0, 1.0]:
				draw_circle(head2 + Vector2(s * r * 0.2, -r * 0.05), 1.3, Color.BLACK)
		else:  # đi lên: thấy đuôi
			draw_line(body_c + Vector2(0.0, r * 1.0), body_c + Vector2(0.0, r * 1.6), dark, 3.0)


func _basic_range() -> float:
	return float(Game.pd.class_def().get("attack", {}).get("range", 40))


# ------------------------------------------------------------------ vòng lặp chính
func _physics_process(delta: float) -> void:
	if dead:
		return
	attack_cd = maxf(0.0, attack_cd - delta)
	_auto_pause = maxf(0.0, _auto_pause - delta)
	move_cd = maxf(0.0, move_cd - delta)
	_inv_t = maxf(0.0, _inv_t - delta)
	for k in skill_cd.keys():
		skill_cd[k] = maxf(0.0, float(skill_cd[k]) - delta)
	_regen(delta)
	_hunger_tick(delta)
	Game.pd.tick_potion_cd(delta)
	_auto_potions(delta)
	_validate_target()

	if _dash_t > 0.0:  # đang lướt: chỉ di chuyển theo hướng lướt (vẫn bị tường chặn)
		_dash_t -= delta
		if _ghosting:
			_ghost_t -= delta
			if _ghost_t <= 0.0:
				_ghost_t = 0.03
				_add_ghost(GHOST_LIFE)
			if _dash_t <= 0.0:
				_ghosting = false
		velocity = _dash_vel
		moving = true
		move_and_slide()
		return

	var blocked := Game.ui_blocking or Game.story_active
	var dir := Vector2.ZERO
	if not blocked:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if dir.length() < 0.1 and joystick.length() > 0.1:
			dir = joystick

	var vel := Vector2.ZERO
	if dir.length() > 0.1:
		move_target = null
		auto_chase = false
		pending_npc = null
		_loot_goal = null
		_auto_pause = AutoPlay.num("pause_after_input", 1.5)  # người chơi tự điều khiển: Auto đứng yên một lúc
		vel = dir * current_speed()
	elif not blocked:
		_auto_tick(delta)
		vel = _auto_move()

	velocity = vel
	moving = vel.length() > 1.0
	if moving:
		set_facing_from(vel)
	move_and_slide()

	if not blocked:
		_combat()
		_auto_skills(delta)


## Trừ thời gian buff vật phẩm; điểm đói hồi dần khi nghỉ ngơi (không đánh trong rest_delay giây và đứng yên).
func _hunger_tick(delta: float) -> void:
	var pd := Game.pd
	pd.tick_item_buffs(delta)
	_hunger_warn_cd = maxf(0.0, _hunger_warn_cd - delta)
	if not pd.hunger_enabled():
		return
	_rest_t += delta
	if _rest_t >= pd.hunger_num("rest_delay", 3.0) and not moving and pd.hunger_now() < pd.hunger_max():
		pd.add_hunger(pd.hunger_num("rest_regen", 0.5) * delta)


## Hết đói thì không đánh quái được: báo (không quá 1 lần mỗi 4 giây).
func _hunger_warn() -> void:
	if _hunger_warn_cd > 0.0:
		return
	_hunger_warn_cd = 4.0
	Game.msg("Bạn quá đói nên không thể đánh quái! Hãy nghỉ ngơi một lát hoặc ăn thứ gì đó.", Color(1.0, 0.7, 0.4))


func _regen(delta: float) -> void:
	_regen_t += delta
	if _regen_t < 1.0:
		return
	_regen_t -= 1.0
	var pd := Game.pd
	if pd.hp >= pd.max_hp() and pd.mp >= pd.max_mp():
		_regen_hp_frac = 0.0
		_regen_mp_frac = 0.0
		return
	# hp_regen_pct / mp_regen_pct là % tối đa MỖI regen_interval giây; mỗi giây hồi 1/regen_interval phần đó, cộng dồn phần lẻ
	var period := pd.regen_interval()
	_regen_hp_frac += float(pd.max_hp()) * pd.hp_regen_pct() / 100.0 / period
	_regen_mp_frac += float(pd.max_mp()) * pd.mp_regen_pct() / 100.0 / period
	var hp_gain := int(_regen_hp_frac)
	var mp_gain := int(_regen_mp_frac)
	_regen_hp_frac -= float(hp_gain)
	_regen_mp_frac -= float(mp_gain)
	if hp_gain > 0 or mp_gain > 0:
		pd.heal(hp_gain, mp_gain)


func _auto_move() -> Vector2:
	if pending_npc != null:
		if not is_instance_valid(pending_npc):
			pending_npc = null
		else:
			var to_n := pending_npc.global_position - global_position
			if to_n.length() <= float(DB.cfg("interact_range", 56)) * 0.8:
				var n := pending_npc
				pending_npc = null
				_talk(n)
				return Vector2.ZERO
			return to_n.normalized() * current_speed()
	if auto_chase and _target_valid():
		var to_t := target.global_position - global_position
		if to_t.length() > _basic_range() * 0.85:
			return to_t.normalized() * current_speed()
		return Vector2.ZERO
	if move_target != null:
		var mt: Vector2 = move_target
		var to_p: Vector2 = mt - global_position
		if to_p.length() < 6.0:
			move_target = null
			return Vector2.ZERO
		return to_p.normalized() * current_speed()
	return _auto_loot_move()


# ------------------------------------------------------------------ Auto (tự đánh / tự nhặt / tự dùng kỹ năng)
## Auto đánh: không có mục tiêu thì chọn quái gần nhất rồi bật đuổi đánh (đánh thường do _combat đảm nhiệm).
## Quái đang áp sát (contact_radius) được ưu tiên hơn việc đi nhặt đồ; không thì nhặt đồ trước rồi mới tìm quái tiếp.
func _auto_tick(delta: float) -> void:
	_auto_scan_t -= delta
	if _auto_scan_t > 0.0:
		return
	_auto_scan_t = 0.2
	if _auto_pause > 0.0 or pending_npc != null or move_target != null or is_mounted():
		return
	if not AutoPlay.flag("attack") or Game.pd.hunger_empty():
		return
	# Map an toàn (làng) chặn Auto đánh — trừ khi có bù nhìn tập luyện ở gần để luyện.
	if Game.world != null and Game.world.is_safe() and not Game.world.dummy_near(global_position, 320.0):
		return
	if not _target_valid():
		var near := _nearest_monster(AutoPlay.num("contact_radius", 160.0))
		if near == null and AutoPlay.next_loot(self, true) != null:
			return
		set_target(near if near != null else _nearest_monster(AutoPlay.num("aggro_radius", 300.0)))
	if _target_valid():
		auto_chase = true


## Auto nhặt: đi thẳng tới món đáng nhặt gần nhất. Đi quá loot_stuck_seconds giây mà chưa nhặt được (kẹt tường...) thì bỏ qua món đó.
func _auto_loot_move() -> Vector2:
	if _auto_pause > 0.0 or not AutoPlay.flag("pickup"):
		_loot_goal = null
		return Vector2.ZERO
	var l := _loot_goal
	if l == null or not is_instance_valid(l) or not l.auto_ready():
		l = AutoPlay.next_loot(self)
		_loot_walk_t = 0.0
		_loot_goal = l
	if l == null:
		return Vector2.ZERO
	_loot_walk_t += get_physics_process_delta_time()
	if _loot_walk_t > AutoPlay.num("loot_stuck_seconds", 5.0):
		l.auto_skip = true
		_loot_goal = null
		return Vector2.ZERO
	var to_l := l.global_position - global_position
	if to_l.length() < 4.0:
		return Vector2.ZERO
	return to_l.normalized() * current_speed()


## Tự dùng bình HP / MP khi xuống dưới ngưỡng % người chơi đặt. Cách nhau ít nhất potion_interval giây; hết bình thì báo một lần.
func _auto_potions(delta: float) -> void:
	var pd := Game.pd
	if pd == null:
		return
	for kind in ["hp", "mp"]:
		_potion_cd[kind] = maxf(0.0, float(_potion_cd[kind]) - delta)
		if not AutoPlay.flag("potion_" + kind) or float(_potion_cd[kind]) > 0.0 or pd.potion_wait(kind) > 0.0:
			continue  # tắt, hoặc đang trong thời gian hồi (khoảng cách giữa hai lần Auto uống / hồi chiêu của bình)
		var cur := pd.hp if kind == "hp" else pd.mp
		var top := pd.max_hp() if kind == "hp" else pd.max_mp()
		if top <= 0 or cur * 100 >= AutoPlay.potion_pct(kind) * top:
			_potion_empty[kind] = false  # đã đủ máu / mana: lần thấp tiếp theo sẽ báo lại nếu hết bình
			continue
		var idx := find_potion(kind)
		if idx < 0:
			if not bool(_potion_empty[kind]):
				_potion_empty[kind] = true
				Game.msg("Hết bình %s, Auto không tự uống được." % ("máu" if kind == "hp" else "mana"), Color(1.0, 0.7, 0.5))
			continue
		pd.use_item(idx)
		_potion_cd[kind] = AutoPlay.num("potion_interval", 1.0)


func _buff_active(sid: String) -> bool:
	var b: Dictionary = buffs.get(str(DB.skills.get(sid, {}).get("stat", "atk")), {})
	return not b.is_empty() and float(b.get("time", 0.0)) > 1.0


## Tự dùng kỹ năng (mỗi skill_tick giây tung tối đa một kỹ năng): buff / hồi máu trước (theo ô bật từng kỹ năng), rồi kỹ năng tấn công
## (khi bật "Tự dùng kỹ năng tấn công" và đang có mục tiêu). Không chạy khi đang cưỡi thú hoặc ở khu an toàn.
func _auto_skills(delta: float) -> void:
	_auto_skill_t -= delta
	if _auto_skill_t > 0.0:
		return
	_auto_skill_t = AutoPlay.num("skill_tick", 0.25)
	if dead or Game.pd == null or is_mounted():
		return
	if Game.world != null and Game.world.is_safe() and not Game.world.dummy_near(global_position, 320.0):
		return
	var ids := AutoPlay.skill_ids()
	if ids.is_empty():
		return
	var engaged := _target_valid() or _nearest_monster(AutoPlay.num("aggro_radius", 300.0) + 80.0) != null
	for pass_i in 2:
		for sid in ids:
			var key := str(sid)
			if not AutoPlay.skill_enabled(key):
				continue
			var role := AutoPlay.skill_role(key)
			if pass_i == 0:
				if role == "buff":
					if not engaged or _buff_active(key):
						continue
				elif role == "heal":
					if hp_ratio() > AutoPlay.num("heal_below", 0.6):
						continue
				else:
					continue
			elif role != "attack" or not AutoPlay.flag("skills") or not _target_valid():
				continue
			if use_skill_id(key, true):
				return


# ------------------------------------------------------------------ mục tiêu
func _target_valid() -> bool:
	return target != null and is_instance_valid(target) and not target.dead


func _validate_target() -> void:
	if selected_npc != null and (not is_instance_valid(selected_npc) or selected_npc.global_position.distance_to(global_position) > 420.0):
		select_npc(null)
	if target == null:
		return
	if not _target_valid() or target.global_position.distance_to(global_position) > 420.0:
		set_target(null)
		auto_chase = false


func set_target(t: Monster) -> void:
	if target != null and is_instance_valid(target):
		target.targeted = false
	target = t
	if t != null:
		t.targeted = true
		if selected_npc != null:
			select_npc(null)  # chọn quái thì bỏ chọn NPC (mỗi lúc chỉ một mục tiêu)
	target_changed.emit(t)


## Chọn NPC làm mục tiêu (vòng chọn dưới chân, chưa nói chuyện). null = bỏ chọn. Chọn NPC thì bỏ chọn quái và dừng đuổi đánh.
func select_npc(n: NPC) -> void:
	if selected_npc != null and is_instance_valid(selected_npc):
		selected_npc.targeted = false
		selected_npc.queue_redraw()
	selected_npc = n
	if n != null:
		n.targeted = true
		n.queue_redraw()
		auto_chase = false
		if target != null:
			set_target(null)


func _nearest_monster(radius: float) -> Monster:
	var best: Monster = null
	var best_d := radius
	for m in get_tree().get_nodes_in_group("monsters"):
		if m.dead:
			continue
		var d: float = m.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = m
	return best


func cycle_target() -> void:
	var list: Array = []
	for m in get_tree().get_nodes_in_group("monsters"):
		if not m.dead and m.global_position.distance_to(global_position) <= 320.0:
			list.append(m)
	if list.is_empty():
		set_target(null)
		return
	list.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_to(global_position) < b.global_position.distance_to(global_position))
	var idx := list.find(target)
	set_target(list[(idx + 1) % list.size()])


## Lướt thẳng tới điểm dest trong duration giây (gọi từ SkillExec). Tường vẫn chặn đường lướt.
func dash_to(dest: Vector2, duration: float) -> void:
	var d := maxf(0.05, duration)
	var to := dest - global_position
	if to.length() < 1.0:
		return
	set_facing_from(to)
	_dash_vel = to / d
	_dash_t = d
	move_target = null
	auto_chase = false


func is_dashing() -> bool:
	return _dash_t > 0.0


## Mục tiêu cho kỹ năng: mục tiêu đang chọn nếu trong tầm, không thì quái gần nhất trong tầm (và chọn nó).
func skill_target(reach: float) -> Monster:
	if _target_valid() and target.global_position.distance_to(global_position) <= reach:
		return target
	var t := _nearest_monster(reach)
	if t != null:
		set_target(t)
	return t


# ------------------------------------------------------------------ kỹ năng di chuyển (Shift)
func movement_def() -> Dictionary:
	return Game.pd.class_def().get("movement", {})


func movement_cooldown_ratio() -> float:
	var total := float(movement_def().get("cooldown", 1.0))
	return clampf(move_cd / maxf(0.01, total), 0.0, 1.0)


## Hướng "phía trước": đang giữ phím / joystick hướng nào thì đi theo hướng đó, không thì theo hướng đang quay mặt.
func _movement_dir() -> Vector2:
	var dir := Vector2.ZERO
	if not Game.ui_blocking:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if dir.length() < 0.1 and joystick.length() > 0.1:
			dir = joystick
	if dir.length() < 0.1:
		dir = face_vec
	return dir.normalized()


## Dùng kỹ năng di chuyển của lớp: "dash" lướt ngắn, "sprint" chạy cực nhanh (có tàn ảnh), "teleport" dịch chuyển tức thời.
## Trả về true nếu đã dùng (tốn MP và bắt đầu hồi chiêu); lướt / nước rút vẫn bị tường chặn như đi bình thường.
func use_movement() -> bool:
	if dead or Game.ui_blocking:
		return false
	var m := movement_def()
	if m.is_empty() or is_dashing() or move_cd > 0.0:
		return false
	var need_lv := int(m.get("unlock_level", 1))
	if Game.pd.level < need_lv:
		Game.msg("Cần cấp %d để dùng %s" % [need_lv, str(m.get("name", "kỹ năng di chuyển"))], Color(1.0, 0.7, 0.5))
		return false
	var cost := 0 if Game.cheat("inf_mp") else int(m.get("mp", 0))
	if Game.pd.mp < cost:
		Game.msg("Không đủ MP", Color(0.6, 0.7, 1.0))
		return false
	var dir := _movement_dir()
	var kind := str(m.get("kind", "dash"))
	var dist := float(m.get("distance", 100.0))
	var col := Color.from_string(str(m.get("color", "#ffffff")), Color.WHITE)
	var from := global_position
	var world := Game.world
	if kind == "teleport":
		var dest := _teleport_dest(dir, dist)
		if dest.distance_to(from) < 16.0:
			Game.msg("Phía trước bị chặn", Color(1.0, 0.7, 0.5))
			return false
		dismount()
		set_facing_from(dir)
		_add_ghost(0.45)
		global_position = dest
		velocity = Vector2.ZERO
		move_target = null
		auto_chase = false
		world.spawn_effect("ring", from, 30.0, col, 0.35)
		world.spawn_effect("ring", dest, 36.0, col, 0.4)
		world.spawn_effect("hit", dest + Vector2(0, -head_height() * 0.4), 28.0, col, 0.3)
	else:
		var dur := maxf(0.05, float(m.get("duration", 0.15)))
		dismount()
		dash_to(from + dir * dist, dur)
		_ghosting = true
		_ghost_t = 0.0
		var a := center_pos()
		var b := a + dir * dist
		world.spawn_effect("ring", from, 20.0 if kind == "dash" else 26.0, col, 0.28)
		world.spawn_beam(a, b, col, 5.0 if kind == "dash" else 4.0, dur + 0.15)
		if kind == "sprint":  # thêm hai vệt gió hai bên cho cảm giác tốc độ
			var side := Vector2(-dir.y, dir.x) * 9.0
			world.spawn_beam(a + side, b + side, col, 2.0, dur + 0.1)
			world.spawn_beam(a - side, b - side, col, 2.0, dur + 0.1)
	_inv_t = maxf(_inv_t, float(m.get("invuln", 0.0)))
	move_cd = 0.0 if Game.cheat("no_cd") else float(m.get("cooldown", 1.0))
	if cost > 0:
		Game.pd.mp -= cost
		Game.pd.stats_changed.emit()
	return true


## Điểm xa nhất theo hướng dir (tối đa dist px) mà không xuyên qua vật cản; dừng cách tường một chút. Không đi được thì trả về vị trí hiện tại.
func _teleport_dest(dir: Vector2, dist: float) -> Vector2:
	var world := Game.world
	var perp := Vector2(-dir.y, dir.x) * 6.0
	var last := global_position
	var d := 8.0
	while d <= dist:
		var cand := global_position + dir * d
		if world.is_solid_at(cand) or world.is_solid_at(cand + dir * 7.0) or world.is_solid_at(cand + perp) or world.is_solid_at(cand - perp):
			break
		last = cand
		d += 8.0
	return last


func _add_ghost(life: float) -> void:
	_ghosts.append({"pos": global_position, "face": facing, "life": life, "max": life})
	if _ghosts.size() > 24:
		_ghosts.remove_at(0)


func _draw_ghosts() -> void:
	if _ghosts.is_empty():
		return
	for g in _ghosts:
		var off: Vector2 = (g["pos"] as Vector2) - global_position
		var a := 0.5 * clampf(float(g["life"]) / maxf(0.01, float(g["max"])), 0.0, 1.0)
		draw_set_transform(off, 0.0, Vector2.ONE)
		if not _draw_sprite_body(int(g["face"]), anim_time, true, false, a):
			draw_circle(Vector2(0, -body_size), body_size, Color(body_color.lightened(0.35), a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _process(delta: float) -> void:
	super._process(delta)
	if mount_anim != "":
		mount_anim_t += delta
		if mount_anim_t >= _mount_anim_len:
			mount_anim = ""
	for i in range(_ghosts.size() - 1, -1, -1):
		_ghosts[i]["life"] = float(_ghosts[i]["life"]) - delta
		if float(_ghosts[i]["life"]) <= 0.0:
			_ghosts.remove_at(i)


# ------------------------------------------------------------------ chiến đấu
func _combat() -> void:
	var held := attack_held or Input.is_action_pressed("attack")
	if Game.pd.hunger_empty():  # hết đói: không đánh thường, không đuổi đánh
		if held or auto_chase:
			auto_chase = false
			_hunger_warn()
		return
	if held and not _target_valid():
		set_target(_nearest_monster(240.0))
	if held and _target_valid():
		auto_chase = true
	if not _target_valid():
		return
	var wants := held or (auto_chase and bool(DB.cfg("auto_attack_when_target", true)))
	if wants and attack_cd <= 0.0:
		if target.global_position.distance_to(global_position) <= _basic_range():
			dismount()  # đánh thường thì tự xuống thú
			_basic_attack()


func try_attack_once() -> void:
	## Dùng cho nút đánh trên màn hình cảm ứng: chọn quái gần nhất và bắt đầu đánh.
	if not _target_valid():
		set_target(_nearest_monster(240.0))
	if _target_valid():
		auto_chase = true


func _basic_attack() -> void:
	Game.pd.spend_hunger(Game.pd.hunger_num("per_attack", 0.1))
	_rest_t = 0.0
	var a: Dictionary = Game.pd.class_def().get("attack", {})
	attack_cd = float(a.get("cooldown", 0.6))
	var col := Color.from_string(str(a.get("color", "#ffffff")), Color.WHITE)
	set_facing_from(target.global_position - global_position)
	if str(a.get("kind", "melee")) == "melee":
		deal_damage_to(target, 1.0)
		Game.world.spawn_effect("slash", center_pos() + face_vec * 18.0, 22.0, col, 0.18, face_vec)
	else:
		_fire(face_vec if target == null else target.center_pos() - center_pos(), float(a.get("speed", 300)), float(a.get("range", 160)) + 40.0, 1.0, 0, col)


func _fire(dir: Vector2, speed: float, reach: float, mult: float, pierce: int, col: Color) -> void:
	var p := Projectile.new()
	Game.world.add_projectile(p)
	p.setup(center_pos(), dir, speed, reach, mult, pierce, col)


## Gây sát thương lên quái, trả về lượng sát thương đã gây (0 nếu không đánh được).
## opts (kỹ năng cấp 10): "force_crit" chắc chắn chí mạng, "crit_add" cộng tỉ lệ chí mạng (0.5 = +50%),
## "crit_dmg_add" cộng hệ số sát thương chí mạng (0.5 = +50%).
func deal_damage_to(m: Monster, mult: float, can_crit: bool = true, opts: Dictionary = {}) -> int:
	if m == null or not is_instance_valid(m) or m.dead:
		return 0
	var pd := Game.pd
	var chance := pd.crit_chance() + float(opts.get("crit_add", 0.0))
	if bool(opts.get("force_crit", false)):
		chance = 2.0
	var crit_mult := pd.crit_multiplier() + float(opts.get("crit_dmg_add", 0.0))
	# Sát thương % của trang bị nhân vào mọi đòn; chí mạng / sát thương chí mạng cũng lấy từ trang bị.
	var res := Game.calc_damage(get_attack(), m.get_defense(), mult * pd.dmg_mult() * Game.cheat_num("dmg_x"), can_crit, chance, crit_mult)
	var amount := int(res["amount"])
	if Game.cheat("one_hit") and not m.is_dummy:
		amount = maxi(amount, m.hp)  # bù nhìn không bị "giết 1 đòn": vẫn hiện đúng số sát thương thật
	m.take_damage(amount, bool(res["crit"]), self)
	# Sát thương chuẩn từ đá Ngọc ánh sáng / Ngọc bóng tối: kèm theo mỗi đòn, bỏ qua giáp, không chí mạng, không bị cheat dmg_x nhân.
	var light := int(pd.gear_stat("light_dmg"))
	var dark := int(pd.gear_stat("dark_dmg"))
	if not m.dead:
		if light > 0:
			m.take_true_damage(light, Color(1.0, 0.95, 0.55))
		if dark > 0 and not m.dead:
			m.take_true_damage(dark, Color(0.72, 0.5, 1.0))
	return amount


## Làm chậm lên người chơi giảm theo "Kháng hiệu ứng" (cả mức làm chậm lẫn thời gian).
func apply_slow(pct: float, duration: float) -> void:
	var keep := 1.0 - Game.pd.effect_resist()
	super.apply_slow(pct * keep, duration * keep)


## Hồi sinh tại vị trí pos (phó bản phòng thủ): đầy máu / mana, bất tử vài giây.
func revive_at(pos: Vector2, hp_frac: float = 1.0, mp_frac: float = 1.0, invincible: float = 3.0) -> void:
	dead = false
	global_position = pos
	velocity = Vector2.ZERO
	_dash_t = 0.0
	_inv_t = invincible
	move_target = null
	end_death_state()
	Game.dying = false
	Game.pd.hp = maxi(1, int(float(Game.pd.max_hp()) * hp_frac))
	Game.pd.mp = int(float(Game.pd.max_mp()) * mp_frac)
	Game.pd.stats_changed.emit()
	if camera != null:
		camera.reset_smoothing()
	HealFx.play("revive", self)


func take_damage(amount: int, _crit: bool = false, source: Node = null) -> void:
	if dead:
		return
	var pd := Game.pd
	if Game.cheat("god") or _inv_t > 0.0:
		return
	if randf() < pd.dodge_chance():
		Game.world.spawn_text(center_pos() + Vector2(0, -10), "Né!", Color(0.7, 0.95, 1.0), 14)
		return
	amount = maxi(1, int(round(float(amount) * (1.0 - pd.dmg_reduction()) * (1.0 - pd.guard_buff()))))
	if Game.story_active:
		amount = mini(amount, maxi(0, pd.hp - 1))  # cảnh cốt truyện: không để người chơi chết ngoài kịch bản
		if amount <= 0:
			return
	pd.hp -= amount
	if source != null and is_instance_valid(source) and source is Monster:
		_last_killer = {"src": source, "ms": Time.get_ticks_msec()}
	flash_timer = 0.15
	mount_play("hurt")
	Game.world.spawn_text(center_pos() + Vector2(0, -10), "-%d" % amount, Color(1.0, 0.35, 0.35), 14)
	pd.stats_changed.emit()
	if pd.hp <= 0:
		pd.hp = 0
		dead = true
		pd.mounted = false
		_start_death(source)


## Trong túi có vật phẩm hồi sinh: tự dùng nếu Auto > "Tự dùng vật phẩm hồi sinh" đang bật, không thì hỏi người chơi (có đếm ngược,
## hết giờ coi như không dùng). Trả về true nếu đã hồi sinh ngay tại chỗ gục, khi đó bỏ qua cảnh gục và hình phạt.
func _offer_revive() -> bool:
	var pd := Game.pd
	var use := AutoPlay.flag("revive")
	if not use:
		var hud_node := Game.hud as HUD
		if hud_node == null or hud_node.root == null:
			return false
		var first := pd.find_revive_item()
		if first < 0:
			return false
		var item_id := str((pd.inventory[first] as Dictionary)["id"])
		var total := 0
		for s in pd.inventory:
			if s != null and ItemEffects.is_revive(DB.item(str((s as Dictionary)["id"]))):
				total += int((s as Dictionary).get("count", 1))
		Game.dying = true
		var dlg := ReviveDialog.new()
		hud_node.root.add_child(dlg)
		dlg.setup(DB.item_name(item_id), total, float(ItemEffects.config().get("revive_prompt_seconds", 12.0)))
		use = await dlg.chosen
		dlg.queue_free()
	if not use or not is_inside_tree():
		return false
	var idx := pd.find_revive_item()
	if idx < 0:
		return false
	var rid := str((pd.inventory[idx] as Dictionary)["id"])
	var rp := ItemEffects.revive_params(DB.item(rid))
	pd.remove_at(idx, 1)
	revive_at(global_position, float(rp["hp"]), float(rp["mp"]), float(rp["invincible"]))
	Game.msg("Bạn đã hồi sinh ngay tại chỗ nhờ %s!" % DB.item_name(rid), Color(1.0, 0.9, 0.5))
	Game.world.spawn_effect("ring", global_position, 60.0, Color(1.0, 0.9, 0.5), 0.7)
	Game.world.spawn_text(center_pos() + Vector2(0, -24), "HỒI SINH!", Color(1.0, 0.9, 0.5), 18)
	return true


# ------------------------------------------------------------------ cảnh gục (xem DeathScenes / DeathScene)
## Bắt đầu cảnh gục: chọn cảnh theo kẻ hạ gục / map, phát hoạt ảnh + cut scene, xong thì hồi sinh (Game.handle_player_death).
## Không có cảnh nào phù hợp (hoặc tắt "enabled" trong data/death_scenes.json): giữ cách cũ, chờ 0.8 giây rồi hồi sinh.
func _start_death(source: Node) -> void:
	var can_revive := Game.pd.find_revive_item() >= 0  # có vật phẩm hồi sinh: chạy hoạt ảnh gục xong mới hỏi
	var src: Node = source
	if src == null or not is_instance_valid(src):
		var ls: Variant = _last_killer.get("src", null)
		if ls != null and is_instance_valid(ls) and Time.get_ticks_msec() - int(_last_killer.get("ms", 0)) < 6000:
			src = ls as Node
	var info := DeathScenes.killer_info(src)
	var hud_node := Game.hud as HUD
	var sid := ""
	var sdef: Dictionary = {}
	if DeathScenes.enabled() and hud_node != null and hud_node.root != null:
		var picked := DeathScenes.pick(info)
		sid = str(picked["id"])
		sdef = picked["def"]
	Game.dying = true
	if sid == "":
		if can_revive:
			await _plain_death_anim(REVIVE_PRELUDE)
			if not is_inside_tree() or not dead:
				return
			if await _offer_revive():
				return
		await get_tree().create_timer(0.8).timeout
		if is_inside_tree():
			Game.handle_player_death()
		return
	var lite := bool(info.get("dungeon", false))
	var sc := DeathScene.new()
	hud_node.root.add_child(sc)
	sc.setup(self, sid, sdef, info, lite, false, can_revive)  # cảnh thường: DeathScene tự hỏi hồi sinh sau hoạt ảnh gục (pha REVIVE)
	if lite:  # phó bản: hồi sinh tại chỗ theo đồng hồ của DefenseMode, cảnh chỉ là hoạt ảnh + tiêu đề
		if can_revive:
			await get_tree().create_timer(REVIVE_PRELUDE).timeout
			if not is_inside_tree() or not dead:
				return
			if await _offer_revive():
				return
		await get_tree().create_timer(0.8).timeout
		if is_inside_tree():
			Game.handle_player_death()
	else:
		sc.finished.connect(Game.handle_player_death, CONNECT_ONE_SHOT)


## Không có cảnh gục: tự phát hoạt ảnh ngã quỵ ngắn (không ai cập nhật death_t nên tự tăng ở đây).
func _plain_death_anim(secs: float) -> void:
	begin_death("collapse", secs, {}, global_position, false)
	var t := 0.0
	while t < secs and is_inside_tree() and dead:
		await get_tree().process_frame
		t += get_process_delta_time()
		death_t = t


## DeathScene gọi khi hoạt ảnh gục xong: hỏi (hoặc tự dùng nếu bật Auto) vật phẩm hồi sinh. Không chờ ở đây:
## revive_pending về false khi người chơi đã chọn xong. Dùng thì dead = false (cảnh gục tự dọn), không dùng thì cảnh chạy tiếp.
func begin_revive_offer() -> void:
	if revive_pending:
		return
	revive_pending = true
	_run_revive_offer()


func _run_revive_offer() -> void:
	await _offer_revive()
	revive_pending = false


## Bắt đầu hoạt ảnh gục. anim: collapse / knockback / spin / fade / shatter / none. sprite: hình gục riêng (rỗng = dùng hoạt ảnh hình học).
func begin_death(anim: String, dur: float, sprite: Dictionary, from_pos: Vector2, has_from: bool) -> void:
	var dir := Vector2.ZERO
	if has_from:
		dir = (global_position - from_pos).normalized()
	if dir == Vector2.ZERO:
		dir = -face_vec
	if dir == Vector2.ZERO:
		dir = Vector2.LEFT
	velocity = Vector2.ZERO
	moving = false
	move_target = null
	if target != null:
		set_target(null)
	_death = {"anim": anim, "dur": maxf(0.3, dur), "sprite": sprite, "sign": 1.0 if randi() % 2 == 0 else -1.0, "dir": dir}
	death_t = 0.0


func death_anim() -> String:
	return str(_death.get("anim", ""))


func end_death_state() -> void:
	_death.clear()
	death_t = 0.0
	modulate.a = 1.0


## Kết thúc xem thử cảnh gục từ bảng GM: người chơi đứng dậy như chưa có gì.
func end_death_preview() -> void:
	end_death_state()
	dead = false


func _death_pose() -> Dictionary:
	if _death.is_empty():
		return {}
	var p := DeathScenes.pose(str(_death["anim"]), death_t, float(_death["dur"]), float(_death["sign"]), _death["dir"])
	p["sprite"] = _death["sprite"]
	p["t"] = death_t
	return p


# ------------------------------------------------------------------ kỹ năng
func skill_id_at(slot: int) -> String:
	var bar: Array = Game.pd.hotbar()
	return str(bar[slot]) if slot >= 0 and slot < bar.size() else ""


func skill_cooldown_ratio(skill_id: String) -> float:
	var total := float(DB.skills.get(skill_id, {}).get("cooldown", 1.0))
	return clampf(float(skill_cd.get(skill_id, 0.0)) / maxf(0.01, total), 0.0, 1.0)


func use_skill(slot: int) -> bool:
	if dead or Game.ui_blocking:
		return false
	return use_skill_id(skill_id_at(slot), false)


## Dùng kỹ năng theo id (không cần nằm trên thanh phím). quiet = true (Auto): thất bại thì không báo gì vào nhật ký.
func use_skill_id(sid: String, quiet: bool = false) -> bool:
	if dead or sid == "":
		return false
	var s: Dictionary = DB.skills.get(sid, {})
	if s.is_empty():
		return false
	if Game.pd.level < int(s.get("unlock_level", 1)):
		if not quiet:
			Game.msg("Cần cấp %d để dùng %s" % [int(s.get("unlock_level", 1)), s.get("name", sid)], Color(1.0, 0.7, 0.5))
		return false
	if float(skill_cd.get(sid, 0.0)) > 0.0:
		return false
	var cost := 0 if Game.cheat("inf_mp") else int(s.get("mp", 0))
	if Game.pd.mp < cost:
		if not quiet:
			Game.msg("Không đủ MP", Color(0.6, 0.7, 1.0))
		return false
	if str(s.get("kind", "")) == "passive":
		if not quiet:
			Game.msg("%s là kỹ năng bị động, luôn có hiệu lực" % s.get("name", sid), Color(0.8, 0.9, 1.0))
		return false
	var offensive := not (str(s.get("kind", "")) in ["buff", "heal"])
	if offensive and Game.pd.hunger_empty():  # hết đói: kỹ năng tấn công bị chặn (buff / hồi máu vẫn dùng được)
		if not quiet:
			_hunger_warn()
		return false
	dismount()  # dùng kỹ năng thì tự xuống thú
	if not _cast(s, sid):
		return false
	if offensive:
		Game.pd.spend_hunger(Game.pd.hunger_num("per_skill", 0.4))
		_rest_t = 0.0
	Game.pd.mp -= cost
	skill_cd[sid] = 0.0 if Game.cheat("no_cd") else float(s.get("cooldown", 1.0))
	Game.pd.stats_changed.emit()
	return true


## Tung kỹ năng. Buff / hồi máu xử lý ngay tại đây; mọi kỹ năng tấn công do SkillExec đảm nhiệm.
func _cast(s: Dictionary, sid: String) -> bool:
	var col := Color.from_string(str(s.get("color", "#ffffff")), Color.WHITE)
	var world := Game.world
	match str(s.get("kind", "")):
		"buff":
			apply_buff(str(s.get("stat", "atk")), float(s.get("amount", 0.2)), float(s.get("duration", 10.0)))
			world.spawn_effect("ring", global_position, 34.0, col, 0.4)
			world.spawn_text(center_pos() + Vector2(0, -16), str(s.get("name", "")), col, 13)
			return true
		"heal":
			var amount := int(float(Game.pd.max_hp()) * float(s.get("heal_pct", 0.3)))
			Game.pd.heal(amount, 0)
			if SkillFx.has(sid, "cast"):  # kỹ năng có ảnh riêng (assets/effects/skills/<id>/cast.png) thì dùng ảnh đó
				SkillFx.play(sid, "cast", center_pos(), Vector2.RIGHT, 0.0, self)
			else:
				HealFx.play("heal", self, col)
			world.spawn_text(center_pos() + Vector2(0, -16), "+%d" % amount, Color(0.5, 1.0, 0.5), 15)
			return true
	return SkillExec.start(self, sid)


# ------------------------------------------------------------------ bình thuốc / tương tác
## Vị trí (chỉ số trong túi) của bình hồi "hp" / "mp" đầu tiên; -1 nếu hết.
func find_potion(kind: String) -> int:
	var pd := Game.pd
	for i in pd.inventory.size():
		var s: Variant = pd.inventory[i]
		if s == null:
			continue
		var def: Dictionary = DB.item(str(s["id"]))
		if str(def.get("type", "")) == "consumable" and float(def.get("effect", {}).get(kind, 0)) > 0.0:
			return i
	return -1


func use_potion(kind: String) -> bool:
	var i := find_potion(kind)
	if i >= 0:
		return Game.pd.use_item(i)
	Game.msg("Hết bình %s" % ("máu" if kind == "hp" else "mana"), Color(1.0, 0.7, 0.5))
	return false


func _nearest_npc(radius: float) -> NPC:
	var best: NPC = null
	var best_d := radius
	for n in get_tree().get_nodes_in_group("npcs"):
		var d: float = n.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func try_interact() -> void:
	var rng := float(DB.cfg("interact_range", 56))
	var n: NPC = null
	if selected_npc != null and is_instance_valid(selected_npc) and selected_npc.global_position.distance_to(global_position) <= rng:
		n = selected_npc  # NPC đang chọn (nếu đứng đủ gần) được ưu tiên hơn NPC gần nhất
	else:
		n = _nearest_npc(rng)
	if n != null:
		_talk(n)


func _talk(n: NPC) -> void:
	move_target = null
	auto_chase = false
	Game.world.talk_to_npc(n)


# ------------------------------------------------------------------ nhập liệu
func _unhandled_input(event: InputEvent) -> void:
	if Game.ui_blocking or dead or Game.story_active:
		return
	for i in 5:
		if event.is_action_pressed("skill_%d" % (i + 1)):
			use_skill(i)
			return
	if event.is_action_pressed("interact"):
		try_interact()
	elif event.is_action_pressed("potion_hp"):
		use_potion("hp")
	elif event.is_action_pressed("potion_mp"):
		use_potion("mp")
	elif event.is_action_pressed("target_next"):
		cycle_target()
	elif event.is_action_pressed("dash"):
		use_movement()
	elif event.is_action_pressed("mount"):
		toggle_mount()
	elif event.is_action_pressed("pet_summon"):
		Game.pd.toggle_pet()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(get_global_mouse_position(), event.double_click)


## Bấm chuột / chạm vào thế giới. Click một lần vào quái hoặc NPC chỉ CHỌN (vòng chọn); double click mới tương tác
## (quái: đuổi và đánh, NPC: đi tới và nói chuyện). Đặt config "double_click_interact": false để quay về kiểu cũ (click một lần là tương tác).
func _click(world_pos: Vector2, double: bool = false) -> void:
	var act := double or not bool(DB.cfg("double_click_interact", true))
	var best: Monster = null
	var best_d := 30.0
	for m in get_tree().get_nodes_in_group("monsters"):
		if m.dead:
			continue
		var d: float = m.center_pos().distance_to(world_pos)
		if d < best_d:
			best_d = d
			best = m
	if best != null:
		pending_npc = null
		set_target(best)
		if act:
			auto_chase = true
			move_target = null
		return
	var best_n: NPC = null
	best_d = 30.0
	for n in get_tree().get_nodes_in_group("npcs"):
		var dn: float = n.center_pos().distance_to(world_pos)
		if dn < best_d:
			best_d = dn
			best_n = n
	if best_n != null:
		pending_npc = null
		select_npc(best_n)
		if act:
			pending_npc = best_n
			move_target = null
			auto_chase = false
		return
	if bool(DB.cfg("click_to_move", true)):
		move_target = world_pos
		auto_chase = false
		pending_npc = null
