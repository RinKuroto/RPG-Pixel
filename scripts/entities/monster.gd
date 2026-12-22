class_name Monster
extends Actor
## Quái vật: đi lang thang quanh chỗ sinh, đuổi theo khi người chơi lại gần hoặc bị đánh,
## quay về khi người chơi đi quá xa. Chết thì rơi vàng / vật phẩm và cho kinh nghiệm.
##
## Có 3 hạng (rank):
##   normal  quái thường, sinh từ Spawner.
##   elite   quái Tinh Anh: sinh ngẫu nhiên từ xác quái thường (xem World.try_spawn_elite),
##           chỉ số và phần thưởng cao hơn, có kỹ năng, tự biến mất nếu không ai đánh.
##   chieftain  quái Thủ lĩnh: xuất hiện từ xác Tinh Anh khi hạ rất nhiều Tinh Anh trong một map
##           (xem World.on_elite_killed), mạnh gần bằng Boss, có tên / màu / kỹ năng riêng cho từng loài.
##   boss    đặt bằng Spawner trong map (đặt "rank": "boss" trong monsters.json), có kỹ năng riêng,
##           nổi cuồng khi gần hết máu, hồi sinh theo giờ thật (lưu trong file save).
## Quái triệu hồi (summon) là quái thường do Boss gọi ra: ít thưởng, tự biến mất khi Boss chết.

enum State { IDLE, CHASE, RETURN, MARCH, PATROL }

const RANK_COLORS := {
	"normal": Color(1.0, 0.92, 0.92),
	"elite": Color(1.0, 0.82, 0.25),
	"chieftain": Color(0.78, 0.5, 1.0),
	"boss": Color(1.0, 0.45, 0.28),
}

var monster_id: String = ""
var def: Dictionary = {}
var rank: String = "normal"
var summoned: bool = false
var summoner: Monster = null
var skills: MonsterSkills = null
var level: int = 1
var max_hp: int = 1
var hp: int = 1
var atk: float = 1.0
var defense_val: float = 0.0
var speed: float = 50.0
var home: Vector2 = Vector2.ZERO
var spawner: Node = null
var state: State = State.IDLE
var aggro: bool = false

var _attack_timer: float = 0.0
var _wander_target: Vector2 = Vector2.ZERO
var _has_wander: bool = false
var _wander_wait: float = 1.0
var _wander_t: float = 0.0
var _emerge_t: float = 0.0  ## đang trồi lên: đứng yên, chưa tấn công
var roaming: bool = false  ## Boss ngẫu nhiên: đi tuần khắp map, săn người chơi, không về chỗ sinh (xem RoamingBosses)
var npc_form: bool = false  ## Boss do NPC hóa thân: đuổi đánh tới cùng, không bỏ cuộc (xem NpcForm)
var npc_form_of: String = ""  ## id NPC đã hóa thành Boss này (do World.npc_transform đặt); hạ xong NPC quay lại hoặc biến mất
var _patrol_target: Vector2 = Vector2.ZERO
var _patrol_has: bool = false
var _patrol_t: float = 0.0
var _patrol_stuck: float = 0.0
var _patrol_last: Vector2 = Vector2.ZERO
var _regen_acc: float = 0.0
var _intro_done: bool = false  ## đã phát cảnh mở màn (intro) của lần chạm mặt này
var _life_t: float = INF  ## thời gian sống còn lại (Tinh Anh / quái triệu hồi), INF = không giới hạn
var _enraged: bool = false
var _rage_atk: float = 0.0
var _rage_speed: float = 0.0
var _announced: bool = false

# Bù nhìn tập luyện (monsters.json: "dummy": true): bất tử, không AI, không chết, không cho EXP / vàng / đồ.
# Ghi lại số liệu để hiện ngay trên đầu: đòn vừa nhận, sát thương theo thời gian (độc, bỏng lạnh...), tổng sát thương.
var is_dummy: bool = false
var last_hit: int = 0  ## sát thương của đòn trực tiếp gần nhất (không tính DOT)
var last_hit_crit: bool = false
var last_hit_t: float = -1.0  ## thời điểm nhận đòn trực tiếp gần nhất (giây, theo _clock); -1 = chưa nhận đòn nào
var total_damage: int = 0  ## tổng sát thương đã nhận (cả đòn trực tiếp lẫn DOT)
var hit_count: int = 0  ## số đòn trực tiếp đã nhận
var dot_total: int = 0  ## tổng sát thương theo thời gian đã nhận
var dot_ticks: int = 0  ## số nhịp DoT đã nổ
var _clock: float = 0.0
var _dot_tick: bool = false  ## đang chạy một nhịp sát thương theo thời gian (để bù nhìn tách DOT khỏi đòn trực tiếp)
var _dummy_show_t: float = 0.0  ## bảng số liệu còn hiện bao lâu (giây); chỉ hiện khi vừa nhận sát thương, tồn tại 5 giây
const DUMMY_SHOW_SECONDS := 5.0

# Phó bản phòng thủ (xem DefenseMode): quái đi dọc tuyến đường đến thiên thạch rồi đập phá nó.
var defense_unit: bool = false
var march_path: Array = []  ## các điểm của tuyến đường (pixel, Vector2) theo thứ tự từ cổng sinh quái đến thiên thạch
var march_i: int = 0  ## điểm tuyến đang đi tới
var core: MeteorCore = null
var march_engage: float = 120.0  ## người chơi lại gần trong khoảng này thì quái quay sang đánh người chơi
var core_mult: float = 1.0  ## hệ số sát thương lên thiên thạch theo hạng quái
var drop_scale: float = 1.0  ## hệ số EXP / vàng / tỉ lệ rơi đồ của quái trong phó bản
var _die_t: float = -1.0  ## >= 0 khi đang phát hoạt ảnh gục (giây từ lúc gục)
var _die_len: float = 0.0

# Trạng thái do kỹ năng của người chơi gây ra (xem SkillExec). Boss / Tinh Anh chịu ngắn hơn: config.json -> "status".
var frozen_t: float = 0.0  ## đóng băng: đứng yên, không tấn công
var rooted_t: float = 0.0  ## bị trói: không di chuyển được nhưng vẫn đánh / tung kỹ năng
var stun_t: float = 0.0  ## choáng: đứng yên, không tấn công, không tung kỹ năng (khác đóng băng ở hình vẽ và chữ báo)
var weaken_pct: float = 0.0  ## thiêu đốt: giảm sát thương gây ra (0.5 = giảm 50%)
var weaken_t: float = 0.0
var paralyze_t: float = 0.0  ## tê liệt: giảm phòng thủ + tốc độ, mỗi lần ra đòn có 50% trượt
var paralyze_def_pct: float = 0.5  ## giảm phòng thủ khi tê liệt (0.5 = giảm 50%)
var paralyze_speed_pct: float = 0.5  ## giảm tốc độ khi tê liệt (0.5 = giảm 50%)
var paralyze_miss: float = 0.5  ## tỉ lệ không ra được đòn khi tê liệt (0.5 = 50%)
var _paralyze_lock: float = 0.0  ## > 0: vừa trượt đòn, chờ một nhịp rồi mới thử lại (tránh roll mỗi khung hình)
var _dots: Array = []  ## các hiệu ứng mất máu theo thời gian: {"pct": % HP tối đa / giây, "left", "tick", "col"}
var _fx_nodes: Dictionary = {}  ## id hiệu ứng trạng thái -> StatusFx đang bám theo (xem StatusFx, assets/effects/status_fx/)
var _mark_t: float = 0.0  ## > 0: đang bị đánh dấu gai, hết giờ thì bung gai nhọn (SkillExec._mark đặt)


## p_mode: "" = quái bình thường (hạng lấy từ dữ liệu), "elite" = bản Tinh Anh, "summon" = quái triệu hồi.
func setup(p_id: String, p_home: Vector2, p_spawner: Node, p_mode: String = "") -> void:
	monster_id = p_id
	var base: Dictionary = DB.monsters.get(p_id, {})
	rank = str(base.get("rank", "normal"))
	match p_mode:
		"elite":
			rank = "elite"
			def = _elite_def(base)
		"chieftain":
			rank = "chieftain"
			def = _chieftain_def(base)
		"summon":
			rank = "normal"
			summoned = true
			def = _summon_def(base)
		"roaming":
			rank = "boss"
			roaming = true
			def = base
		"npcform":
			rank = "boss"
			npc_form = true
			_intro_done = true  # cảnh hóa thân đã phát ở NPC, không phát intro nữa
			def = base
		_:
			def = base
	level = int(def.get("level", 1))
	max_hp = int(def.get("hp", 10))
	hp = max_hp
	atk = float(def.get("atk", 1))
	defense_val = float(def.get("def", 0))
	speed = float(def.get("speed", 50))
	home = p_home
	position = p_home
	spawner = p_spawner
	sprite_spec = def.get("sprite", {})
	body_color = Color.from_string(str(def.get("color", "#ffffff")), Color.WHITE)
	body_size = float(def.get("size", 12))
	label_color = RANK_COLORS.get(rank, RANK_COLORS["normal"])
	match rank:
		"elite":
			bar_color = Color(1.0, 0.6, 0.1)
			bar_width = 40.0
		"chieftain":
			bar_color = Color(0.72, 0.3, 0.95)
			bar_width = 56.0
			name_size = 12
		"boss":
			bar_color = Color(0.9, 0.12, 0.12)
			bar_width = 64.0
			name_size = 13
	is_dummy = bool(def.get("dummy", false))
	if is_dummy:
		# Bù nhìn: bất tử, không AI, không tấn công, không chết. Vẫn nằm trong nhóm "monsters"
		# nên mọi đòn đánh / kỹ năng / thú cưng / đạn đều nhắm và trúng nó như quái thường.
		rank = "normal"
		label_color = Color(0.95, 0.85, 0.55)
		bar_color = Color(0.75, 0.65, 0.35)
		bar_width = 44.0
		show_bars = false  # thanh máu vô nghĩa với bù nhìn; bảng số liệu trên đầu thay cho nó
		aggro = false
		state = State.IDLE
		_emerge_t = 0.0
		_wander_wait = INF
	else:
		_wander_wait = randf_range(0.5, 2.5)


