extends Node
## Trạng thái toàn cục: dữ liệu người chơi, phím điều khiển, lưu/tải game, công thức sát thương.

signal message(text: String, color: Color)
signal request_change_map(map_id: String, spawn_id: String)
signal map_loaded(map_id: String)  ## Main phát sau khi đổi map xong (StoryRunner chờ tín hiệu này)
@warning_ignore("unused_signal")
signal request_title  ## quay về màn hình chính (HUD phát, Main nhận)

const SAVE_PATH := "user://savegame.json"

var hud: Node = null  ## HUD đang chạy (gán trong hud.gd)
var pd: PlayerData = null  ## dữ liệu người chơi hiện tại
var world: Node = null  ## World đang chạy (gán trong world.gd)
var player: Actor = null  ## node Player đang chạy (gán trong player.gd)
var ui_blocking: bool = false  ## true khi có bảng giao diện mở (hội thoại, túi đồ...) -> khoá điều khiển
var cutscene: bool = false  ## đang phát cảnh Boss / NPC hóa Boss (BossScene): quái đứng yên, điều khiển bị khoá
var story_active: bool = false  ## đang phát cảnh cốt truyện (StoryRunner): khoá điều khiển, ẩn HUD
var roaming: RoamingBosses = null  ## bộ lập lịch Boss ngẫu nhiên (node con của Game), xem RoamingBosses
var revive_fx_pending: bool = false  ## vừa gục và đang hồi sinh ở điểm hồi sinh: World phát hoạt ảnh hồi sinh khi người chơi xuất hiện lại
var dying: bool = false  ## người chơi đang gục (cảnh gục đang chạy): lưu game sẽ lưu như đã hồi sinh
var dungeon_run: Dictionary = {}  ## phó bản đang chơi: {"id": id phó bản}; rỗng khi không ở trong phó bản (không lưu vào file save)
var cheats: Dictionary = {}  ## cờ chế độ thử của bảng GM (xem GM), không lưu vào file save

var _autosave_timer: float = 0.0


func _ready() -> void:
	_setup_input()
	roaming = RoamingBosses.new()
	add_child(roaming)


func _process(delta: float) -> void:
	if pd == null or world == null:
		return
	pd.play_time += delta
	_autosave_timer += delta
	if _autosave_timer >= float(DB.cfg("autosave_seconds", 60)):
		_autosave_timer = 0.0
		save_game()


# ------------------------------------------------------------------ phím
func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_SPACE, KEY_J],
		"skill_1": [KEY_1, KEY_K],
		"skill_2": [KEY_2, KEY_L],
		"skill_3": [KEY_3, KEY_U],
		"skill_4": [KEY_4, KEY_O],
		"skill_5": [KEY_5, KEY_Y],
		"toggle_gm": [KEY_F1],
		"interact": [KEY_E, KEY_F],
		"potion_hp": [KEY_Z],
		"potion_mp": [KEY_X],
		"toggle_inventory": [KEY_I, KEY_B],
		"toggle_quests": [KEY_Q],
		"toggle_character": [KEY_C],
		"toggle_skills": [KEY_P],
		"toggle_pets": [KEY_N],
		"dash": [KEY_SHIFT],
		"mount": [KEY_R],
		"pet_summon": [KEY_V],
		"cancel": [KEY_ESCAPE],
		"target_next": [KEY_TAB],
		"auto_toggle": [KEY_T],
	}
	for action in keys.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)


# ------------------------------------------------------------------ vòng đời nhân vật
func new_game(p_name: String, p_class: String) -> void:
	_set_pd(PlayerData.create_new(p_name, p_class))
	save_game()


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	_set_pd(PlayerData.from_dict(parsed))
	return true


func _set_pd(data: PlayerData) -> void:
	pd = data
	cheats.clear()
	pd.message.connect(func(t: String, c: Color) -> void: message.emit(t, c))
	pd.chest_opened.connect(_on_chest_opened)
	pd.recovered.connect(_on_recovered)


## Dùng bình / đồ ăn hồi được HP, MP: hoạt ảnh hồi phục quanh nhân vật cùng chữ nổi số lượng hồi.
func _on_recovered(hp_gain: int, mp_gain: int) -> void:
	if world == null or world.player == null:
		return
	var pl: Node2D = world.player
	var base: Vector2 = world.player.center_pos() + Vector2(0, -22)
	if hp_gain > 0:
		HealFx.play("potion_hp", pl)
		world.spawn_text(base, "+%d" % hp_gain, Color(0.5, 1.0, 0.5), 15)
	if mp_gain > 0:
		HealFx.play("potion_mp", pl)
		world.spawn_text(base + Vector2(0, -18.0 if hp_gain > 0 else 0.0), "+%d MP" % mp_gain, Color(0.55, 0.7, 1.0), 14)


## Hoạt ảnh mở rương báu (lớp phủ trong HUD) đang bật? Tắt bằng config.chest_anim.enabled = false.
func chest_anim_on() -> bool:
	return hud != null and is_instance_valid(hud) and hud.get("chest_anim") != null and ChestAnim.enabled()


