class_name DefenseMode
extends Node
## Chế độ phó bản phòng thủ: bảo vệ Thiên Thạch ở trung tâm map. Quái ra từng đợt (mỗi đợt = một tầng) từ cổng đầu mỗi tuyến đường,
## đi theo tuyến đến thiên thạch và đập phá nó. Thiên thạch nổ = thất bại; thông hết các tầng = thắng.
##
## Dữ liệu:
##   data/maps/<map>.json  khối "defense": {"core": [x, y] (ô), "lanes": [{"name", "points": [[x, y], ...], "color"?}]}
##                         điểm đầu của tuyến là cổng sinh quái, điểm cuối gần thiên thạch.
##   data/dungeons.json    luật vào, thiên thạch, hệ số theo tầng, danh sách "waves" (xem README, mục Phó bản).
## Do World tạo ra khi map có khối "defense" (World._start_defense).

enum Phase { PREP, WAVE, BREAK, WIN, LOSE }

var world: World = null
var dungeon_id: String = ""
var def: Dictionary = {}
var phase: Phase = Phase.PREP
var wave_i: int = -1  ## chỉ số đợt đang đánh (bắt đầu từ 0), -1 = chưa bắt đầu
var core: MeteorCore = null
var lanes: Array = []  ## mỗi phần tử: {"name": String, "points": Array (Vector2 pixel), "color": Color}
var result: Dictionary = {}  ## khi kết thúc: {"won": bool, "floors": số tầng đã vượt, "text": mô tả phần thưởng}

var _timer: float = 0.0
var _wave_t: float = 0.0
var _queue: Array = []  ## các lượt sinh quái của đợt hiện tại: {"t", "monster", "rank", "lane"}
var _revive_t: float = -1.0
var _layer: LaneLayer = null
var _banner: String = ""
var _banner_sub: String = ""
var _banner_t: float = 0.0
## Hướng tấn công: mỗi đợt chỉ ra từ MỘT tuyến (chọn ngẫu nhiên), trừ đợt ghi "lane": "all".
## Kế hoạch = {"lanes": [chỉ số tuyến], "multi": bool}. _next chốt ngay khi bắt đầu đếm ngược để người chơi kịp chuẩn bị.
var _next: Dictionary = {}  ## đợt kế tiếp (đang chuẩn bị / nghỉ)
var _cur: Dictionary = {}  ## đợt đang đánh
var _last_lane: int = -1  ## tuyến của đợt trước (để không lặp lại)
var _warned: bool = false

const COMPASS: Array = ["Đông", "Đông Bắc", "Bắc", "Tây Bắc", "Tây", "Tây Nam", "Nam", "Đông Nam"]
const COMPASS_WORDS: Array = ["Bắc", "bắc", "Nam", "nam", "Đông", "đông", "Tây", "tây", "BẮC", "NAM", "ĐÔNG", "TÂY"]


func setup(p_world: World, p_dungeon_id: String) -> void:
	world = p_world
	dungeon_id = p_dungeon_id
	def = Dungeons.def_of(dungeon_id)
	var df: Dictionary = world.map_def.get("defense", {})
	# tuyến đường: đổi ô -> pixel (tâm ô)
	var li := 0
	for raw in df.get("lanes", []):
		var ld: Dictionary = raw
		var pts: Array = []
		for pt in ld.get("points", []):
			pts.append(world._tile_to_px(pt, 0.5))
		var col: Color = LaneLayer.default_color(li)
		if ld.has("color"):
			col = Color.from_string(str(ld["color"]), col)
		lanes.append({"name": str(ld.get("name", "Tuyến %d" % (li + 1))), "points": pts, "color": col})
		li += 1
	var cp: Array = df.get("core", [int(world.cols * 0.5), int(world.rows * 0.5)])
	var core_px: Vector2 = world._tile_to_px(cp, 0.5)
	core = MeteorCore.new()
	core.setup(def.get("core", {}), core_px)
	world.entities.add_child(core)
	core.exploded.connect(_on_core_exploded)
	_layer = LaneLayer.new()
	_layer.setup(self)
	world.fx_floor.add_child(_layer)
	phase = Phase.PREP
	_timer = float(def.get("prepare_seconds", 20.0))
	_plan_next()
	Game.msg("%s: bảo vệ %s qua %d tầng. Đợt đầu bắt đầu sau %d giây." % [str(def.get("name", "Phó bản")), core.core_name, wave_count(), int(_timer)], Color(0.7, 0.85, 1.0))
	_announce_next(1, "Chuẩn bị phòng thủ!", 5.0)