func _ready() -> void:
	super._ready()
	add_to_group("monsters")
	if is_dummy:
		add_to_group("dummies")
		return  # bù nhìn: không kỹ năng, không hồi sinh, không hẹn giờ sống, không AI
	match rank:
		"elite":
			add_to_group("elites")
			_emerge_t = float(def.get("emerge", 1.2))
			_attack_timer = _emerge_t + 0.3
			aggro = true  # vừa trồi lên là săn người chơi ngay
			state = State.CHASE
		"chieftain":
			add_to_group("chieftains")
			_emerge_t = float(def.get("emerge", 2.0))
			_attack_timer = _emerge_t + 0.3
			aggro = true
			state = State.CHASE
		"boss":
			add_to_group("bosses")
	if roaming:
		state = State.PATROL
		var saved := RoamingBosses.saved_hp(monster_id)
		if saved < 1.0:
			hp = clampi(ceili(float(max_hp) * saved), 1, max_hp)
	elif npc_form:
		_emerge_t = 0.6
		_attack_timer = 0.9
		aggro = true
		state = State.CHASE
	if summoned:
		add_to_group("summons")
		_emerge_t = 0.6
		aggro = true
		state = State.CHASE
	var life := float(def.get("life", 0.0))
	if life > 0.0:
		_life_t = life
	var ids: Array = def.get("skills", [])
	if not ids.is_empty():
		skills = MonsterSkills.new()
		add_child(skills)
		skills.setup(self, ids)


# ------------------------------------------------------------------ dựng chỉ số cho Tinh Anh / quái triệu hồi
## Bản Tinh Anh: nhân chỉ số theo khối "elite" trong config.json, khối "elite" riêng của từng quái
## (nếu có) được ghi đè lên. Thêm "elite": false vào quái để quái đó không bao giờ có bản Tinh Anh.
func _elite_def(base: Dictionary) -> Dictionary:
	var o: Dictionary = {}
	var cfg: Variant = DB.cfg("elite", {})
	if typeof(cfg) == TYPE_DICTIONARY:
		o = (cfg as Dictionary).duplicate()
	var ov: Variant = base.get("elite", {})
	if typeof(ov) == TYPE_DICTIONARY:
		o.merge(ov as Dictionary, true)
	var d: Dictionary = base.duplicate(true)
	d["rank"] = "elite"
	d["level"] = int(base.get("level", 1)) + int(o.get("level_bonus", 2))
	d["hp"] = int(round(float(base.get("hp", 10)) * float(o.get("hp_mult", 4.0))))
	d["atk"] = float(base.get("atk", 1)) * float(o.get("atk_mult", 1.5))
	d["def"] = float(base.get("def", 0)) * float(o.get("def_mult", 1.4))
	d["speed"] = float(base.get("speed", 50)) * float(o.get("speed_mult", 1.1))
	d["exp"] = int(round(float(base.get("exp", 0)) * float(o.get("exp_mult", 5.0))))
	var g: Array = base.get("gold", [0, 0])
	var gm := float(o.get("gold_mult", 4.0))
	d["gold"] = [int(round(float(g[0]) * gm)), int(round(float(g[1]) * gm))]
	var dm := float(o.get("drop_mult", 3.0))
	var drops: Array = []
	for raw in base.get("drops", []):
		var e: Dictionary = (raw as Dictionary).duplicate()
		e["chance"] = minf(1.0, float(e.get("chance", 0.0)) * dm)
		drops.append(e)
	for extra in o.get("drops", []):
		drops.append(extra)
	d["drops"] = drops
	var sm := float(o.get("size_mult", 1.35))
	d["size"] = float(base.get("size", 12)) * sm
	var spr: Variant = base.get("sprite", {})
	if typeof(spr) == TYPE_DICTIONARY and not (spr as Dictionary).is_empty():
		var sp: Dictionary = (spr as Dictionary).duplicate()
		sp["scale"] = float(sp.get("scale", 1.0)) * sm
		d["sprite"] = sp
	if o.has("name"):
		d["name"] = str(o["name"])
	else:
		d["name"] = "%s %s" % [str(base.get("name", monster_id)), str(o.get("name_suffix", "Tinh Anh"))]
	d["skills"] = o.get("skills", [])
	d["skill_gap"] = o.get("skill_gap", [3.0, 5.5])
	d["slow_resist"] = float(o.get("slow_resist", 0.3))
	d["aggro_range"] = float(base.get("aggro_range", 100)) * 1.3
	d["leash_range"] = float(base.get("leash_range", 240)) * 1.3
	d["emerge"] = float(o.get("emerge_seconds", 1.2))
	d["life"] = float(o.get("despawn_seconds", 180.0))
	d.erase("elite")
	return d


## Bản Thủ lĩnh: nhân chỉ số theo khối "chieftain" trong config.json, khối "chieftain" riêng của từng quái
## (tên, màu, tint, kỹ năng, đồ rơi, hệ số...) được ghi đè lên. Thêm "chieftain": false vào quái để quái đó không có Thủ lĩnh.
## Ngoại hình: có "sprite" riêng thì dùng nguyên; không thì lấy sprite gốc phóng to theo size_mult và nhuộm màu "tint".
func _chieftain_def(base: Dictionary) -> Dictionary:
	var o: Dictionary = {}
	var cfg: Variant = DB.cfg("chieftain", {})
	if typeof(cfg) == TYPE_DICTIONARY:
		o = (cfg as Dictionary).duplicate()
	var ov: Variant = base.get("chieftain", {})
	if typeof(ov) == TYPE_DICTIONARY:
		o.merge(ov as Dictionary, true)
	var d: Dictionary = base.duplicate(true)
	d["rank"] = "chieftain"
	d["level"] = int(base.get("level", 1)) + int(o.get("level_bonus", 4))
	d["hp"] = int(round(float(base.get("hp", 10)) * float(o.get("hp_mult", 14.0))))
	d["atk"] = float(base.get("atk", 1)) * float(o.get("atk_mult", 2.0))
	d["def"] = float(base.get("def", 0)) * float(o.get("def_mult", 1.8)) + float(o.get("def_bonus", 0.0))
	d["speed"] = float(base.get("speed", 50)) * float(o.get("speed_mult", 1.15))
	d["exp"] = int(round(float(base.get("exp", 0)) * float(o.get("exp_mult", 20.0))))
	var g: Array = base.get("gold", [0, 0])
	var gm := float(o.get("gold_mult", 14.0))
	d["gold"] = [int(round(float(g[0]) * gm)), int(round(float(g[1]) * gm))]
	var dm := float(o.get("drop_mult", 5.0))
	var drops: Array = []
	for raw in base.get("drops", []):
		var e: Dictionary = (raw as Dictionary).duplicate()
		e["chance"] = minf(1.0, float(e.get("chance", 0.0)) * dm)
		drops.append(e)
	for extra in o.get("drops", []):
		drops.append(extra)
	d["drops"] = drops
	d["pools"] = o.get("pools", [])
	var sm := float(o.get("size_mult", 1.75))
	d["size"] = float(base.get("size", 12)) * sm
	var own_sprite: Variant = o.get("sprite", null)
	if typeof(own_sprite) == TYPE_DICTIONARY and not (own_sprite as Dictionary).is_empty():
		d["sprite"] = (own_sprite as Dictionary).duplicate()
	else:
		var spr: Variant = base.get("sprite", {})
		if typeof(spr) == TYPE_DICTIONARY and not (spr as Dictionary).is_empty():
			var sp: Dictionary = (spr as Dictionary).duplicate()
			sp["scale"] = float(sp.get("scale", 1.0)) * sm
			if o.has("tint"):
				sp["tint"] = str(o["tint"])
			d["sprite"] = sp
	if o.has("color"):
		d["color"] = str(o["color"])
	if o.has("name"):
		d["name"] = str(o["name"])
	else:
		d["name"] = "%s %s" % [str(base.get("name", monster_id)), str(o.get("name_suffix", "Thủ Lĩnh"))]
	d["skills"] = o.get("skills", [])
	d["skill_gap"] = o.get("skill_gap", [2.4, 4.0])
	d["slow_resist"] = float(o.get("slow_resist", 0.5))
	d["enrage_hp"] = float(o.get("enrage_hp", 0.3))
	d["enrage_atk"] = float(o.get("enrage_atk", 0.25))
	d["enrage_speed"] = float(o.get("enrage_speed", 0.15))
	d["aggro_range"] = float(base.get("aggro_range", 100)) * 1.6
	d["leash_range"] = float(base.get("leash_range", 240)) * 1.6
	d["attack_cooldown"] = float(base.get("attack_cooldown", 1.2)) * 0.9
	d["emerge"] = float(o.get("emerge_seconds", 2.0))
	d["life"] = float(o.get("despawn_seconds", 300.0))
	d.erase("elite")
	d.erase("chieftain")
	return d


