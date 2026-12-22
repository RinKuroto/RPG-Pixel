class_name StoryRunner
extends Node
## Điều phối một cảnh cốt truyện: chạy lần lượt các bước trong StoryScenes.scene(id)["steps"].
## Trong lúc phát: Game.story_active = true (người chơi không điều khiển được, HUD bị lớp phủ che),
## cảnh kết thúc thì trả điều khiển lại cho người chơi.
## Các bước: text, slide, map, dialogue, battle, respawn (xem StoryScenes).

var scene_id: String = ""
var def: Dictionary = {}
var _overlay: StoryScene = null
var _saved_auto: Dictionary = {}
var _auto_saved: bool = false
var _boss: Monster = null
var _player: Player = null
var _finished: bool = false


## Bắt đầu phát cảnh id. Trả về runner (null nếu đang có cảnh khác chạy).
static func start(id: String, p_def: Dictionary) -> StoryRunner:
	if Game.story_active or Game.hud == null or Game.hud.root == null:
		return null
	var r := StoryRunner.new()
	r.scene_id = id
	r.def = p_def
	Game.hud.root.add_child(r)
	r._run()
	return r


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _run() -> void:
	Game.story_active = true
	Game.cutscene = true
	if Game.hud != null and Game.hud.has_method("close_all_panels"):
		Game.hud.close_all_panels()
	_overlay = StoryScene.new()
	Game.hud.root.add_child(_overlay)
	_overlay.set_skippable(bool(def.get("skippable", true)))
	_overlay.skipped.connect(_on_skipped)
	var steps: Array = def.get("steps", [])
	for raw in steps:
		if _finished:
			break
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = raw
		match str(st.get("type", "")):
			"text":
				_overlay.set_overlay(true)
				await _overlay.play_text(st.get("lines", []), float(st.get("speed", StoryScene.CHARS_PER_SEC)))
			"slide":
				_overlay.set_overlay(true)
				await _overlay.play_slide(st)
			"map":
				await _step_map(st)
			"dialogue":
				_overlay.set_overlay(true)
				await _step_dialogue(st)
			"battle":
				await _step_battle(st)
			"respawn":
				await _step_respawn(st)
	_end()


func _on_skipped() -> void:
	_finished = true


func _end() -> void:
	_finished = true
	_restore_auto()
	_clear_battle()
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	Game.story_active = false
	Game.cutscene = false
	Engine.time_scale = 1.0
	if Game.player != null and is_instance_valid(Game.player):
		var pl := Game.player as Player
		pl.auto_chase = false
		pl.move_target = null
		if pl.target != null:
			pl.set_target(null)
	if Game.pd != null:
		Game.pd.stats_changed.emit()
	Game.save_game()
	queue_free()


# ------------------------------------------------------------------ tiện ích
func _tile_px(t: Variant, fallback: Vector2) -> Vector2:
	var w := Game.world as World
	if w == null:
		return fallback
	var ts := float(w.tile_size)
	if typeof(t) == TYPE_ARRAY and (t as Array).size() == 2:
		return Vector2((float(t[0]) + 0.5) * ts, (float(t[1]) + 0.5) * ts)
	return fallback


## Đặt cấp người chơi (không dùng GM để khỏi in thông báo): cộng điểm chỉ số theo lớp, kỹ năng tấn công tối đa.
func _set_player_level(level: int) -> void:
	var pd := Game.pd
	if pd == null:
		return
	var n := clampi(level, 1, int(DB.cfg("max_level", 50)))
	pd.level = n
	pd.xp = 0
	var ppl: Dictionary = DB.cfg("points_per_level", {})
	var total_attr := (n - 1) * int(ppl.get("attr", 5))
	pd.attrs.clear()
	pd.attr_points = 0
	pd.skill_points = 0
	# chia điểm chỉ số theo lớp để nhân vật mạnh đúng chất lớp
	var plan: Dictionary = {"warrior": {"str": 0.6, "vit": 0.4}, "archer": {"agi": 0.6, "str": 0.4}, "mage": {"int": 0.7, "vit": 0.3}}
	var share: Dictionary = plan.get(pd.class_id, {"str": 1.0})
	for k in share.keys():
		if pd.attr_active(str(k)):
			pd.attrs[str(k)] = int(round(float(total_attr) * float(share[k])))
	# kỹ năng tấn công của lớp lên cấp tối đa
	for sid in pd.class_skills():
		var key := str(sid)
		if str(DB.skills.get(key, {}).get("kind", "")) in PlayerData.ATTACK_SKILL_KINDS:
			pd.skill_levels[key] = pd.skill_max_level(key)
	pd.invalidate_stats()
	pd.hp = pd.max_hp()
	pd.mp = pd.max_mp()
	pd.stats_changed.emit()


func _save_auto() -> void:
	if _auto_saved or Game.pd == null:
		return
	_saved_auto = Game.pd.auto.duplicate(true)
	_auto_saved = true
	Game.pd.auto["attack"] = true
	Game.pd.auto["skills"] = true
	Game.pd.auto["pickup"] = false
	Game.pd.auto["potion_hp"] = false
	Game.pd.auto["potion_mp"] = false