# ------------------------------------------------------------------ truy vấn
func waves() -> Array:
	return Dungeons.waves(dungeon_id)


func wave_count() -> int:
	return waves().size()


func exit_map() -> String:
	return str(def.get("exit_map", DB.cfg("respawn_map", "village")))


func is_over() -> bool:
	return phase == Phase.WIN or phase == Phase.LOSE


func current_wave() -> Dictionary:
	var ws := waves()
	if wave_i >= 0 and wave_i < ws.size():
		return ws[wave_i]
	return {}


func alive_units() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("defense_units"):
		if is_instance_valid(n) and not (n as Monster).dead:
			out.append(n)
	return out


func lane_counts() -> Array:
	var counts: Array = []
	for i in lanes.size():
		counts.append(0)
	for n in alive_units():
		var li := int((n as Monster).get_meta("lane", -1))
		if li >= 0 and li < counts.size():
			counts[li] = int(counts[li]) + 1
	return counts


## Tuyến sắp có quái ra trong vài giây tới (để vẽ cổng nhấp nháy).
func lanes_incoming() -> Array:
	var out: Array = []
	if phase != Phase.WAVE:
		return out
	for e in _queue:
		if float(e["t"]) - _wave_t <= 3.0 and not (int(e["lane"]) in out):
			out.append(int(e["lane"]))
	return out


## ------------------------------------------------------------------ hướng tấn công
func _attack_cfg() -> Dictionary:
	var a: Variant = def.get("attack_lane", {})
	return a if typeof(a) == TYPE_DICTIONARY else {}


func _warn_seconds() -> float:
	return maxf(0.0, float(_attack_cfg().get("warn_seconds", 5.0)))


## Vị trí cổng (pixel) của một tuyến.
func lane_gate(i: int) -> Vector2:
	if i < 0 or i >= lanes.size():
		return Vector2.ZERO
	var pts: Array = lanes[i]["points"]
	if pts.is_empty():
		return Vector2.ZERO
	var g: Vector2 = pts[0]
	return g


## Hướng la bàn của cổng so với thiên thạch (Bắc = phía trên màn hình).
func lane_compass(i: int) -> String:
	if core == null or i < 0 or i >= lanes.size():
		return ""
	var d: Vector2 = lane_gate(i) - core.global_position
	if d.length() < 8.0:
		return ""
	var a := atan2(-d.y, d.x)
	return str(COMPASS[posmod(int(round(a / (PI / 4.0))), 8)])


## Tên hiển thị của một tuyến; tên chưa nói hướng thì thêm hướng la bàn: "Tuyến 2 (Đông Bắc)".
func lane_label(i: int) -> String:
	if i < 0 or i >= lanes.size():
		return ""
	var nm := str(lanes[i]["name"])
	for wd in COMPASS_WORDS:
		if nm.contains(str(wd)):
			return nm
	var c := lane_compass(i)
	return nm if c == "" else "%s (%s)" % [nm, c]


func plan_text(plan: Dictionary) -> String:
	if plan.is_empty():
		return ""
	if bool(plan.get("multi", false)):
		return "TẤT CẢ CÁC HƯỚNG"
	var parts: Array = []
	for i in plan.get("lanes", []):
		parts.append(lane_label(int(i)))
	return " + ".join(parts)