func _summon_def(base: Dictionary) -> Dictionary:
	var d: Dictionary = base.duplicate(true)
	d["exp"] = int(float(base.get("exp", 0)) * 0.25)
	d["gold"] = [0, 0]
	d["drops"] = []
	d["pools"] = []
	d["life"] = 90.0
	d["aggro_range"] = float(base.get("aggro_range", 100)) * 2.0
	d.erase("elite")
	d.erase("chieftain")
	d.erase("skills")
	return d


# ------------------------------------------------------------------ phó bản phòng thủ
## Cho quái đi theo tuyến path (mảng Vector2 pixel) đến thiên thạch p_core. engage: tầm phát hiện người chơi (Tinh Anh / Thủ lĩnh / Boss
## nhìn xa hơn). p_core_mult: hệ số sát thương khi đập thiên thạch.
func start_march(path: Array, p_core: MeteorCore, engage: float, p_core_mult: float) -> void:
	defense_unit = true
	march_path = path
	march_i = 0
	core = p_core
	core_mult = p_core_mult
	var m := 1.0
	match rank:
		"elite":
			m = 1.25
		"chieftain":
			m = 1.5
		"boss":
			m = 1.8
	march_engage = engage * m
	state = State.MARCH
	aggro = false
	_life_t = INF
	_announced = true  # không báo "phát hiện bạn" khi đang hành quân
	if not is_in_group("defense_units"):
		add_to_group("defense_units")


## Quái triệu hồi của một quái trong phó bản cũng đi tiếp đến thiên thạch (sát thương lên thiên thạch giảm một nửa).
func inherit_march(from: Monster) -> void:
	if from.core == null:
		return
	start_march(from.march_path, from.core, from.march_engage, from.core_mult * 0.5)
	march_i = from.march_i
	drop_scale = from.drop_scale


## Nhân chỉ số theo tầng của phó bản.
func apply_floor_scale(hp_mult: float, atk_mult: float, def_mult: float) -> void:
	max_hp = maxi(1, int(round(float(max_hp) * hp_mult)))
	hp = max_hp
	atk *= atk_mult
	defense_val *= def_mult


## Hướng tới điểm tuyến kế tiếp, hết tuyến thì đi thẳng vào thiên thạch.
func _march_dir() -> Vector2:
	while march_i < march_path.size():
		var wp: Vector2 = march_path[march_i]
		if global_position.distance_to(wp) < 16.0:
			march_i += 1
		else:
			return (wp - global_position).normalized()
	if core != null and is_instance_valid(core):
		return (core.global_position - global_position).normalized()
	return Vector2.ZERO


## Sau khi đuổi người chơi xong, quay lại tuyến ở điểm gần nhất (không quay ngược về điểm đã qua quá xa).
func _resume_march() -> void:
	state = State.MARCH
	var best: int = march_i
	var best_d: float = INF
	for i in range(maxi(0, march_i - 1), march_path.size()):
		var wp: Vector2 = march_path[i]
		var d: float = global_position.distance_to(wp)
		if d < best_d:
			best_d = d
			best = i
	march_i = best


## Một nhịp suy nghĩ khi đang hành quân: đứng đập thiên thạch nếu đã tới nơi, quay sang người chơi nếu họ lại gần, không thì đi tiếp.
func _march_think(spd: float, p_ok: bool, dist: float) -> Vector2:
	var core_ok: bool = core != null and is_instance_valid(core) and not core.dead
	var to_core := Vector2.ZERO
	var reach: float = float(def.get("attack_range", 24))
	var at_core := false
	if core_ok:
		to_core = core.global_position - global_position
		reach += core.radius
		at_core = to_core.length() <= reach
	if not at_core and p_ok and dist <= march_engage:
		state = State.CHASE
		aggro = true
		return Vector2.ZERO
	if not core_ok:
		return Vector2.ZERO
	if at_core:
		set_facing_from(to_core)
		if _attack_timer <= 0.0:
			_attack_core()
		return Vector2.ZERO
	return _march_dir() * spd


func _attack_core() -> void:
	_attack_timer = float(def.get("attack_cooldown", 1.2))
	play_anim("attack")
	var dmg := int(round(get_attack() * core_mult * randf_range(0.9, 1.1)))
	core.take_damage(maxi(1, dmg), self)
	Game.world.spawn_effect("slash", core.global_position + Vector2(0, -14), 16.0, Color(1.0, 0.45, 0.35), 0.2, core.global_position - global_position)


# ------------------------------------------------------------------ thông tin cho HUD / kỹ năng
func hp_ratio() -> float:
	return float(hp) / float(max_hp)


func display_name() -> String:
	if is_dummy:
		return str(def.get("name", "Bù nhìn"))
	var n := "Lv.%d %s" % [level, def.get("name", monster_id)]
	match rank:
		"elite":
			n += " [Tinh Anh]"
		"chieftain":
			n = "[THỦ LĨNH] " + n
		"boss":
			n = "[BOSS] " + n
	return n


func get_attack() -> float:
	return atk * buff_mult("atk") * (1.0 + _rage_atk) * (1.0 - weaken_pct)


func get_defense() -> float:
	if paralyze_t > 0.0:
		return defense_val * (1.0 - paralyze_def_pct)
	return defense_val


## Đang giao chiến với người chơi (HUD dùng để hiện thanh máu Boss).
func is_engaged() -> bool:
	if dead or _emerge_t > 0.0:
		return false
	if state == State.CHASE:
		return true
	return defense_unit and (rank == "boss" or rank == "chieftain")  # trong phó bản, thanh máu Boss hiện cả khi đang hành quân


## Tên kỹ năng đang tung ("" nếu không).
func cast_label() -> String:
	return skills.cast_name if skills != null else ""


## Hệ số nhân thời gian nghỉ giữa các kỹ năng (nổi cuồng thì ra đòn dồn dập hơn).
func gap_scale() -> float:
	return 0.6 if _enraged else 1.0


func apply_slow(pct: float, duration: float) -> void:
	var resist := clampf(float(def.get("slow_resist", 0.0)), 0.0, 1.0)
	super.apply_slow(pct * (1.0 - resist), duration * (1.0 - resist))


## Hệ số rút ngắn thời gian khống chế / sát thương theo thời gian theo hạng quái (config.json -> "status").
func _status_scale(kind: String) -> float:
	var st: Dictionary = DB.cfg("status", {})
	match rank:
		"boss":
			return float(st.get("boss_" + kind + "_scale", 0.3))
		"chieftain":
			return float(st.get("chieftain_" + kind + "_scale", 0.4))
		"elite":
			return float(st.get("elite_" + kind + "_scale", 0.6))
	return 1.0


func apply_freeze(duration: float) -> void:
	var d := duration * _status_scale("cc")
	if dead or d <= 0.0:
		return
	frozen_t = maxf(frozen_t, d)
	if skills != null:
		skills.cancel()  # đóng băng ngắt kỹ năng đang tung
	Game.world.spawn_text(center_pos() + Vector2(0, -26), "Đóng băng!", Color(0.65, 0.92, 1.0), 13)


## Choáng: đứng im như đóng băng nhưng hiện dấu sao. Boss / Thủ lĩnh / Tinh Anh bị rút ngắn theo config.json -> status.
func apply_stun(duration: float) -> void:
	var d := duration * _status_scale("cc")
	if dead or d <= 0.0:
		return
	stun_t = maxf(stun_t, d)
	if skills != null:
		skills.cancel()
	Game.world.spawn_text(center_pos() + Vector2(0, -26), "Choáng!", Color(1.0, 0.92, 0.4), 13)


## Hất lùi theo hướng dir một đoạn dist (px), giảm theo hạng quái, dừng khi chạm tường.
func knock_back(dir: Vector2, dist: float) -> void:
	if is_dummy:
		return  # bù nhìn cắm chặt xuống đất, không bị đẩy đi
	var d := dist * _status_scale("cc")
	if dead or d < 1.0 or dir.length() < 0.01:
		return
	var w := Game.world as World
	var step := dir.normalized() * 6.0
	var moved := 0.0
	while moved < d:
		var np := global_position + step
		if w != null and w.is_solid_at(np):
			break
		global_position = np
		moved += 6.0


## Hút về điểm pt một đoạn dist (px, không vượt quá điểm đó), giảm theo hạng quái, dừng khi chạm tường.
func pull_toward(pt: Vector2, dist: float) -> void:
	if is_dummy:
		return  # bù nhìn không bị hút đi
	var to := pt - global_position
	var d := minf(dist * _status_scale("cc"), to.length())
	if dead or d < 0.5:
		return
	var w := Game.world as World
	var np := global_position + to.normalized() * d
	if w == null or not w.is_solid_at(np):
		global_position = np