func _restore_auto() -> void:
	if not _auto_saved or Game.pd == null:
		return
	Game.pd.auto = _saved_auto
	_auto_saved = false


func _clear_battle() -> void:
	if _boss != null and is_instance_valid(_boss) and not _boss.dead:
		_boss.queue_free()
	_boss = null


func _speaker_def(kind: String, id: String) -> Dictionary:
	if kind == "monster":
		return DB.monsters.get(id, {})
	return DB.npcs.get(id, {})


# ------------------------------------------------------------------ các bước
func _step_map(st: Dictionary) -> void:
	var map_id := str(st.get("map", ""))
	if map_id == "" or not DB.maps.has(map_id):
		return
	var lv := int(st.get("player_level", 0))
	if lv > 0:
		_set_player_level(lv)
	Game.change_map(map_id, str(st.get("spawn", "default")))
	await Game.map_loaded
	await get_tree().process_frame
	await get_tree().process_frame
	Game.cutscene = true


func _step_dialogue(st: Dictionary) -> void:
	var kind := str(st.get("speaker_kind", "npc"))
	var sid := str(st.get("speaker", ""))
	var sdef := _speaker_def(kind, sid)
	var sname := str(sdef.get("name", sid))
	var col := Color.from_string(str(sdef.get("color", "#8aa4d8")), Color(0.6, 0.7, 0.85))
	await _overlay.play_dialogue(st.get("lines", []), sdef, sid, sname, col)


func _step_battle(st: Dictionary) -> void:
	var w := Game.world as World
	var pl := Game.player as Player
	if w == null or pl == null:
		return
	var boss_id := str(st.get("boss", ""))
	if boss_id == "" or not DB.monsters.has(boss_id):
		return
	# ẩn lớp phủ để thấy trận đánh
	_overlay.set_overlay(false)
	_overlay.set_skippable(false)
	Game.cutscene = false
	var lv := int(st.get("player_level", int(DB.cfg("max_level", 50))))
	_set_player_level(lv)
	var pos := _tile_px(st.get("boss_pos", null), pl.global_position + Vector2(120.0, 0.0))
	var boss: Monster = w.spawn_monster_at(boss_id, pos, "")
	if boss == null:
		return
	_boss = boss
	boss.max_hp = maxi(1, int(st.get("boss_hp", boss.max_hp)))
	boss.hp = boss.max_hp
	boss.atk = float(st.get("boss_atk", boss.atk))
	boss.defense_val = float(st.get("boss_def", boss.defense_val))
	boss.speed = float(st.get("boss_speed", boss.speed))
	boss.aggro = true
	boss.state = Monster.State.CHASE
	# người chơi tự đánh
	_save_auto()
	pl.set_target(boss)
	pl.auto_chase = true
	pl.move_target = null
	# chờ tới lúc người chơi yếu thế (hoặc hết thời gian trận)
	var weak_hp := clampf(float(st.get("weak_hp", 0.35)), 0.05, 0.95)
	var fight_secs := maxf(3.0, float(st.get("fight_seconds", 26.0)))
	var min_secs := clampf(float(st.get("min_seconds", 10.0)), 0.0, fight_secs)
	var t := 0.0
	var weak := false
	while t < fight_secs and not weak:
		await get_tree().process_frame
		t += get_process_delta_time()
		if boss == null or not is_instance_valid(boss) or boss.dead:
			break
		if Game.pd.hp < maxi(1, int(float(Game.pd.max_hp()) * 0.05)):
			Game.pd.hp = maxi(1, int(float(Game.pd.max_hp()) * 0.05))  # cảnh cốt truyện: không để người chơi chết sớm
			Game.pd.stats_changed.emit()
		if boss.hp < maxi(1, int(float(boss.max_hp) * 0.02)):
			boss.hp = maxi(1, int(float(boss.max_hp) * 0.02))  # Boss chưa thể bị hạ trước khi tới lượt
		if t >= min_secs and pl.hp_ratio() <= weak_hp:
			weak = true
	# dừng đánh, đưa người chơi về đúng ngưỡng yếu thế
	pl.auto_chase = false
	pl.set_target(null)
	_restore_auto()
	if boss != null and is_instance_valid(boss):
		boss.aggro = false
		boss.state = Monster.State.IDLE
	Game.cutscene = true
	if not weak:
		Game.pd.hp = maxi(1, int(float(Game.pd.max_hp()) * weak_hp))
		Game.pd.stats_changed.emit()
	# hội thoại lúc người chơi yếu thế
	_overlay.set_overlay(true)
	_overlay.set_skippable(bool(def.get("skippable", true)))
	if st.has("weak_lines") and not (st["weak_lines"] as Array).is_empty():
		await _step_dialogue({"speaker_kind": "monster", "speaker": boss_id, "lines": st["weak_lines"]})
	# chiêu cuối của Boss
	var ult: Dictionary = st.get("ultimate", {})
	var uname := str(ult.get("name", "Tuyệt kỹ"))
	var ucol := Color.from_string(str(ult.get("color", "#a05cff")), Color(0.7, 0.4, 1.0))
	_overlay.set_overlay(true)
	await _overlay.play_banner(uname, ucol, float(ult.get("seconds", 1.8)))
	_overlay.flash(Color.from_string(str(ult.get("flash", "#a05cff")), Color(0.7, 0.4, 1.0)), 0.75)
	if Game.world != null and boss != null and is_instance_valid(boss):
		Game.world.spawn_effect("ring", boss.global_position, 140.0, ucol, 0.9)
		Game.world.spawn_effect("ring", boss.global_position, 80.0, Color.WHITE, 0.5)
	_shake_camera(float(ult.get("shake", 16.0)))
	# hạ gục người chơi (không qua cảnh gục thường, không phạt vàng)
	_kill_player_story(boss)
	# chờ hoạt ảnh ngã
	var dt := 0.0
	var dur := 1.5
	while dt < dur and pl != null and is_instance_valid(pl):
		await get_tree().process_frame
		dt += get_process_delta_time()
		pl.death_t = dt
	# hội thoại lúc gục
	_overlay.set_overlay(true)
	if st.has("defeat_lines") and not (st["defeat_lines"] as Array).is_empty():
		await _step_dialogue({"speaker_kind": "monster", "speaker": boss_id, "lines": st["defeat_lines"]})