## Chọn tuyến cho đợt w. "lane" của đợt: "auto" / không ghi (theo luật phó bản: mặc định 1 tuyến ngẫu nhiên),
## "random" (1 tuyến ngẫu nhiên), "all" (mọi tuyến, nhóm quái tự chia theo "lane" của nhóm),
## một số (tuyến cố định) hoặc danh sách số (ngẫu nhiên trong danh sách).
func _pick_plan(w: Dictionary) -> Dictionary:
	var n := lanes.size()
	var every: Array = []
	for i in n:
		every.append(i)
	if n <= 1:
		return {"lanes": every, "multi": false}
	var spec: Variant = w.get("lane", "auto")
	var multi := false
	var pool: Array = []
	match typeof(spec):
		TYPE_INT, TYPE_FLOAT:
			pool.append(posmod(int(spec), n))
		TYPE_ARRAY:
			for v in spec:
				if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
					var li := posmod(int(v), n)
					if not (li in pool):
						pool.append(li)
		_:
			var s := str(spec)
			if s == "all":
				multi = true
			elif s == "random":
				pool = every.duplicate()
			else:
				multi = str(_attack_cfg().get("mode", "one")) == "all"
				pool = every.duplicate()
	if multi:
		_last_lane = -1
		return {"lanes": every, "multi": true}
	if pool.is_empty():
		pool = every.duplicate()
	if pool.size() > 1 and bool(_attack_cfg().get("avoid_repeat", true)) and _last_lane in pool:
		pool.erase(_last_lane)
	var pick: int = int(pool[randi() % pool.size()])
	_last_lane = pick
	return {"lanes": [pick], "multi": false}


## Chốt hướng cho đợt kế tiếp. Gọi ngay sau khi đặt _timer của giai đoạn chuẩn bị / nghỉ.
func _plan_next() -> void:
	var ni := wave_i + 1
	var ws := waves()
	if ni < 0 or ni >= ws.size():
		_next = {}
		return
	_next = _pick_plan(ws[ni])
	_warned = _timer <= _warn_seconds()  # đếm ngược quá ngắn: bỏ lần cảnh báo thứ hai


## Báo hướng của đợt kế tiếp: chữ lớn 2 dòng + thông báo trong khung chat + vòng sáng ở cổng.
func _announce_next(floor_no: int, title: String, secs: float) -> void:
	if _next.is_empty():
		_show_banner(title, secs)
		return
	var txt := plan_text(_next)
	_show_banner(title, secs, "Tầng %d tấn công từ: %s" % [floor_no, txt])
	Game.msg("Tầng %d sẽ tấn công từ hướng %s! Hãy chuẩn bị." % [floor_no, txt], Color(1.0, 0.75, 0.3))
	_ping_gates(_next)


func _warn_now() -> void:
	if _next.is_empty():
		return
	var txt := plan_text(_next)
	_show_banner("SẮP TẤN CÔNG!", 3.0, "Quái đến từ: %s" % txt)
	Game.msg("Cảnh báo: còn %d giây! Quái sắp tấn công từ hướng %s." % [int(ceil(_timer)), txt], Color(1.0, 0.55, 0.3))
	_ping_gates(_next)


func _ping_gates(plan: Dictionary) -> void:
	if bool(plan.get("multi", false)):
		return
	for i in plan.get("lanes", []):
		var col: Color = lanes[int(i)]["color"]
		world.spawn_effect("ring", lane_gate(int(i)), 64.0, col, 1.0)


## Cho HUD và LaneLayer: kind 0 = không có, 1 = sắp tấn công (đang chuẩn bị / nghỉ), 2 = đang tấn công.
func lane_alert() -> Dictionary:
	var plan: Dictionary = {}
	var kind := 0
	match phase:
		Phase.PREP, Phase.BREAK:
			plan = _next
			kind = 1
		Phase.WAVE:
			plan = _cur
			kind = 2
	if plan.is_empty():
		return {"kind": 0, "lanes": [], "multi": false, "text": "", "timer": 0.0, "gates": []}
	var lst: Array = plan["lanes"]
	var gates: Array = []
	for i in lst:
		gates.append(lane_gate(int(i)))
	return {"kind": kind, "lanes": lst, "multi": bool(plan.get("multi", false)), "text": plan_text(plan), "timer": maxf(0.0, _timer) if kind == 1 else 0.0, "gates": gates}