func apply_root(duration: float) -> void:
	var d := duration * _status_scale("cc")
	if dead or d <= 0.0:
		return
	rooted_t = maxf(rooted_t, d)
	Game.world.spawn_text(center_pos() + Vector2(0, -26), "Bị trói!", Color(0.55, 0.95, 0.5), 13)


## Tê liệt: giảm phòng thủ + tốc độ (mặc định 50%), mỗi lần ra đòn có 50% không thể ra đòn.
## def_pct / speed_pct / miss_pct = 0 nghĩa là dùng mặc định (0.5). Boss / Thủ lĩnh / Tinh Anh bị rút ngắn theo config.json -> status.
func apply_paralyze(duration: float, def_pct: float = 0.5, speed_pct: float = 0.5, miss_pct: float = 0.5) -> void:
	var d := duration * _status_scale("cc")
	if dead or d <= 0.0:
		return
	paralyze_t = maxf(paralyze_t, d)
	paralyze_def_pct = clampf(def_pct if def_pct > 0.0 else 0.5, 0.0, 0.9)
	paralyze_speed_pct = clampf(speed_pct if speed_pct > 0.0 else 0.5, 0.0, 0.9)
	paralyze_miss = clampf(miss_pct if miss_pct > 0.0 else 0.5, 0.0, 1.0)
	Game.world.spawn_text(center_pos() + Vector2(0, -26), "Tê liệt!", Color(0.75, 0.85, 1.0), 13)


## Đang tê liệt: có tỉ lệ không ra được đòn (đánh thường / kỹ năng).
func _paralyze_blocks_attack() -> bool:
	return paralyze_t > 0.0 and randf() < paralyze_miss


## Thử tung kỹ năng; nếu đang tê liệt thì roll 50% trượt (mỗi lần thử một lần, trượt thì chờ một nhịp ngắn).
func _try_skill(player: Actor, dist: float) -> bool:
	if _paralyze_lock > 0.0:
		return false
	if _paralyze_blocks_attack():
		_paralyze_lock = 0.6
		Game.world.spawn_text(center_pos() + Vector2(0, -26), "Trượt!", Color(0.8, 0.85, 1.0), 13)
		return true  # tiêu luôn hành động: khung này không rơi xuống đánh thường
	return skills.try_start(player, dist)


## Giảm sát thương quái gây ra (pct = 0.5 -> còn 50% sát thương) trong duration giây.
func apply_weaken(pct: float, duration: float) -> void:
	if dead:
		return
	weaken_pct = maxf(weaken_pct, clampf(pct, 0.0, 0.9))
	weaken_t = maxf(weaken_t, duration)
	Game.world.spawn_text(center_pos() + Vector2(0, -26), "Thiêu đốt!", Color(1.0, 0.6, 0.25), 13)


## Mất pct_per_sec % HP tối đa mỗi giây trong duration giây. Tối đa 3 hiệu ứng cùng lúc, cái cũ nhất bị thay.
## kind / label: loại DoT (cháy, bỏng lạnh, trúng độc...) để hiện trên bù nhìn.
func apply_dot(pct_per_sec: float, duration: float, col: Color, kind: String = "dot", label: String = "") -> void:
	var factor := _status_scale("dot")
	if dead or pct_per_sec <= 0.0 or duration <= 0.0 or factor <= 0.0:
		return
	_add_dot({"pct": pct_per_sec * factor, "flat": 0.0, "left": duration, "tick": 1.0, "col": col, "kind": kind, "label": label})


## Mất `per_sec` HP mỗi giây (sát thương tuyệt đối, tính từ chỉ số người tung: HP / MP / giáp) trong duration giây.
## Dùng cho cháy (10% HP người tung), bỏng lạnh (100% MP), trúng độc (100% giáp).
func apply_flat_dot(per_sec: float, duration: float, col: Color, kind: String = "dot", label: String = "") -> void:
	var factor := _status_scale("dot")
	if dead or per_sec <= 0.0 or duration <= 0.0 or factor <= 0.0:
		return
	_add_dot({"pct": 0.0, "flat": per_sec * factor, "left": duration, "tick": 1.0, "col": col, "kind": kind, "label": label})


func _add_dot(entry: Dictionary) -> void:
	if _dots.size() >= 3:
		_dots.pop_front()
	_dots.append(entry)


func _tick_status(delta: float) -> void:
	frozen_t = maxf(0.0, frozen_t - delta)
	rooted_t = maxf(0.0, rooted_t - delta)
	stun_t = maxf(0.0, stun_t - delta)
	paralyze_t = maxf(0.0, paralyze_t - delta)
	_paralyze_lock = maxf(0.0, _paralyze_lock - delta)
	if weaken_t > 0.0:
		weaken_t -= delta
		if weaken_t <= 0.0:
			weaken_pct = 0.0
	if _mark_t > 0.0:
		_mark_t -= delta
		if _mark_t <= 0.0:
			_mark_t = 0.0
			StatusFx.burst(self, "burst")  # bung gai nhọn
	if not _dots.is_empty():
		var keep: Array = []
		for d in _dots:
			d["left"] = float(d["left"]) - delta
			d["tick"] = float(d["tick"]) - delta
			if float(d["tick"]) <= 0.0:
				d["tick"] = float(d["tick"]) + 1.0
				_dot_tick = true
				var dmg := int(round(float(max_hp) * float(d.get("pct", 0.0)) / 100.0 + float(d.get("flat", 0.0))))
				_hurt(maxi(1, dmg), false, d["col"])
				_dot_tick = false
				if dead:
					return
			if float(d["left"]) > 0.0:
				keep.append(d)
		_dots = keep
	_sync_status_fx()


## Bật / tắt sprite sheet trạng thái (StatusFx) cho khớp các trạng thái đang có trên quái.
## Id nào chưa có ảnh trong assets/effects/status_fx/ thì bỏ qua (hình tạm vẽ bằng code vẫn hiện).
func _sync_status_fx() -> void:
	var want: Array = []
	if frozen_t > 0.0:
		want.append("freeze")
	if stun_t > 0.0:
		want.append("stun")
	if rooted_t > 0.0:
		want.append("root")
	if weaken_t > 0.0:
		want.append("weaken")
	if paralyze_t > 0.0:
		want.append("paralyze")
	if slow_timer > 0.0:
		want.append("slow")
	if _mark_t > 0.0:
		want.append("mark")
	for d in _dots:
		var k := str(d.get("kind", "dot"))
		if not (k in want):
			want.append(k)
	for id in _fx_nodes.keys():
		if not (id in want):
			var n: Variant = _fx_nodes[id]
			if n != null and is_instance_valid(n):
				(n as Node).queue_free()
			_fx_nodes.erase(id)
	for id in want:
		if _fx_nodes.has(id):
			continue
		var fx := StatusFx.attach(self, str(id))
		if fx != null:
			_fx_nodes[id] = fx


## Đánh dấu gai: hiện ấn ký trên đầu quái trong delay giây, hết giờ thì bung gai nhọn (StatusFx "burst").
func apply_mark(delay: float) -> void:
	if dead or delay <= 0.0:
		return
	_mark_t = maxf(_mark_t, delay)
	_sync_status_fx()