func _shake_camera(amp: float) -> void:
	var pl := Game.player as Player
	if pl == null or pl.camera == null:
		return
	var cam := pl.camera
	var t := 0.0
	while t < 0.6:
		await get_tree().process_frame
		t += get_process_delta_time()
		var a := amp * exp(-3.2 * t)
		cam.offset = Vector2(0, -16) + Vector2(randf_range(-a, a), randf_range(-a, a))
	cam.offset = Vector2(0, -16)


## Người chơi gục theo kịch bản: phát hoạt ảnh ngã, không mở cảnh gục, không phạt vàng.
func _kill_player_story(boss: Monster) -> void:
	var pl := Game.player as Player
	if pl == null or Game.pd == null:
		return
	Game.pd.hp = 0
	Game.pd.stats_changed.emit()
	pl.dead = true
	pl.velocity = Vector2.ZERO
	pl.moving = false
	pl.move_target = null
	pl.auto_chase = false
	pl.set_target(null)
	var from_pos := boss.global_position if boss != null and is_instance_valid(boss) else pl.global_position + Vector2(60, 0)
	pl.begin_death("knockback", 1.5, {}, from_pos, true)
	pl.death_t = 0.0


func _step_respawn(st: Dictionary) -> void:
	var map_id := str(st.get("map", ""))
	if map_id == "" or not DB.maps.has(map_id):
		return
	_overlay.set_overlay(true)
	_clear_battle()
	if bool(st.get("reset_player", true)):
		_set_player_level(int(st.get("player_level", 1)))
	var pl := Game.player as Player
	if pl != null and is_instance_valid(pl):
		pl.dead = false
		pl.end_death_state()
		pl.velocity = Vector2.ZERO
		pl.auto_chase = false
		pl.set_target(null)
	Game.change_map(map_id, str(st.get("spawn", "default")))
	await Game.map_loaded
	await get_tree().process_frame
	await get_tree().process_frame
	Game.cutscene = true
	pl = Game.player as Player
	if pl != null and is_instance_valid(pl):
		pl.dead = false
		pl.end_death_state()
		pl.camera.reset_smoothing()
		HealFx.play("revive", pl)
	# lời kể sau khi tỉnh lại
	var lines: Array = st.get("lines", [])
	if not lines.is_empty():
		await _overlay.play_text(lines)
	# NPC đi tới
	var npc_id := str(st.get("npc", ""))
	var npc := _find_npc(npc_id)
	if npc != null and pl != null and is_instance_valid(pl):
		_overlay.set_overlay(false)
		_overlay.set_skippable(false)
		Game.cutscene = false
		var target_pos := pl.global_position + Vector2(-46.0, 6.0)
		var start_pos := target_pos + Vector2(-float(st.get("npc_walk", 180.0)), 0.0)
		npc.global_position = start_pos
		var tw := create_tween()
		tw.tween_property(npc, "global_position", target_pos, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await tw.finished
		Game.cutscene = true
		_overlay.set_overlay(true)
		_overlay.set_skippable(bool(def.get("skippable", true)))
	if npc_id != "" and st.has("npc_lines") and not (st["npc_lines"] as Array).is_empty():
		await _step_dialogue({"speaker_kind": "npc", "speaker": npc_id, "lines": st["npc_lines"]})
	# nhận nhiệm vụ đầu tiên
	var qid := str(st.get("quest", ""))
	if qid != "" and Game.pd != null and DB.quests.has(qid):
		if Game.pd.quest_available(qid):
			Game.pd.accept_quest(qid)


func _find_npc(npc_id: String) -> NPC:
	if npc_id == "" or Game.world == null:
		return null
	for c in Game.world.entities.get_children():
		var n := c as NPC
		if n != null and n.npc_id == npc_id:
			return n
	return null