## Thông tin cho HUD.
func status() -> Dictionary:
	var w := current_wave()
	var timer_left := _timer if (phase == Phase.PREP or phase == Phase.BREAK) else 0.0
	var next_i := wave_i + 1
	var nw: Dictionary = {}
	if next_i >= 0 and next_i < wave_count():
		nw = waves()[next_i]
	return {
		"name": str(def.get("name", "Phó bản")),
		"phase": int(phase),
		"floor": maxi(0, wave_i + 1),
		"floors": wave_count(),
		"wave_name": str(w.get("name", "")),
		"next_name": str(nw.get("name", "")),
		"next_boss": Dungeons.is_boss_wave(nw) if not nw.is_empty() else false,
		"boss_wave": Dungeons.is_boss_wave(w) if not w.is_empty() else false,
		"timer": timer_left,
		"core_hp": core.hp if core != null else 0,
		"core_max": core.max_hp if core != null else 1,
		"core_ratio": core.hp_ratio() if core != null else 0.0,
		"alive": alive_units().size(),
		"to_spawn": _queue.size(),
		"lane_names": lanes.map(func(l: Dictionary) -> String: return str(l["name"])),
		"lane_counts": lane_counts(),
		"revive_left": maxf(0.0, _revive_t),
		"banner": _banner if _banner_t > 0.0 else "",
		"banner_sub": _banner_sub if _banner_t > 0.0 else "",
		"alert": lane_alert(),
		"result": result,
	}