# ------------------------------------------------------------------ AI
func _physics_process(delta: float) -> void:
	if dead:
		return
	if is_dummy:
		# Bù nhìn: không AI, không di chuyển, không tấn công. Vẫn chạy đồng hồ trạng thái để
		# sát thương theo thời gian (cháy, bỏng lạnh, trúng độc...) và thời gian khống chế trôi như thật.
		_clock += delta
		_attack_timer = 0.0
		_dummy_show_t = maxf(0.0, _dummy_show_t - delta)
		_tick_status(delta)
		velocity = Vector2.ZERO
		moving = false
		return
	if Game.cutscene:  # đang phát cảnh (BossScene): mọi quái đứng yên
		velocity = Vector2.ZERO
		moving = false
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_tick_status(delta)
	if dead:
		return
	if _tick_life(delta):
		return
	if _emerge_t > 0.0:
		_emerge_t -= delta
		velocity = Vector2.ZERO
		moving = false
		return
	if frozen_t > 0.0 or stun_t > 0.0 or Game.cheat("passive_mobs"):  # đóng băng (hoặc chế độ GM "quái đứng yên"): đứng im, không làm gì cả
		velocity = Vector2.ZERO
		moving = false
		return
	var player := Game.player
	var p_ok := player != null and is_instance_valid(player) and not player.dead
	var to_player := Vector2.ZERO
	var dist := INF
	if p_ok:
		to_player = player.global_position - global_position
		dist = to_player.length()
	var spd := speed * speed_factor() * buff_mult("speed") * (1.0 + _rage_speed)
	if paralyze_t > 0.0:
		spd *= 1.0 - paralyze_speed_pct
	if rooted_t > 0.0:
		spd = 0.0
	var leash := float(def.get("leash_range", 240))
	if npc_form:
		leash = INF
	if defense_unit:
		leash = maxf(leash, march_engage * 2.2)
	var vel := Vector2.ZERO

	if skills != null:
		skills.tick(delta)
		if skills.busy():  # đang tung kỹ năng: đứng yên (hoặc lao tới) theo kỹ năng
			velocity = skills.step(delta)
			moving = velocity.length() > 1.0
			if moving:
				set_facing_from(velocity)
			move_and_slide()
			return

	match state:
		State.IDLE:
			if p_ok and (aggro or dist <= float(def.get("aggro_range", 100))):
				_engage()
			else:
				vel = _wander(delta, spd * 0.5)
		State.CHASE:
			var lost: bool = (not p_ok) or dist > leash
			if not defense_unit and not roaming and not npc_form and global_position.distance_to(home) > leash:
				lost = true
			if lost:
				if defense_unit:
					_resume_march()  # trong phó bản: bỏ đuổi thì quay lại tuyến đường, không về chỗ sinh
				elif roaming:
					state = State.PATROL  # Boss ngẫu nhiên mất dấu thì lại đi tuần, không quay về chỗ sinh
					_patrol_has = false
					_announced = false
				else:
					state = State.RETURN
				aggro = false
				if skills != null:
					skills.cancel()
			elif skills != null and _try_skill(player, dist):
				pass  # bắt đầu tung kỹ năng, khung hình sau xử lý tiếp
			else:
				var reach := float(def.get("attack_range", 24))
				if dist > reach:
					vel = to_player.normalized() * spd
				else:
					set_facing_from(to_player)
					if _attack_timer <= 0.0:
						_attack(player, to_player)
		State.MARCH:
			vel = _march_think(spd, p_ok, dist)
		State.PATROL:
			if p_ok and dist <= float(def.get("aggro_range", 100)):
				_engage()
			else:
				vel = _patrol(delta, spd * float(def.get("patrol_speed", 0.7)))
				_regen_acc += float(max_hp) * 0.01 * delta  # vừa đi tuần vừa hồi dần (1% máu mỗi giây)
				if _regen_acc >= 1.0:
					var add := int(_regen_acc)
					_regen_acc -= float(add)
					hp = mini(max_hp, hp + add)
		State.RETURN:
			var to_home := home - global_position
			if to_home.length() < 8.0:
				state = State.IDLE
				hp = max_hp
				aggro = false
				_announced = false
				_reset_rage()
			else:
				vel = to_home.normalized() * spd * 1.3
				hp = mini(max_hp, hp + maxi(1, int(float(max_hp) * 0.005)))  # Boss máu nhiều nên hồi nhanh hơn

	velocity = vel
	moving = vel.length() > 1.0
	if moving:
		set_facing_from(vel)
	move_and_slide()


## Trả về true nếu quái vừa biến mất do hết thời gian sống (chỉ khi không còn đang đánh nhau).
func _tick_life(delta: float) -> bool:
	if _life_t == INF:
		return false
	_life_t -= delta
	if _life_t > 0.0 or state == State.CHASE:
		return false
	vanish()
	return true


## Biến mất không rơi đồ, không cho kinh nghiệm (hết hạn, hoặc Boss chết thì quái triệu hồi tan theo).
func vanish() -> void:
	if dead:
		return
	dead = true
	targeted = false
	_leave_groups()
	if skills != null:
		skills.cancel()
	Game.world.spawn_effect("ring", global_position, 18.0, body_color, 0.35)
	queue_free()


func _leave_groups() -> void:
	for g in ["monsters", "elites", "chieftains", "bosses", "summons", "defense_units", "dummies"]:
		if is_in_group(g):
			remove_from_group(g)


func _engage() -> void:
	state = State.CHASE
	if (rank == "boss" or rank == "chieftain") and not _announced:
		_announced = true
		Game.msg("%s phát hiện bạn!" % str(def.get("name", monster_id)), RANK_COLORS[rank])
	if roaming and not _intro_done:
		_intro_done = true
		Game.roaming.play_intro(self)  # cảnh mở màn của Boss ngẫu nhiên (nếu có khối "intro")


## Boss ngẫu nhiên đi tuần: chọn một điểm trống cách 180-600 px (một phần là điểm gần người chơi, "hunt_bias"), đi thẳng tới đó,
## nghỉ một chút rồi chọn điểm tiếp. Đi mãi không nhích (kẹt tường) thì chọn điểm khác.
func _patrol(delta: float, spd: float) -> Vector2:
	var w := Game.world as World
	if w == null:
		return Vector2.ZERO
	if _patrol_has:
		var to := _patrol_target - global_position
		_patrol_t += delta
		_patrol_stuck += delta
		if _patrol_stuck >= 0.6:
			if global_position.distance_to(_patrol_last) < 5.0:
				_patrol_has = false
				return Vector2.ZERO
			_patrol_last = global_position
			_patrol_stuck = 0.0
		if to.length() < 10.0 or _patrol_t > 14.0:
			_patrol_has = false
			_wander_wait = randf_range(0.4, 1.6)
			return Vector2.ZERO
		return to.normalized() * spd
	_wander_wait -= delta
	if _wander_wait > 0.0:
		return Vector2.ZERO
	_pick_patrol(w)
	return Vector2.ZERO


func _pick_patrol(w: World) -> void:
	var map_px := Vector2(float(w.cols * w.tile_size), float(w.rows * w.tile_size))
	var player := Game.player
	var hunt := clampf(float(def.get("hunt_bias", 0.35)), 0.0, 1.0)
	for attempt in 24:
		var cand := Vector2.ZERO
		if player != null and is_instance_valid(player) and randf() < hunt:
			cand = player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(60.0, 220.0)
		else:
			cand = global_position + Vector2.from_angle(randf() * TAU) * randf_range(180.0, 600.0)
		cand = Vector2(clampf(cand.x, 24.0, map_px.x - 24.0), clampf(cand.y, 24.0, map_px.y - 24.0))
		if w.is_solid_at(cand) or not _line_clear(w, global_position, cand):
			continue
		_patrol_target = cand
		_patrol_has = true
		_patrol_t = 0.0
		_patrol_stuck = 0.0
		_patrol_last = global_position
		return
	_wander_wait = 0.5


func _line_clear(w: World, a: Vector2, b: Vector2) -> bool:
	var steps := maxi(1, int(a.distance_to(b) / 14.0))
	for i in range(1, steps + 1):
		if w.is_solid_at(a.lerp(b, float(i) / float(steps))):
			return false
	return true


func _wander(delta: float, spd: float) -> Vector2:
	if _has_wander:
		var to := _wander_target - global_position
		_wander_t += delta
		if to.length() < 4.0 or _wander_t > 3.0:
			_has_wander = false
			_wander_wait = randf_range(1.5, 4.0)
			return Vector2.ZERO
		return to.normalized() * spd
	_wander_wait -= delta
	if _wander_wait <= 0.0:
		var target := home + Vector2.from_angle(randf() * TAU) * randf_range(10.0, 60.0)
		if Game.world != null and Game.world.is_solid_at(target):
			_wander_wait = 0.5
		else:
			_wander_target = target
			_has_wander = true
			_wander_t = 0.0
	return Vector2.ZERO


func _attack(player: Actor, to_player: Vector2) -> void:
	_attack_timer = float(def.get("attack_cooldown", 1.2))
	if _paralyze_lock > 0.0:
		return
	if _paralyze_blocks_attack():  # tê liệt: lần này không ra được đòn
		_paralyze_lock = 0.6
		Game.world.spawn_text(center_pos() + Vector2(0, -26), "Trượt!", Color(0.8, 0.85, 1.0), 13)
		return
	play_anim("attack")
	if anim_hit_time > 0.0:  # hoạt ảnh đánh có "hit_frame": đòn trúng đúng lúc vung tới khung đó
		schedule(anim_hit_time, _attack_land.bind(player, to_player))
	else:
		_attack_land(player, to_player)


## Đòn đánh thường thật sự trúng (ngay lúc đánh, hoặc chờ tới khung "hit_frame" của hoạt ảnh attack).
func _attack_land(player: Actor, to_player: Vector2) -> void:
	if dead or player == null or not is_instance_valid(player) or player.dead:
		return
	if player.global_position.distance_to(global_position) > float(def.get("attack_range", 24)) * 1.8 + 24.0:
		return  # người chơi đã chạy thoát trong lúc vung đòn
	var res := Game.calc_damage(get_attack(), player.get_defense(), 1.0, false)
	player.take_damage(int(res["amount"]), false, self)
	if not SkillFx.play(monster_id, "slash", player.center_pos(), to_player, 0.0, null, 0.0, "attacks"):
		Game.world.spawn_effect("slash", player.center_pos(), 16.0, Color(1.0, 0.45, 0.35), 0.2, to_player)
	SkillFx.play(monster_id, "hit", player.center_pos(), to_player, 0.0, null, 0.0, "attacks")


func take_damage(amount: int, crit: bool = false, _source: Node = null) -> void:
	# (ghi đè Actor.take_damage)
	_hurt(amount, crit, Color(1.0, 0.85, 0.2) if crit else Color.WHITE)


