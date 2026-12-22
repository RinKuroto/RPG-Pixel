class_name RoamingBosses
extends Node
## Boss xuất hiện ngẫu nhiên: không đứng cố định ở một bãi mà thỉnh thoảng "đến" một trong các map được cài trước,
## có thông báo trên màn hình, rồi đi tuần khắp map và săn người chơi (AI trong Monster, trạng thái PATROL).
##
## Khai báo: khối "roaming" trong monsters.json của một quái có "rank": "boss" (soạn trong map editor: Sửa Quái > tab Ngẫu nhiên):
##   enabled      bật / tắt (mặc định true)
##   maps         danh sách map có thể xuất hiện (bỏ qua map an toàn và map phó bản)
##   weight       trọng số khi nhiều Boss cùng đủ điều kiện (mặc định 1)
##   chance       xác suất xuất hiện mỗi lần quay (mặc định 0.5)
##   min_level    cấp người chơi tối thiểu (mặc định 0)
##   lifetime     giây tồn tại nếu không bị hạ (mặc định 900); đang giao chiến thì chưa biến mất
##   cooldown     giây chờ sau khi bị hạ hoặc biến mất mới được quay lại (mặc định 1800)
##   announce     câu thông báo, dùng {boss} và {map} (mặc định "{boss} xuất hiện tại {map}!")
##   announce_color  màu thông báo
##   intro        cảnh mở màn khi Boss phát hiện người chơi lần đầu (xem BossScene); thêm "first_only": true để chỉ phát một lần duy nhất
##   outro        cảnh phát sau khi Boss bị hạ
## Cùng với các khoá quái thường dùng: aggro_range (tầm phát hiện), leash_range (xa hơn thì mất dấu), patrol_speed (hệ số tốc độ lúc đi tuần, 0.7),
## hunt_bias (0-1: tỉ lệ điểm tuần tra chọn gần người chơi, 0.35), humanoid (hình tạm dáng người cầm kiếm).
## Chung toàn game: config.json -> "roaming_boss": {"enabled", "first_roll_seconds", "roll_seconds": [nhỏ, lớn], "max_active"}.
##
## Trạng thái nằm trong PlayerData.roaming (lưu theo từng nhân vật, tính theo giờ thật nên thoát game vẫn còn hiệu lực):
##   next_roll (giây unix), active {id: {"map", "until", "hp"}}, cooldown {id: giây unix}, intro_seen {id: true}

var _acc: float = 0.0


# ------------------------------------------------------------------ dữ liệu
static func cfg_num(key: String, default_value: float) -> float:
	var c: Variant = DB.cfg("roaming_boss", {})
	if c is Dictionary:
		return float((c as Dictionary).get(key, default_value))
	return default_value


static func enabled() -> bool:
	var c: Variant = DB.cfg("roaming_boss", {})
	return not (c is Dictionary) or bool((c as Dictionary).get("enabled", true))


## id Boss -> khối "roaming" của các Boss đang bật.
static func defs() -> Dictionary:
	var out: Dictionary = {}
	for id in DB.monsters:
		var m: Dictionary = DB.monsters[id]
		var r: Variant = m.get("roaming", null)
		if r is Dictionary and bool((r as Dictionary).get("enabled", true)) and str(m.get("rank", "")) == "boss":
			out[str(id)] = r
	return out


static func state() -> Dictionary:
	if Game.pd == null:
		return {}
	var s: Dictionary = Game.pd.roaming
	for k in ["active", "cooldown", "intro_seen"]:
		if not (s.get(k) is Dictionary):
			s[k] = {}
	return s


static func saved_hp(id: String) -> float:
	var a: Variant = state().get("active", {})
	if a is Dictionary and (a as Dictionary).get(id) is Dictionary:
		return clampf(float(((a as Dictionary)[id] as Dictionary).get("hp", 1.0)), 0.01, 1.0)
	return 1.0


## Map hợp lệ trong danh sách "maps" của Boss: có file map, không an toàn, không phải map phó bản.
static func allowed_maps(r: Dictionary) -> Array:
	var out: Array = []
	for mid in r.get("maps", []):
		var md: Dictionary = DB.maps.get(str(mid), {})
		if not md.is_empty() and not bool(md.get("safe", false)) and not md.has("defense"):
			out.append(str(mid))
	return out


static func _map_name(map_id: String) -> String:
	return str(DB.maps.get(map_id, {}).get("name", map_id))


static func _boss_name(id: String) -> String:
	return str(DB.monsters.get(id, {}).get("name", id))