## Mở rương báu: có hoạt ảnh thì phát hoạt ảnh (tự ghi nhật ký từng món), không thì chữ nổi trên đầu nhân vật.
func _on_chest_opened(chest_id: String, results: Array) -> void:
	if chest_anim_on():
		hud.chest_anim.play(chest_id, results)
		return
	if world == null or world.player == null:
		return
	var base: Vector2 = world.player.center_pos() + Vector2(0, -34)
	var n := 0
	for r in results:
		var d := Chests.describe(r)
		var txt := str(d["label"])
		if str(d["kind"]) != "item":
			txt = "+" + txt
		world.spawn_text(base + Vector2(0, -16.0 * float(n)), txt, d["color"], 15)
		n += 1


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func save_game() -> void:
	if pd == null:
		return
	if world != null and world.has_method("get_map_id"):
		pd.map_id = world.get_map_id()
	if player != null and is_instance_valid(player):
		pd.pos = player.global_position
	var df: Variant = world.get("defense") if world != null else null
	if df != null:  # đang ở phó bản: lưu như thể đứng ở làng (thoát giữa chừng thì lượt vẫn bị tính, không vào lại được ván cũ)
		pd.map_id = (df as DefenseMode).exit_map()
		pd.pos = Vector2.ZERO
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Không ghi được file save")
		return
	var data := pd.to_dict()
	if dying:  # thoát giữa cảnh gục: lưu như thể đã hồi sinh (máu đầy; ngoài phó bản thì mất vàng và về làng), tránh lưu máu 0
		data["hp"] = pd.max_hp()
		data["mp"] = pd.max_mp()
		if df == null:
			data["gold"] = pd.gold - int(float(pd.gold) * float(DB.cfg("death_gold_penalty", 0.05)))
			data["map"] = str(DB.cfg("respawn_map", "village"))
			data["pos"] = [0.0, 0.0]
	f.store_string(JSON.stringify(data, "\t"))


## Cờ bật / tắt của bảng GM. Luôn false khi "gm_enabled" trong config.json tắt (bản phát hành).
func cheat(key: String) -> bool:
	return bool(DB.cfg("gm_enabled", false)) and bool(cheats.get(key, false))


## Hệ số của bảng GM (sát thương, tốc độ, EXP và vàng, tỉ lệ rơi): 1.0 khi không bật cheat.
func cheat_num(key: String) -> float:
	if not bool(DB.cfg("gm_enabled", false)):
		return 1.0
	return float(cheats.get(key, 1.0))


func msg(text: String, color: Color = Color.WHITE) -> void:
	message.emit(text, color)


func change_map(map_id: String, spawn_id: String = "default") -> void:
	request_change_map.emit(map_id, spawn_id)


## Vào phó bản: kiểm tra lượt / Gem, trừ Gem (nếu là lượt trả phí), tính một lượt rồi chuyển sang map phó bản. Trả về true nếu vào được.
func enter_dungeon(dungeon_id: String) -> bool:
	var why := Dungeons.entry_blocker(dungeon_id)
	if why != "":
		msg(why, Color(1.0, 0.6, 0.5))
		return false
	var cost := Dungeons.next_cost(dungeon_id)
	if cost > 0 and not pd.spend_gems(cost):
		msg("Cần %d Gem để vào thêm" % cost, Color(1.0, 0.6, 0.5))
		return false
	pd.add_dungeon_run(dungeon_id)
	pd.mounted = false
	dungeon_run = {"id": dungeon_id}
	save_game()
	if cost > 0:
		msg("Đã dùng %d Gem để vào thêm lượt." % cost, Color(0.7, 0.9, 1.0))
	change_map(str(Dungeons.def_of(dungeon_id).get("map", "")))
	return true


## Gọi khi người chơi chết: phạt vàng, hồi sinh ở làng. Trong phó bản phòng thủ thì hồi sinh tại chỗ (xem DefenseMode.on_player_died).
func handle_player_death() -> void:
	dying = false
	var df: Variant = world.get("defense") if world != null else null
	if df != null:
		(df as DefenseMode).on_player_died()
		return
	var penalty := int(float(pd.gold) * float(DB.cfg("death_gold_penalty", 0.05)))
	pd.gold -= penalty
	pd.hp = pd.max_hp()
	pd.mp = pd.max_mp()
	msg("Bạn đã gục ngã! Mất %d vàng." % penalty, Color(1, 0.4, 0.4))
	pd.stats_changed.emit()
	revive_fx_pending = true
	change_map(str(DB.cfg("respawn_map", "village")), str(DB.cfg("respawn_spawn", "default")))


# ------------------------------------------------------------------ công thức chiến đấu
## Trả về {"amount": int, "crit": bool}
## crit_chance / crit_mult < 0 nghĩa là dùng giá trị mặc định trong config.json
## (người chơi truyền vào giá trị đã cộng chỉ số từ trang bị).
func calc_damage(atk: float, defense: float, mult: float = 1.0, can_crit: bool = true,
		crit_chance: float = -1.0, crit_mult: float = -1.0) -> Dictionary:
	var variance := float(DB.cfg("damage_variance", 0.15))
	var dmg := maxf(1.0, atk * mult - defense * 0.6)
	dmg *= randf_range(1.0 - variance, 1.0 + variance)
	if crit_chance < 0.0:
		crit_chance = float(DB.cfg("crit_chance", 0.08))
	if crit_mult < 0.0:
		crit_mult = float(DB.cfg("crit_multiplier", 1.6))
	var crit := can_crit and randf() < crit_chance
	if crit:
		dmg *= crit_mult
	return {"amount": maxi(1, int(round(dmg))), "crit": crit}


## Kinh nghiệm nhận được khi hạ quái, giảm nếu quái thấp cấp hơn người chơi nhiều.
## Đã nhân thêm "EXP và Vàng %" từ trang bị.
func exp_for_kill(base_exp: int, monster_level: int) -> int:
	var diff := pd.level - monster_level
	var amount := float(base_exp)
	if diff > 2:
		var pen := float(DB.cfg("level_diff_exp_penalty", 0.1))
		amount = maxf(1.0, amount * maxf(0.1, 1.0 - pen * float(diff - 2)))
	return maxi(0, int(round(amount * pd.exp_gold_mult() * pd.exp_buff_mult())))