## Trừ máu, hiện số sát thương (col: màu chữ, chữ cháy / bỏng lạnh dùng màu riêng) và xử lý chết / nổi cuồng.
func _hurt(amount: int, crit: bool, col: Color) -> void:
	if dead:
		return
	if is_dummy:
		_note_dummy_hit(amount, crit)
		flash_timer = 0.12
		play_anim("hurt")
		var dtxt := str(amount) + ("!" if crit else "")
		Game.world.spawn_text(center_pos() + Vector2(randf_range(-6.0, 6.0), -10.0), dtxt, col, 18 if crit else 14)
		return  # bù nhìn: không mất máu, không chết, không nổi cuồng, không đổi trạng thái AI
	hp -= amount
	flash_timer = 0.12
	aggro = true
	if hp > 0:
		play_anim("hurt")
		if roaming:
			Game.roaming.note_hp(monster_id, hp_ratio())
	if state == State.IDLE or state == State.MARCH or state == State.PATROL:
		_engage()
	var txt := str(amount) + ("!" if crit else "")
	Game.world.spawn_text(center_pos() + Vector2(randf_range(-6.0, 6.0), -10.0), txt, col, 18 if crit else 14)
	if hp <= 0:
		_die()
	elif not _enraged and (rank == "boss" or rank == "chieftain") and hp_ratio() <= float(def.get("enrage_hp", 0.0)):
		_enrage()


## Bù nhìn: ghi lại đòn vừa nhận. Đòn trực tiếp cập nhật "sát thương lần trước"; mỗi nhịp sát thương theo thời gian
## (độc, bỏng lạnh, thiêu đốt...) chỉ cộng vào tổng DOT. hp luôn giữ đầy.
func _note_dummy_hit(amount: int, crit: bool) -> void:
	hp = max_hp
	total_damage += amount
	_dummy_show_t = DUMMY_SHOW_SECONDS  # vừa nhận sát thương: hiện bảng số liệu 5 giây
	if _dot_tick:
		dot_total += amount
		dot_ticks += 1
	else:
		hit_count += 1
		last_hit = amount
		last_hit_crit = crit
		last_hit_t = _clock


## Sát thương theo thời gian mỗi giây mà các hiệu ứng đang chạy gây ra trên bù nhìn
## (cộng % HP tối đa mỗi giây và phần HP tuyệt đối mỗi giây của từng hiệu ứng trong _dots).
func dummy_dot_dps() -> float:
	var sum := 0.0
	for d in _dots:
		sum += float(max_hp) * float(d.get("pct", 0.0)) / 100.0 + float(d.get("flat", 0.0))
	return sum


## Số hiệu ứng sát thương theo thời gian đang còn hiệu lực trên bù nhìn.
func dummy_dot_count() -> int:
	return _dots.size()


func _enrage() -> void:
	_enraged = true
	_rage_atk = float(def.get("enrage_atk", 0.3))
	_rage_speed = float(def.get("enrage_speed", 0.2))
	Game.world.spawn_effect("ring", global_position, 70.0, Color(1.0, 0.15, 0.1), 0.7)
	Game.world.spawn_text(center_pos() + Vector2(0, -34), "NỔI CUỒNG!", Color(1.0, 0.2, 0.15), 18)
	Game.msg("%s nổi cuồng!" % str(def.get("name", monster_id)), Color(1.0, 0.3, 0.2))


func _reset_rage() -> void:
	_enraged = false
	_rage_atk = 0.0
	_rage_speed = 0.0


func _die() -> void:
	dead = true
	targeted = false
	_leave_groups()
	if skills != null:
		skills.cancel()
	var pd := Game.pd
	var kill_exp := int(round(float(Game.exp_for_kill(int(def.get("exp", 0)), level)) * drop_scale))
	pd.gain_exp(kill_exp)
	pd.pet_gain_exp(kill_exp)  # thú cưng đang theo nhận một phần EXP
	if not summoned:
		pd.notify_kill(monster_id)

	var g: Array = def.get("gold", [0, 0])
	var gold_amt := int(round(float(randi_range(int(g[0]), int(g[1]))) * pd.exp_gold_mult() * drop_scale))
	if gold_amt > 0:
		Game.world.spawn_loot("", 0, gold_amt, global_position)
	var drop_x := Game.cheat_num("drop_x") * drop_scale
	for d in def.get("drops", []):
		if randf() <= float(d["chance"]) * drop_x * _luck_for_drop(str(d["item"])):
			var c: Array = d.get("count", [1, 1])
			_spawn_drop(str(d["item"]), randi_range(int(c[0]), int(c[1])))
	# "pools": mỗi nhóm có tỉ lệ rơi riêng, trúng thì rơi ĐÚNG 1 món chọn ngẫu nhiên trong nhóm (Boss dùng để đảm bảo có đồ).
	for raw in def.get("pools", []):
		var pool: Dictionary = raw
		var items: Array = pool.get("items", [])
		if items.is_empty() or randf() > float(pool.get("chance", 1.0)) * drop_x:
			continue
		var pc: Array = pool.get("count", [1, 1])
		_spawn_drop(_luck_pick(items), randi_range(int(pc[0]), int(pc[1])))
	if not summoned:
		_rank_drops(drop_x)

	Game.world.spawn_effect("ring", global_position, 22.0, body_color, 0.35)
	match rank:
		"boss":
			Game.world.clear_summons(self)
			Game.world.spawn_effect("ring", global_position, 60.0, RANK_COLORS["boss"], 0.8)
			Game.world.spawn_text(center_pos() + Vector2(0, -34), "BOSS ĐÃ BỊ HẠ!", Color(1.0, 0.85, 0.3), 20)
			Game.msg("Bạn đã hạ gục %s!" % display_name(), Color(1.0, 0.85, 0.3))
			var killed_id := monster_id
			Game.get_tree().create_timer(0.6).timeout.connect(func() -> void:
				if not Game.story_active:
					StoryScenes.try_trigger("boss_kill", {"monster": killed_id}))  # cảnh cốt truyện gắn với "hạ Boss"
		"chieftain":
			Game.world.clear_summons(self)
			Game.world.spawn_effect("ring", global_position, 54.0, RANK_COLORS["chieftain"], 0.8)
			Game.world.spawn_text(center_pos() + Vector2(0, -34), "THỦ LĨNH ĐÃ BỊ HẠ!", Color(0.85, 0.65, 1.0), 19)
			Game.msg("Bạn đã hạ gục %s!" % display_name(), RANK_COLORS["chieftain"])
		"elite":
			Game.msg("Đã hạ quái Tinh Anh %s!" % str(def.get("name", monster_id)), RANK_COLORS["elite"])
			if not defense_unit:
				Game.world.on_elite_killed(monster_id, global_position)  # đếm Tinh Anh đã hạ, đủ nhiều thì có thể ra Thủ lĩnh
		_:
			if not summoned and not defense_unit:
				Game.world.try_spawn_elite(monster_id, global_position)
	if spawner != null and is_instance_valid(spawner):
		spawner.on_monster_died(self)
	if roaming:
		Game.roaming.on_killed(self)  # xoá khỏi danh sách đang xuất hiện, tính hồi chiêu, phát cảnh kết (outro)
	if npc_form_of != "" and Game.world != null:
		Game.world.npc_form_defeated(npc_form_of, global_position)  # NPC quay lại hoặc biến mất luôn
	if rank == "boss":
		Game.save_game()  # lưu ngay để giờ hồi sinh của Boss không bị mất nếu thoát game
	var info := Assets.anim_info(sprite_spec, "die")
	if info.is_empty():
		queue_free()
		return
	# có hoạt ảnh gục (monsters/<tên>_die.png): giữ xác lại phát hết rồi mờ dần, xong mới xoá. Quái đã rời mọi nhóm nên không còn bị nhắm / đếm.
	anim_state = "die"
	anim_state_t = 0.0
	_anim_len = float(info["duration"])
	_die_len = _anim_len + float(info["hold"])
	_die_t = 0.0
	velocity = Vector2.ZERO
	moving = false
	get_tree().create_timer(_die_len).timeout.connect(queue_free)


## Đang gục bằng hoạt ảnh die: phát sheet "die", giữ khung cuối rồi mờ dần trong 0.4 giây cuối.
func _death_pose() -> Dictionary:
	if _die_t < 0.0:
		return {}
	return {"state": "die", "t": _die_t, "alpha": clampf((_die_len - _die_t) / 0.4, 0.0, 1.0)}


func _process(delta: float) -> void:
	super._process(delta)
	if _die_t >= 0.0:
		_die_t += delta


## Trang bị rơi từ quái được roll phẩm chất lúc rơi không? (Ngụy trang / Cánh không roll phẩm chất.)
func _rolls_quality(item_id: String) -> bool:
	return ItemGen.is_equip(item_id) and not ItemGen.is_cosmetic(item_id) and not Wings.is_wing(item_id)


## Hệ số may mắn cho tỉ lệ rơi một món. Trang bị được roll phẩm chất lúc rơi nên may mắn KHÔNG nhân
## tỉ lệ rơi của nó (may mắn đã nhân trọng số phẩm chất cao trong ItemGen.roll_drop_quality).
func _luck_for_drop(item_id: String) -> float:
	if _rolls_quality(item_id):
		return 1.0
	return Game.pd.luck_mult_for(item_id)