# ------------------------------------------------------------------ vòng lặp
func _process(delta: float) -> void:
	if Game.pd == null or Game.world == null or not enabled():
		return
	_acc += delta
	if _acc < 1.0:
		return
	_acc = 0.0
	var s := state()
	var now := Time.get_unix_time_from_system()
	_expire(s, now)
	if Game.dying or Game.world.get("defense") != null:  # đang gục hoặc trong phó bản: không quay
		return
	var nr := float(s.get("next_roll", 0.0))
	if nr <= 0.0:
		s["next_roll"] = now + cfg_num("first_roll_seconds", 120.0)
		return
	if now < nr:
		return
	var rs: Variant = (DB.cfg("roaming_boss", {}) as Dictionary).get("roll_seconds", [240, 480]) if DB.cfg("roaming_boss", {}) is Dictionary else [240, 480]
	var lo := 240.0
	var hi := 480.0
	if rs is Array and (rs as Array).size() >= 2:
		lo = float(rs[0])
		hi = maxf(lo, float(rs[1]))
	s["next_roll"] = now + randf_range(lo, hi)
	_roll(s, now)


func _roll(s: Dictionary, now: float) -> void:
	var act: Dictionary = s["active"]
	if act.size() >= int(cfg_num("max_active", 1)):
		return
	var cd: Dictionary = s["cooldown"]
	var all := defs()
	var pool: Array = []
	var total := 0.0
	for id in all:
		var r: Dictionary = all[id]
		var wgt := maxf(0.0, float(r.get("weight", 1.0)))
		if act.has(id) or float(cd.get(id, 0.0)) > now or wgt <= 0.0:
			continue
		if Game.pd.level < int(r.get("min_level", 0)) or allowed_maps(r).is_empty():
			continue
		pool.append([str(id), wgt])
		total += wgt
	if pool.is_empty():
		return
	var x := randf() * total
	var chosen := str((pool[pool.size() - 1] as Array)[0])
	for e in pool:
		x -= float((e as Array)[1])
		if x <= 0.0:
			chosen = str((e as Array)[0])
			break
	var rc: Dictionary = all[chosen]
	if randf() > clampf(float(rc.get("chance", 0.5)), 0.0, 1.0):
		return
	activate(chosen, str(allowed_maps(rc).pick_random()))


## Cho Boss xuất hiện ở map_id: ghi trạng thái, thông báo, và sinh ngay nếu người chơi đang ở map đó.
func activate(id: String, map_id: String) -> void:
	var r: Dictionary = defs().get(id, {})
	var s := state()
	var now := Time.get_unix_time_from_system()
	(s["active"] as Dictionary)[id] = {"map": map_id, "until": now + maxf(30.0, float(r.get("lifetime", 900.0))), "hp": 1.0}
	var tpl := str(r.get("announce", ""))
	if tpl.strip_edges() == "":
		tpl = "{boss} xuất hiện tại {map}!"
	var txt := tpl.replace("{boss}", _boss_name(id)).replace("{map}", _map_name(map_id))
	var col := Color.from_string(str(r.get("announce_color", "#ff5a4a")), Color(1.0, 0.35, 0.3))
	Game.msg(txt, col)
	var hud: Variant = Game.hud
	if hud != null and hud.has_method("announce"):
		hud.announce("BOSS XUẤT HIỆN", txt, col, 4.5)
	if Game.world != null and str(Game.world.get("map_id")) == map_id:
		_spawn(Game.world, id)


## Gọi khi World dựng xong: Boss đang xuất hiện ở map này thì sinh ra.
func on_world_ready(world: Node) -> void:
	if Game.pd == null or not enabled():
		return
	var now := Time.get_unix_time_from_system()
	var mid := str(world.get("map_id"))
	var act: Dictionary = state().get("active", {})
	for id in act.keys():
		var a: Dictionary = act[id]
		if str(a.get("map", "")) == mid and now < float(a.get("until", 0.0)) and defs().has(id):
			if _spawn(world, str(id)):
				Game.msg("%s đang lang thang ở khu vực này!" % _boss_name(str(id)), Color(1.0, 0.45, 0.35))


func _find_boss(id: String) -> Monster:
	for b in get_tree().get_nodes_in_group("bosses"):
		var m := b as Monster
		if m != null and m.roaming and m.monster_id == id and not m.dead:
			return m
	return null


func _spawn(world: Node, id: String) -> bool:
	var w := world as World
	if w == null or not DB.monsters.has(id) or _find_boss(id) != null:
		return false
	var m := w.spawn_monster_at(id, _spawn_pos(w), "roaming")
	return m != null


## Chỗ sinh: ô trống có 3x3 ô trống quanh, ưu tiên xa người chơi (>= 500 px), không có thì chọn chỗ xa nhất tìm được.
func _spawn_pos(w: World) -> Vector2:
	var ts := float(w.tile_size)
	var best := Vector2(float(w.cols) * ts * 0.5, float(w.rows) * ts * 0.5)
	var best_d := -1.0
	var pp := best
	if w.player != null and is_instance_valid(w.player):
		pp = w.player.global_position
	for i in 60:
		var p := Vector2((float(randi_range(2, maxi(2, w.cols - 3))) + 0.5) * ts, (float(randi_range(2, maxi(2, w.rows - 3))) + 0.5) * ts)
		var ok := true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if w.is_solid_at(p + Vector2(float(dx) * ts, float(dy) * ts)):
					ok = false
		if not ok:
			continue
		var d := p.distance_to(pp)
		if d >= 500.0:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best