# ------------------------------------------------------------------ vòng lặp
func _process(delta: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= delta
	_tick_revive(delta)
	match phase:
		Phase.PREP, Phase.BREAK:
			_timer -= delta
			if not _warned and _timer > 0.0 and _timer <= _warn_seconds():
				_warned = true
				_warn_now()
			if _timer <= 0.0:
				_start_wave()
		Phase.WAVE:
			_tick_wave(delta)


func _show_banner(text: String, secs: float, sub: String = "") -> void:
	_banner = text
	_banner_sub = sub
	_banner_t = secs


func _start_wave() -> void:
	wave_i += 1
	if wave_i >= wave_count():
		_win()
		return
	phase = Phase.WAVE
	_wave_t = 0.0
	var w := current_wave()
	_cur = _next if not _next.is_empty() else _pick_plan(w)  # đã chốt từ lúc bắt đầu đếm ngược
	_next = {}
	_queue = _build_queue(w, _cur)
	var nm := str(w.get("name", ""))
	var title := nm if nm != "" else "Tầng %d" % (wave_i + 1)
	title += "  (%d/%d)" % [wave_i + 1, wave_count()]
	var dir_txt := plan_text(_cur)
	_show_banner(title, 4.0, "Quái tấn công từ: %s" % dir_txt)
	if Dungeons.is_boss_wave(w):
		Game.msg("%s: ĐỢT BOSS! Quái mạnh tấn công từ hướng %s." % [title, dir_txt], Color(1.0, 0.5, 0.3))
	else:
		Game.msg("%s: quái tấn công từ hướng %s." % [title, dir_txt], Color(0.85, 0.92, 1.0))


## Dựng lịch sinh quái của một đợt. Mỗi nhóm: "count" con, cách nhau "interval" giây, bắt đầu sau "delay" giây.
## Đợt một hướng (mặc định): mọi nhóm đều ra ở tuyến đã chốt trong plan, "lane" của nhóm bị bỏ qua.
## Đợt nhiều hướng (plan.multi): "lane" của nhóm là "all" (luân phiên cả các tuyến), "random", một số hoặc danh sách số.
func _build_queue(w: Dictionary, plan: Dictionary) -> Array:
	var q: Array = []
	var n_lanes := maxi(1, lanes.size())
	var multi: bool = bool(plan.get("multi", false))
	var chosen: Array = plan.get("lanes", [])
	var one_lane: int = int(chosen[0]) if not chosen.is_empty() else 0
	var offset := 0
	for raw in w.get("groups", []):
		var g: Dictionary = raw
		var count := maxi(1, int(g.get("count", 1)))
		var interval := maxf(0.05, float(g.get("interval", 1.0)))
		var delay := maxf(0.0, float(g.get("delay", 0.0)))
		var spec: Variant = g.get("lane", "all")
		var rand_lane: bool = typeof(spec) == TYPE_STRING and str(spec) == "random"
		var pool: Array = _lane_pool(spec, n_lanes)
		for k in count:
			var li: int = one_lane
			if multi:
				li = randi() % n_lanes if rand_lane else int(pool[(k + offset) % pool.size()])
			q.append({"t": delay + float(k) * interval, "monster": str(g.get("monster", "")), "rank": str(g.get("rank", "normal")), "lane": li})
		offset += 1
	q.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	return q


func _lane_pool(spec: Variant, n_lanes: int) -> Array:
	var pool: Array = []
	match typeof(spec):
		TYPE_INT, TYPE_FLOAT:
			pool.append(posmod(int(spec), n_lanes))
		TYPE_ARRAY:
			for v in spec:
				pool.append(posmod(int(v), n_lanes))
	if pool.is_empty():
		for i in n_lanes:
			pool.append(i)
	return pool


func _tick_wave(delta: float) -> void:
	_wave_t += delta
	while not _queue.is_empty() and float((_queue[0] as Dictionary)["t"]) <= _wave_t:
		var e: Dictionary = _queue.pop_front()
		_spawn_unit(str(e["monster"]), str(e["rank"]), int(e["lane"]))
	if _queue.is_empty() and alive_units().is_empty():
		_wave_cleared()
	elif _wave_t > float(def.get("wave_timeout_seconds", 600.0)):  # chống kẹt: quái sót lại tan biến
		for u in alive_units():
			(u as Monster).vanish()
		_queue.clear()
		Game.msg("Quái còn sót lại đã tan biến.", Color(0.8, 0.8, 0.8))


func _spawn_unit(monster_id: String, rank: String, lane_i: int) -> void:
	if lanes.is_empty() or not DB.monsters.has(monster_id):
		return
	var lane: Dictionary = lanes[clampi(lane_i, 0, lanes.size() - 1)]
	var pts: Array = lane["points"]
	if pts.is_empty():
		return
	var start: Vector2 = pts[0]
	var pos := start + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
	if world.is_solid_at(pos):
		pos = start
	var mode := ""
	match rank:
		"elite":
			mode = "elite"
		"chieftain":
			mode = "chieftain"
	var m := world.spawn_monster_at(monster_id, pos, mode)
	if m == null:
		return
	var sc := Dungeons.scale_for(dungeon_id, wave_i + 1)
	m.apply_floor_scale(float(sc["hp"]), float(sc["atk"]), float(sc["def"]))
	m.drop_scale = float(def.get("drop_scale", 1.0))
	var cd: Dictionary = def.get("core_damage", {})
	m.start_march(pts.slice(1), core, float(def.get("engage_range", 120.0)), float(cd.get(m.rank, 1.0)))
	m.set_meta("lane", clampi(lane_i, 0, lanes.size() - 1))
	if m.rank != "normal":
		world.spawn_effect("ring", pos, 44.0, Monster.RANK_COLORS.get(m.rank, Color.WHITE), 0.8)
		Game.msg("%s xuất hiện ở tuyến %s!" % [m.display_name(), str(lane["name"])], Monster.RANK_COLORS.get(m.rank, Color.WHITE))


func _wave_cleared() -> void:
	var w := current_wave()
	var rw: Variant = w.get("reward", {})
	if typeof(rw) == TYPE_DICTIONARY and not (rw as Dictionary).is_empty():
		Game.pd.give_reward(rw)
		Game.msg("Hoàn thành tầng %d: %s" % [wave_i + 1, Dungeons.reward_text(rw)], Color(0.6, 1.0, 0.7))
	Game.pd.dungeon_record(dungeon_id, wave_i + 1, false)
	if wave_i + 1 >= wave_count():
		_win()
		return
	var cc: Dictionary = def.get("core", {})
	var heal_r := float(cc.get("heal_between_waves", 0.0))
	if heal_r > 0.0:
		core.heal_ratio(heal_r)
	phase = Phase.BREAK
	_timer = float(def.get("wave_gap_seconds", 12.0))
	_cur = {}
	_plan_next()
	var nxt := wave_i + 2
	Game.msg("Tầng %d xong. Tầng %d bắt đầu sau %d giây." % [wave_i + 1, nxt, int(_timer)], Color(0.85, 0.92, 1.0))
	_announce_next(nxt, "Hoàn thành tầng %d!" % (wave_i + 1), 4.0)
	Game.save_game()


func _win() -> void:
	if is_over():
		return
	phase = Phase.WIN
	var cr: Variant = def.get("clear_reward", {})
	var text := ""
	if typeof(cr) == TYPE_DICTIONARY and not (cr as Dictionary).is_empty():
		Game.pd.give_reward(cr)
		text = Dungeons.reward_text(cr)
	Game.pd.dungeon_record(dungeon_id, wave_count(), true)
	result = {"won": true, "floors": wave_count(), "text": text}
	_show_banner("THÔNG QUAN!", 6.0)
	Game.msg("Bạn đã bảo vệ %s thành công! %s" % [core.core_name, text], Color(1.0, 0.9, 0.4))
	world.spawn_effect("ring", core.global_position, 160.0, Color(1.0, 0.9, 0.4), 1.4)
	Game.save_game()


func _on_core_exploded() -> void:
	if is_over():
		return
	phase = Phase.LOSE
	_queue.clear()
	for u in alive_units():
		(u as Monster).vanish()
	var cleared := maxi(0, wave_i)  # đợt đang đánh dở không tính
	Game.pd.dungeon_record(dungeon_id, cleared, false)
	result = {"won": false, "floors": cleared, "text": ""}
	_show_banner("THIÊN THẠCH ĐÃ NỔ!", 6.0)
	Game.msg("%s đã nổ! Thất bại ở tầng %d." % [core.core_name, wave_i + 1], Color(1.0, 0.4, 0.3))
	Game.save_game()


# ------------------------------------------------------------------ người chơi
## Người chơi gục: không phạt, không về làng, hồi sinh ngay tại điểm xuất phát sau "revive_seconds".
func on_player_died() -> void:
	_revive_t = maxf(1.0, float(def.get("revive_seconds", 8.0)))
	Game.msg("Bạn đã gục ngã! Hồi sinh sau %d giây." % int(_revive_t), Color(1, 0.5, 0.5))


func _tick_revive(delta: float) -> void:
	if _revive_t < 0.0:
		return
	_revive_t -= delta
	if _revive_t > 0.0:
		return
	_revive_t = -1.0
	var p: Player = world.player
	if p == null or not is_instance_valid(p):
		return
	var spawns: Dictionary = world.map_def.get("spawns", {})
	var tile: Array = spawns.get("default", [int(world.cols * 0.5), int(world.rows * 0.5)])
	p.revive_at(world._tile_to_px(tile, 0.5))
	world.spawn_effect("ring", p.global_position, 50.0, Color(0.6, 1.0, 0.7), 0.7)
	Game.msg("Bạn đã hồi sinh!", Color(0.6, 1.0, 0.7))


## Bỏ qua thời gian chờ (chuẩn bị / nghỉ giữa đợt) để bắt đầu đợt kế tiếp ngay.
func skip_wait() -> bool:
	if phase == Phase.PREP or phase == Phase.BREAK:
		_timer = 0.0
		return true
	return false


## Rời phó bản về làng (thắng, thua hay bỏ cuộc giữa chừng đều được; bỏ giữa chừng thì mất lượt).
func leave() -> void:
	Game.dungeon_run = {}
	Game.change_map(exit_map())


# ------------------------------------------------------------------ GM
func gm_skip_wave() -> void:
	if phase != Phase.WAVE:
		skip_wait()
		return
	_queue.clear()
	for u in alive_units():
		(u as Monster).vanish()


func gm_heal_core() -> void:
	if core != null:
		core.heal_ratio(1.0)


# ------------------------------------------------------------------ vẽ tuyến đường lên mặt đất
class LaneLayer:
	extends Node2D
	## Vẽ đường đi của quái: chấm sáng chạy từ cổng về thiên thạch, cổng nhấp nháy khi sắp có quái ra.

	const COLORS: Array = [
		Color(0.45, 0.75, 1.0), Color(1.0, 0.7, 0.35), Color(0.5, 0.95, 0.55), Color(0.85, 0.55, 1.0),
		Color(1.0, 0.5, 0.55), Color(0.95, 0.9, 0.45),
	]

	var _mode: DefenseMode = null
	var _t: float = 0.0

	static func default_color(i: int) -> Color:
		return COLORS[i % COLORS.size()]

	func setup(m: DefenseMode) -> void:
		_mode = m

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if _mode == null:
			return
		var incoming: Array = _mode.lanes_incoming()
		var al: Dictionary = _mode.lane_alert()
		var kind := int(al["kind"])  # 0 không báo, 1 sắp tấn công, 2 đang tấn công
		var focus: Array = al["lanes"]
		var multi: bool = bool(al["multi"])
		var font := Assets.font()
		for i in _mode.lanes.size():
			var lane: Dictionary = _mode.lanes[i]
			var pts: Array = lane["points"]
			if pts.size() < 2:
				continue
			var col: Color = lane["color"]
			var is_focus: bool = kind != 0 and (multi or i in focus)
			var dim: bool = kind != 0 and not is_focus  # tuyến không bị tấn công đợt này: làm mờ
			var fade := 0.4 if dim else 1.0
			var total := 0.0
			for k in range(1, pts.size()):
				total += (pts[k - 1] as Vector2).distance_to(pts[k])
			var d := fmod(_t * (90.0 if is_focus else 40.0), 56.0)
			while d < total:
				draw_circle(_point_at(pts, d), 3.6 if is_focus else 2.6, Color(col.r, col.g, col.b, 0.8 if is_focus else 0.34 * fade))
				d += 56.0
			var gate: Vector2 = pts[0]
			var hot: bool = is_focus or i in incoming
			var pulse := 0.5 + 0.5 * sin(_t * (9.0 if hot else 2.5))
			draw_arc(gate, 22.0 + (4.0 * pulse if hot else 0.0), 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.9 if hot else 0.45 * fade), 3.0)
			draw_circle(gate, 18.0, Color(col.r, col.g, col.b, (0.22 + 0.25 * pulse) if hot else 0.22 * fade))
			if is_focus:
				draw_arc(gate, 34.0 + 8.0 * pulse, 0.0, TAU, 40, Color(1.0, 0.85, 0.4, 0.35 + 0.4 * pulse), 2.0)
			var nm := _mode.lane_label(i)
			var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(font, gate + Vector2(-w * 0.5 + 1.0, -27.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0, 0, 0, 0.8 * fade))
			draw_string(font, gate + Vector2(-w * 0.5, -28.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col.r, col.g, col.b, 0.95 * fade))
			if is_focus:
				var tag := "ĐANG TẤN CÔNG" if kind == 2 else "SẮP TẤN CÔNG  %ds" % int(ceil(float(al["timer"])))
				var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				var ta := 0.75 + 0.25 * pulse if kind == 1 else 1.0
				draw_string(font, gate + Vector2(-tw * 0.5 + 1.0, 49.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.85))
				draw_string(font, gate + Vector2(-tw * 0.5, 48.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.82, 0.35, ta))

	func _point_at(pts: Array, dist: float) -> Vector2:
		var left := dist
		for k in range(1, pts.size()):
			var a: Vector2 = pts[k - 1]
			var b: Vector2 = pts[k]
			var seg := a.distance_to(b)
			if left <= seg:
				return a.lerp(b, left / maxf(0.001, seg))
			left -= seg
		return pts[pts.size() - 1]