## Rơi một món từ quái: trang bị (trừ Ngụy trang / Cánh) được roll phẩm chất Trắng -> Cam lúc rơi
## (ItemGen.roll_drop_quality, trọng số ở config.json -> "drop_quality", có tính buff may mắn).
## Phẩm Đỏ không bao giờ rơi từ quái. Vật phẩm khác (nguyên liệu, thuốc...) rơi như cũ.
func _spawn_drop(item_id: String, count: int) -> void:
	var q := ""
	if _rolls_quality(item_id):
		q = ItemGen.roll_drop_quality(Game.pd.item_buff("luck"))
	Game.world.spawn_loot(item_id, count, 0, global_position, 0, q)


## Chọn một món trong nhóm đồ rơi: buff may mắn làm món phẩm cao (từ luck_min_rank) có trọng số lớn hơn; không có buff thì chọn đều.
## Trang bị được roll phẩm chất lúc rơi nên trọng số chọn món giữ đều (may mắn đã nhân trong roll phẩm chất).
func _luck_pick(items: Array) -> String:
	var weights: Array = []
	var sum := 0.0
	for it in items:
		var w := 1.0 if _rolls_quality(str(it)) else Game.pd.luck_mult_for(str(it))
		weights.append(w)
		sum += w
	var roll := randf() * sum
	for i in items.size():
		roll -= float(weights[i])
		if roll <= 0.0:
			return str(items[i])
	return str(items[items.size() - 1])


## Đồ rơi theo hạng quái (config.json -> "rank_drops"): Gem, vật liệu cường hóa, đá khảm, Đục huyền bí.
func _rank_drops(drop_x: float) -> void:
	if defense_unit:  # quái phó bản rơi thêm theo config.json -> "dungeon_drops" (lông cam của Cánh...)
		for raw in DB.cfg("dungeon_drops", {}).get("items", []):
			var de: Dictionary = raw
			if randf() <= float(de.get("chance", 0.0)) * drop_x:
				var dc: Array = de.get("count", [1, 1])
				Game.world.spawn_loot(str(de.get("item", "")), randi_range(int(dc[0]), int(dc[1])), 0, global_position)
	var table: Dictionary = DB.cfg("rank_drops", {}).get(rank, {})
	if table.is_empty():
		return
	var gem: Dictionary = table.get("gem", {})
	if not gem.is_empty() and randf() <= float(gem.get("chance", 0.0)) * drop_x:
		var gc: Array = gem.get("count", [1, 1])
		Game.world.spawn_loot("", 0, 0, global_position, randi_range(int(gc[0]), int(gc[1])))
	for raw in table.get("items", []):
		var e: Dictionary = raw
		if randf() <= float(e.get("chance", 0.0)) * drop_x:
			var c: Array = e.get("count", [1, 1])
			Game.world.spawn_loot(str(e.get("item", "")), randi_range(int(c[0]), int(c[1])), 0, global_position)
	var stones: Dictionary = table.get("stones", {})
	if not stones.is_empty() and randf() <= float(stones.get("chance", 0.0)) * drop_x:
		var stone_id := Forge.random_stone(stones.get("levels", {}))
		if stone_id != "":
			Game.world.spawn_loot(stone_id, 1, 0, global_position)


## Sát thương chuẩn (ánh sáng / bóng tối từ đá khảm): bỏ qua giáp, không chí mạng.
func take_true_damage(amount: int, col: Color) -> void:
	_hurt(amount, false, col)


# ------------------------------------------------------------------ vẽ
const CROWN_SPACE := 9.0  ## chỗ chừa phía trên đầu Thủ lĩnh cho vương miện (tên và thanh máu được đẩy lên theo)


func head_height() -> float:
	if is_dummy:
		return 54.0 * maxf(0.8, body_size / 12.0)
	if bool(def.get("humanoid", false)) and not sprite_spec.has("frame_h"):
		return 40.0 * maxf(0.8, body_size / 12.0) + (CROWN_SPACE if rank == "chieftain" else 0.0)
	return super.head_height() + (CROWN_SPACE if rank == "chieftain" else 0.0)