func _set_cooldown(s: Dictionary, id: String, now: float) -> void:
	var r: Dictionary = DB.monsters.get(id, {}).get("roaming", {})
	(s["cooldown"] as Dictionary)[id] = now + maxf(0.0, float(r.get("cooldown", 1800.0)))


func _expire(s: Dictionary, now: float) -> void:
	var act: Dictionary = s["active"]
	for id in act.keys():
		var a: Dictionary = act[id]
		if now < float(a.get("until", 0.0)):
			continue
		var boss := _find_boss(str(id))
		if boss != null and boss.is_engaged():
			continue  # đang đánh nhau: chưa biến mất
		act.erase(id)
		_set_cooldown(s, str(id), now)
		if boss != null:
			Game.msg("%s đã rời đi." % _boss_name(str(id)), Color(0.8, 0.8, 0.9))
			boss.vanish()


# ------------------------------------------------------------------ Monster gọi
func note_hp(id: String, ratio: float) -> void:
	var a: Variant = state().get("active", {})
	if a is Dictionary and (a as Dictionary).get(id) is Dictionary:
		((a as Dictionary)[id] as Dictionary)["hp"] = clampf(ratio, 0.01, 1.0)


## Boss bị hạ: bỏ khỏi danh sách đang xuất hiện, tính hồi chiêu, rồi phát cảnh kết (outro) nếu có.
func on_killed(m: Monster) -> void:
	var s := state()
	var id := m.monster_id
	(s["active"] as Dictionary).erase(id)
	_set_cooldown(s, id, Time.get_unix_time_from_system())
	var r: Dictionary = defs().get(id, {})
	var outro: Variant = r.get("outro", null)
	if outro is Dictionary and not (outro as Dictionary).is_empty():
		var sdef: Dictionary = m.def
		var nm := str(m.def.get("name", id))
		var col := m.body_color
		get_tree().create_timer(1.2).timeout.connect(func() -> void:
			if Game.world != null and Game.hud != null:
				BossScene.run(outro as Dictionary, sdef, id, nm, col))


## Cảnh mở màn khi Boss phát hiện người chơi (Monster._engage gọi, mỗi lần chạm mặt một lần).
func play_intro(m: Monster) -> void:
	var r: Dictionary = defs().get(m.monster_id, {})
	var sc: Variant = r.get("intro", null)
	if not (sc is Dictionary) or (sc as Dictionary).is_empty():
		return
	var seen: Dictionary = state()["intro_seen"]
	if bool((sc as Dictionary).get("first_only", false)) and bool(seen.get(m.monster_id, false)):
		return
	seen[m.monster_id] = true
	BossScene.run(sc as Dictionary, m.def, m.monster_id, str(m.def.get("name", m.monster_id)), m.body_color)


# ------------------------------------------------------------------ HUD / GM
## Các dòng cho HUD: "[BOSS] Tên · Map · còn 12:30" cho từng Boss đang xuất hiện.
func status_text() -> String:
	if Game.pd == null or not enabled():
		return ""
	var act: Dictionary = state().get("active", {})
	var now := Time.get_unix_time_from_system()
	var lines: Array = []
	for id in act.keys():
		var a: Dictionary = act[id]
		var left := int(maxf(0.0, float(a.get("until", 0.0)) - now))
		lines.append("[BOSS] %s · %s · còn %d:%02d" % [_boss_name(str(id)), _map_name(str(a.get("map", ""))), int(float(left) / 60.0), left % 60])
	return "\n".join(lines)


## GM: gọi Boss xuất hiện ở map hiện tại (hoặc map_id), bỏ qua xác suất, hồi chiêu và danh sách map.
func force(id: String, map_id: String = "") -> bool:
	if not defs().has(id) or Game.world == null:
		return false
	var mid := map_id if map_id != "" else str(Game.world.get("map_id"))
	var s := state()
	(s["cooldown"] as Dictionary).erase(id)
	var old := _find_boss(id)
	if old != null:
		old.vanish()
	activate(id, mid)
	return true


## GM: xoá mọi Boss ngẫu nhiên đang xuất hiện và đặt lại giờ quay / hồi chiêu.
func clear_all() -> void:
	var s := state()
	for b in get_tree().get_nodes_in_group("bosses"):
		var m := b as Monster
		if m != null and m.roaming and not m.dead:
			m.vanish()
	(s["active"] as Dictionary).clear()
	(s["cooldown"] as Dictionary).clear()
	s["next_roll"] = 0.0