## Hình tạm khi chưa có sprite: quái có "humanoid": true được vẽ như một người cầm kiếm (to nhỏ theo "size"), còn lại giữ chấm tròn như cũ.
func _draw_placeholder() -> void:
	if is_dummy:
		_draw_dummy_body()
		return
	if not bool(def.get("humanoid", false)):
		super._draw_placeholder()
		return
	var c := body_color
	if flash_timer > 0.0:
		c = c.lerp(Color.WHITE, 0.7)
	var k := maxf(0.8, body_size / 12.0)
	var side := -1.0 if facing == 1 else 1.0
	var skin := Color(0.95, 0.8, 0.66)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	draw_rect(Rect2(-6, -11, 5, 11), c.darkened(0.6))
	draw_rect(Rect2(1, -11, 5, 11), c.darkened(0.6))
	if facing == 3:  # quay lưng: áo choàng phủ sau lưng
		draw_colored_polygon(PackedVector2Array([Vector2(-9, -25), Vector2(9, -25), Vector2(11, -6), Vector2(-11, -6)]), c.darkened(0.3))
	draw_rect(Rect2(-8, -25, 16, 15), c.darkened(0.35))
	draw_rect(Rect2(-7, -24, 14, 13), c)
	draw_rect(Rect2(-11, -26, 6, 5), c.lightened(0.15))  # giáp vai
	draw_rect(Rect2(5, -26, 6, 5), c.lightened(0.15))
	draw_circle(Vector2(0, -31), 7.0, skin)
	draw_arc(Vector2(0, -32), 7.6, PI * 1.05, PI * 1.95, 14, c.darkened(0.55), 4.0)
	if facing != 3:
		draw_circle(Vector2(-2.5 * (0.5 if facing == 1 or facing == 2 else 1.0) + side * 1.5, -30), 1.2, Color.BLACK)
		draw_circle(Vector2(2.5 * (0.5 if facing == 1 or facing == 2 else 1.0) + side * 1.5, -30), 1.2, Color.BLACK)
	if facing != 3:  # kiếm cầm bên tay trước
		draw_line(Vector2(side * 12.0, -12), Vector2(side * 12.0, -33), Color(0.85, 0.88, 0.95), 2.0)
		draw_line(Vector2(side * 9.0, -15), Vector2(side * 15.0, -15), Color(0.8, 0.65, 0.2), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Thủ lĩnh đội vương miện vàng, nên dù dùng chung sprite với loài gốc vẫn nhận ra ngay.
func _draw_overhead() -> void:
	if is_dummy:
		_draw_dummy_overhead()
		return
	if rank == "chieftain":
		_draw_crown()
	super._draw_overhead()


# ------------------------------------------------------------------ vẽ bù nhìn tập luyện
## Bù nhìn vẽ bằng code: cọc gỗ, thân rơm, tay ngang, đầu tròn có mặt. Không cần file ảnh.
## Đặt "sprite" trong monsters.json thì Monster tự vẽ sprite đó thay cho hình này (xem Actor._draw).
func _draw_dummy_body() -> void:
	var k := maxf(0.85, body_size / 12.0)
	var c := body_color
	if flash_timer > 0.0:
		c = c.lerp(Color.WHITE, 0.7)
	var wood := Color(0.42, 0.30, 0.18)
	var wood_d := Color(0.28, 0.19, 0.11)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	# cọc đỡ
	draw_rect(Rect2(-3.0, -14.0, 6.0, 14.0), wood_d)
	draw_rect(Rect2(-2.0, -14.0, 3.0, 14.0), wood)
	# tay ngang (đòn gánh) + hai bó rơm
	draw_rect(Rect2(-22.0, -30.0, 44.0, 4.0), wood)
	draw_rect(Rect2(-22.0, -30.0, 44.0, 1.5), wood.lightened(0.15))
	for sx in [-1.0, 1.0]:
		draw_rect(Rect2(sx * 20.0 - 4.0, -33.0, 8.0, 11.0), c.darkened(0.25))
		for i in 3:
			draw_line(Vector2(sx * 20.0 - 3.0 + float(i) * 3.0, -23.0), Vector2(sx * 20.0 - 4.0 + float(i) * 4.0, -17.0), c.darkened(0.1), 1.5)
	# thân rơm
	draw_rect(Rect2(-11.0, -36.0, 22.0, 24.0), c.darkened(0.3))
	draw_rect(Rect2(-10.0, -35.0, 20.0, 22.0), c)
	for i in 5:
		var y := -32.0 + float(i) * 4.0
		draw_line(Vector2(-9.0, y), Vector2(9.0, y + 1.5), c.darkened(0.18), 1.2)
	# dây buộc
	draw_rect(Rect2(-11.0, -22.0, 22.0, 2.5), wood_d)
	draw_rect(Rect2(-11.0, -34.0, 22.0, 2.5), wood_d)
	# đầu
	draw_circle(Vector2(0.0, -43.0), 9.0, c.darkened(0.35))
	draw_circle(Vector2(0.0, -43.0), 8.0, c.lightened(0.12))
	# mắt chéo và miệng
	draw_line(Vector2(-5.0, -46.0), Vector2(-1.5, -42.5), Color(0.18, 0.12, 0.08), 1.8)
	draw_line(Vector2(-1.5, -46.0), Vector2(-5.0, -42.5), Color(0.18, 0.12, 0.08), 1.8)
	draw_line(Vector2(1.5, -46.0), Vector2(5.0, -42.5), Color(0.18, 0.12, 0.08), 1.8)
	draw_line(Vector2(5.0, -46.0), Vector2(1.5, -42.5), Color(0.18, 0.12, 0.08), 1.8)
	draw_line(Vector2(-4.0, -39.5), Vector2(4.0, -39.5), Color(0.18, 0.12, 0.08), 1.6)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Bảng số liệu trên đầu bù nhìn: tên, sát thương lần trước nhận được, DoT mỗi giây,
## tổng sát thương / số đòn. Chỉ hiện khi vừa nhận sát thương và tồn tại 5 giây.
func _draw_dummy_overhead() -> void:
	var font := Assets.font()
	var fs := 12
	var step := float(fs + 3)
	var nm := display_name()
	var name_y := -head_height() - 6.0

	# tên luôn hiện; bảng số liệu chỉ hiện khi vừa nhận sát thương (DUMMY_SHOW_SECONDS giây)
	if _dummy_show_t <= 0.0:
		var nw0 := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
		draw_string(font, Vector2(-nw0 * 0.5 + 1.0, name_y + 1.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(-nw0 * 0.5, name_y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, label_color)
		return

	var lines: Array = []
	# dòng 1: sát thương lần trước nhận được (đòn trực tiếp gần nhất)
	if last_hit_t < 0.0:
		lines.append(["Sát thương: —", Color(0.78, 0.8, 0.86)])
	else:
		var hot := clampf(1.0 - (_clock - last_hit_t) / 1.2, 0.0, 1.0)
		var hcol := Color(1.0, 0.95, 0.55).lerp(Color(1.0, 0.62, 0.25), hot)
		lines.append(["Sát thương: %d%s" % [last_hit, "!" if last_hit_crit else ""], hcol])
	# dòng 2: DoT mỗi giây (cháy, bỏng lạnh, trúng độc...) + số hiệu ứng đang chạy
	var dps := dummy_dot_dps()
	var dot_n := dummy_dot_count()
	if dot_n > 0:
		lines.append(["DoT: %s/giây  (%d hiệu ứng, tổng %d)" % [UIKit.num(snappedf(dps, 0.1)), dot_n, dot_total], Color(0.65, 1.0, 0.55)])
	else:
		var dtxt2 := "DoT: 0/giây"
		if dot_total > 0:
			dtxt2 += "  (tổng %d)" % dot_total
		lines.append([dtxt2, Color(0.6, 0.72, 0.62)])
	# dòng 3: tổng sát thương, số đòn trực tiếp và số nhịp DoT
	lines.append(["Tổng: %d  (%d đòn, %d nhịp DoT)" % [total_damage, hit_count, dot_ticks], Color(0.82, 0.86, 0.95)])

	# khối số liệu nằm TRÊN tên; dòng đầu thấp nhất, các dòng sau cao dần
	var y0 := name_y - 14.0 - float(lines.size() - 1) * step
	var max_w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	for ln in lines:
		var w := font.get_string_size(str(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w > max_w:
			max_w = w
	# nền mờ cho dễ đọc trên nền sáng
	draw_rect(Rect2(-max_w * 0.5 - 5.0, y0 - float(fs) - 2.0, max_w + 10.0, float(lines.size()) * step + 5.0), Color(0.05, 0.06, 0.1, 0.62))
	var y := y0
	for ln in lines:
		var txt := str(ln[0])
		var lcol: Color = ln[1]
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(-w * 0.5 + 1.0, y + 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(-w * 0.5, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, lcol)
		y += step
	# tên vẽ sau cùng để nền bảng không che
	var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	draw_string(font, Vector2(-nw * 0.5 + 1.0, name_y + 1.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, Color(0, 0, 0, 0.85))
	draw_string(font, Vector2(-nw * 0.5, name_y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, label_color)


func _draw_crown() -> void:
	var w: float = clampf(body_size * 0.45, 7.0, 15.0)
	var h: float = w * 0.95
	var y0: float = -(head_height() - CROWN_SPACE) + 4.0
	var crown_tex := Assets.tex("misc/crown")  # ảnh vương miện do bạn vẽ; chưa có thì vẽ đa giác vàng bằng code
	if crown_tex != null:
		var cs: float = w * 2.4
		draw_texture_rect(crown_tex, Rect2(-cs * 0.5, y0 - cs * 0.9, cs, cs), false)
		return
	var gold := Color(1.0, 0.85, 0.3)
	var pts := PackedVector2Array([
		Vector2(-w, y0), Vector2(-w, y0 - h * 0.55), Vector2(-w * 0.5, y0 - h * 0.25), Vector2(0.0, y0 - h),
		Vector2(w * 0.5, y0 - h * 0.25), Vector2(w, y0 - h * 0.55), Vector2(w, y0),
	])
	draw_colored_polygon(pts, gold)
	var outline: PackedVector2Array = pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(0.45, 0.3, 0.05), 1.2)
	draw_circle(Vector2(0.0, y0 - h * 0.4), maxf(1.6, w * 0.17), label_color.lightened(0.2))


func _draw_ground_fx() -> void:
	# trạng thái từ kỹ năng người chơi — chỉ vẽ hình tạm bằng code khi id đó CHƯA có sprite sheet
	# trong assets/effects/status_fx/ (có ảnh thì StatusFx đã vẽ, khỏi chồng hai lớp).
	if frozen_t > 0.0 and not StatusFx.has("freeze"):
		draw_circle(Vector2.ZERO, body_size + 5.0, Color(0.55, 0.85, 1.0, 0.35))
		draw_arc(Vector2.ZERO, body_size + 5.0, 0.0, TAU, 24, Color(0.75, 0.95, 1.0, 0.9), 2.5)
	if rooted_t > 0.0 and not StatusFx.has("root"):
		draw_arc(Vector2.ZERO, body_size + 3.0, 0.0, TAU, 24, Color(0.3, 0.8, 0.3, 0.95), 3.0)
	if stun_t > 0.0 and not StatusFx.has("stun"):  # choáng: ba ngôi sao vàng quay trên đầu
		for i in 3:
			var ang := anim_time * 5.0 + TAU * float(i) / 3.0
			draw_circle(Vector2(cos(ang) * (body_size + 2.0), -body_size * 1.6 + sin(ang) * 3.0), 2.6, Color(1.0, 0.92, 0.35, 0.95))
	if not _dots.is_empty() and not StatusFx.has(str(_dots[0].get("kind", "dot"))):
		draw_arc(Vector2.ZERO, body_size + 7.0, 0.0, TAU, 24, Color(_dots[0]["col"], 0.5 + 0.4 * sin(anim_time * 8.0)), 2.0)
	if weaken_t > 0.0 and not StatusFx.has("weaken"):
		draw_arc(Vector2.ZERO, body_size + 9.0, 0.0, TAU, 24, Color(0.6, 0.6, 0.6, 0.7), 1.5)
	if paralyze_t > 0.0 and not StatusFx.has("paralyze"):  # tê liệt: tia điện xanh tím nhấp nháy quanh người
		var pcol := Color(0.62, 0.78, 1.0, 0.55 + 0.4 * sin(anim_time * 14.0))
		draw_arc(Vector2.ZERO, body_size + 6.0, 0.0, TAU, 24, pcol, 2.0)
		for i in 4:
			var a := anim_time * 6.0 + TAU * float(i) / 4.0
			var p0 := Vector2(cos(a), sin(a)) * (body_size + 3.0)
			var p1 := Vector2(cos(a + 0.7), sin(a + 0.7)) * (body_size + 9.0)
			draw_line(p0, p1, Color(0.85, 0.93, 1.0, 0.9), 1.6)
	if rank == "normal" and _emerge_t <= 0.0:
		return
	var pulse := 0.5 + 0.5 * sin(anim_time * 4.0)
	var col: Color = label_color
	var r := body_size + 6.0
	if _emerge_t > 0.0:
		var total := maxf(0.1, float(def.get("emerge", 1.2)))
		var k := 1.0 - clampf(_emerge_t / total, 0.0, 1.0)
		draw_circle(Vector2.ZERO, r * 1.6 * k, Color(col.r, col.g, col.b, 0.25))
		draw_arc(Vector2.ZERO, r * 1.6, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.8 * (1.0 - k)), 2.0)
	if rank == "normal":
		return
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.45 + 0.4 * pulse), 2.0 if rank == "elite" else 3.0)
	if rank == "boss":
		draw_arc(Vector2.ZERO, r + 5.0, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.25 + 0.25 * pulse), 1.5)
	if rank == "chieftain":
		draw_arc(Vector2.ZERO, r + 4.0, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.2 + 0.25 * pulse), 1.5)
		for k in 4:  # bốn đốm sáng xoay quanh chân Thủ lĩnh
			var ang: float = anim_time * 1.6 + float(k) * TAU * 0.25
			draw_circle(Vector2.from_angle(ang) * (r + 8.0), 2.5, Color(col.r, col.g, col.b, 0.85))
	if _enraged:
		draw_arc(Vector2.ZERO, r + 9.0, 0.0, TAU, 40, Color(1.0, 0.1, 0.1, 0.4 + 0.4 * pulse), 2.5)
