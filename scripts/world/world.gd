class_name World
extends Node2D
## Một bản đồ đang chơi: nền, va chạm, NPC, điểm sinh quái, cổng dịch chuyển, người chơi.
## Mỗi lần đổi map, Main tạo World mới từ file data/maps/<map_id>.json.

var map_id: String = ""
var map_def: Dictionary = {}
var tile_size: int = 32
var cols: int = 0
var rows: int = 0
var grid: Array = []
var solid_chars: Dictionary = {}
var portals: Array = []  ## mỗi phần tử: {"rect": Rect2 (pixel), "to": String, "spawn": String, "label": String}

var entities: Node2D = null  ## nơi chứa Player / Monster / NPC, tự sắp xếp theo trục Y
var ground: TileLayer = null  ## lớp nền (z -10)
var objects_layer: TileLayer = null  ## lớp ô vật thể + cổng (z -8), nằm trên bóng đổ
var shadow_layer: ShadowLayer = null  ## bóng dưới chân cây / nhà / bia mộ (z -9, giữa hai lớp trên)
var fx_floor: Node2D = null  ## lớp nằm giữa nền và nhân vật: vẽ vùng cảnh báo trên mặt đất (Telegraph)
var player: Player = null
var pet: Pet = null  ## thú cưng đang theo người chơi (null nếu không triệu hồi)
var defense: DefenseMode = null  ## chế độ phòng thủ thiên thạch (chỉ có ở map phó bản, xem _start_defense)
var allies: Dictionary = {}  ## id NPC -> Ally đang đi cùng người chơi (xem PlayerData.active_allies)
var env_fx: EnvironmentFX = null  ## ánh sáng nền, đèn, sương, thời tiết, hậu kỳ của map (xem EnvironmentFX, EnvData)
var shadow_alpha: float = 0.0  ## độ đậm bóng dưới chân của map; 0 = map không bật bóng (xem apply_shadow_settings)
var shadow_color: Color = Color(0.05, 0.06, 0.13)

var _changing: bool = false
var _locked_msg_t: float = 0.0  ## giây còn lại trước khi được báo lại cổng bị khoá
var _music: AudioStreamPlayer = null


func setup(p_map_id: String, spawn_id: String, restore_pos: Variant = null) -> void:
	map_id = p_map_id
	map_def = DB.maps.get(p_map_id, {})
	if map_def.is_empty():
		push_error("Không tìm thấy map: " + p_map_id)
		return
	Game.world = self
	tile_size = int(map_def.get("tile_size", 32))
	grid = map_def.get("grid", [])
	rows = grid.size()
	cols = String(grid[0]).length() if rows > 0 else 0
	for ch in map_def.get("tiles", {}).keys():
		if bool(map_def["tiles"][ch].get("solid", false)):
			solid_chars[ch] = true

	for p in map_def.get("portals", []):
		var r: Array = p["rect"]
		portals.append({
			"rect": Rect2(r[0] * tile_size, r[1] * tile_size, r[2] * tile_size, r[3] * tile_size),
			"to": str(p["to"]), "spawn": str(p.get("spawn", "default")), "label": str(p.get("label", "")),
			"need_quest": str(p.get("need_quest", ""))  # có quest này (đã trả xong) mới đi qua được
		})

	apply_shadow_settings()
	ground = TileLayer.new()
	add_child(ground)
	ground.setup(self, true, false, -10)
	shadow_layer = ShadowLayer.new()
	add_child(shadow_layer)
	shadow_layer.setup(self)
	objects_layer = TileLayer.new()
	add_child(objects_layer)
	objects_layer.setup(self, false, true, -8)
	_build_collision()

	fx_floor = Node2D.new()
	add_child(fx_floor)

	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)

	for n in map_def.get("npcs", []):
		if NpcForm.is_gone(map_id, str(n["id"])):
			continue  # đã hạ Boss hóa thân và NPC này biến mất hẳn (xem NpcForm)
		var npc := NPC.new()
		npc.setup(str(n["id"]), _tile_to_px(n["pos"], 1.0))
		entities.add_child(npc)

	for s in map_def.get("spawners", []):
		var sp := Spawner.new()
		add_child(sp)
		sp.setup(self, str(s["monster"]), _tile_to_px(s["pos"], 0.5), float(s.get("radius", 3)) * tile_size, int(s.get("max", 3)))
		sp.start()

	_spawn_player(spawn_id, restore_pos)
	_sync_pet()
	_sync_allies()
	if Game.pd != null and not Game.pd.companions_changed.is_connected(_sync_pet):
		Game.pd.companions_changed.connect(_sync_pet)
	if Game.pd != null and not Game.pd.companions_changed.is_connected(_sync_allies):
		Game.pd.companions_changed.connect(_sync_allies)
	_start_music()
	_start_defense()
	if Game.roaming != null:
		Game.roaming.on_world_ready(self)  # Boss ngẫu nhiên đang xuất hiện ở map này thì sinh ra
	env_fx = EnvironmentFX.new()
	add_child(env_fx)
	env_fx.setup(self)
	if Game.hud != null and Game.hud.has_method("set_map_name"):
		Game.hud.set_map_name(str(map_def.get("name", map_id)), bool(map_def.get("safe", false)))
	# cảnh cốt truyện gắn với "vào map": chờ một nhịp cho cảnh hiện xong rồi mới phát
	if not Game.story_active:
		var mid := map_id
		get_tree().create_timer(0.35).timeout.connect(func() -> void:
			if Game.world == self and not Game.story_active:
				StoryScenes.try_trigger("map_enter", {"map": mid}))


## Map có khối "defense" thì chạy chế độ phòng thủ. Phó bản lấy từ Game.dungeon_run, không có thì tìm phó bản dùng map này.
func _start_defense() -> void:
	if not map_def.has("defense"):
		return
	var did := str(Game.dungeon_run.get("id", ""))
	if did == "" or str(Dungeons.def_of(did).get("map", "")) != map_id:
		did = Dungeons.for_map(map_id)
	if did == "":
		push_warning("Map %s có khối \"defense\" nhưng không có phó bản nào dùng nó (data/dungeons.json)" % map_id)
		return
	defense = DefenseMode.new()
	add_child(defense)
	defense.setup(self, did)


## Đọc cấu hình bóng từ env của map (độ đậm, màu) cho ShadowLayer và Actor. Bóng chỉ nằm dưới chân, không theo mặt trời hay đèn. Gọi lại khi đổi cấu hình (GM).
func apply_shadow_settings() -> void:
	var si := EnvData.shadow_info(EnvData.resolve(map_def))
	if bool(si["enabled"]):
		shadow_alpha = float(si["alpha"])
		shadow_color = si["color"]
	else:
		shadow_alpha = 0.0
	if shadow_layer != null:
		shadow_layer.refresh()


func _tile_to_px(t: Array, y_frac: float) -> Vector2:
	return Vector2((float(t[0]) + 0.5) * tile_size, (float(t[1]) + y_frac) * tile_size)


func get_map_id() -> String:
	return map_id


func is_safe() -> bool:
	return bool(map_def.get("safe", false))


## Có bù nhìn tập luyện còn sống trong bán kính r quanh pos không.
## Map an toàn (làng) vốn chặn Auto đánh / Auto kỹ năng; có bù nhìn gần thì vẫn cho Auto luyện.
func dummy_near(pos: Vector2, r: float) -> bool:
	for m in get_tree().get_nodes_in_group("dummies"):
		if is_instance_valid(m) and not m.dead and m.global_position.distance_to(pos) <= r:
			return true
	return false


func is_solid_at(pos: Vector2) -> bool:
	var tx := int(floor(pos.x / tile_size))
	var ty := int(floor(pos.y / tile_size))
	if tx < 0 or ty < 0 or tx >= cols or ty >= rows:
		return true
	return solid_chars.has(String(grid[ty])[tx])


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for y in rows:
		var x := 0
		while x < cols:
			if solid_chars.has(String(grid[y])[x]):
				var x0 := x
				while x < cols and solid_chars.has(String(grid[y])[x]):
					x += 1
				_add_box(body, Vector2(x0 * tile_size, y * tile_size), Vector2((x - x0) * tile_size, tile_size))
			else:
				x += 1
	# tường chặn ngoài biên bản đồ
	var w := float(cols * tile_size)
	var h := float(rows * tile_size)
	_add_box(body, Vector2(-64, -64), Vector2(64, h + 128))
	_add_box(body, Vector2(w, -64), Vector2(64, h + 128))
	_add_box(body, Vector2(-64, -64), Vector2(w + 128, 64))
	_add_box(body, Vector2(-64, h), Vector2(w + 128, 64))


func _add_box(body: StaticBody2D, top_left: Vector2, size: Vector2) -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = top_left + size * 0.5
	body.add_child(shape)


func _spawn_player(spawn_id: String, restore_pos: Variant) -> void:
	player = Player.new()
	entities.add_child(player)
	var spawns: Dictionary = map_def.get("spawns", {})
	var key := spawn_id if spawns.has(spawn_id) else "default"
	var pos: Vector2 = _tile_to_px(spawns.get(key, [2, 2]), 0.5)
	if spawn_id == Teleports.SPAWN_ID:
		pos = _stone_landing(pos)
	if restore_pos != null:
		var rp: Vector2 = restore_pos
		if not is_solid_at(rp):
			pos = rp
	player.global_position = pos
	player.set_camera_limits(Rect2(0, 0, cols * tile_size, rows * tile_size))
	player.camera.reset_smoothing()
	if Game.revive_fx_pending:  # vừa gục và hồi sinh ở điểm hồi sinh: chờ màn hình hiện ra rồi mới phát hoạt ảnh hồi sinh
		Game.revive_fx_pending = false
		var pl := player
		Game.get_tree().create_timer(0.45).timeout.connect(func() -> void: HealFx.play("revive", pl))


## Chỗ hạ cánh khi dịch chuyển tới map: ô trống gần viên đá đầu tiên của map (ưu tiên phía dưới đá); không có đá thì giữ chỗ mặc định.
func _stone_landing(fallback: Vector2) -> Vector2:
	var st := Teleports.stone_in_map(map_id)
	if st.is_empty():
		return fallback
	var sx := int(st["pos"][0])
	var sy := int(st["pos"][1])
	var cand: Array = []
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			if dx == 0 and dy == 0:
				continue
			cand.append([float(dx * dx + dy * dy) + (0.0 if dy > 0 else 0.5), dx, dy])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for c in cand:
		var p := _tile_to_px([sx + int(c[1]), sy + int(c[2])], 0.5)
		if not is_solid_at(p):
			return p
	return fallback


## Đồng bộ thú cưng trong map với PlayerData.active_pet: triệu hồi, cất hoặc đổi con khác.
func _sync_pet() -> void:
	var want: String = Game.pd.active_pet if Game.pd != null else ""
	if pet != null and is_instance_valid(pet):
		if pet.pet_id == want:
			return
		pet.queue_free()
		pet = null
	if want == "" or not DB.pets.has(want) or player == null or not is_instance_valid(player):
		return
	pet = Pet.new()
	pet.setup(want, player)
	entities.add_child(pet)
	spawn_effect("ring", pet.position, 24.0, pet.body_color, 0.4)


## Đồng bộ đồng hành trong map với PlayerData.active_allies: gọi thêm người mới, cho người đã chia tay rời đi.
func _sync_allies() -> void:
	var want: Array = Game.pd.active_allies if Game.pd != null else []
	for key in allies.keys():
		var node: Variant = allies[key]
		var alive: bool = node != null and is_instance_valid(node)
		if not (key in want) or not alive:
			if alive:
				(node as Ally).queue_free()
			allies.erase(key)
	if player == null or not is_instance_valid(player):
		return
	for i in want.size():
		var nid := str(want[i])
		if allies.has(nid) or not DB.npcs.has(nid) or not Bonds.can_recruit(nid):
			continue
		var a := Ally.new()
		a.setup_ally(nid, player, i)
		entities.add_child(a)
		allies[nid] = a
		spawn_effect("ring", a.position, 24.0, a.body_color, 0.4)


func _start_music() -> void:
	var stream := Assets.audio(str(map_def.get("bgm", "")))
	if stream == null:
		return
	if "loop" in stream:
		stream.set("loop", true)
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.volume_db = -8.0
	add_child(_music)
	_music.play()


func _physics_process(_delta: float) -> void:
	_locked_msg_t = maxf(0.0, _locked_msg_t - _delta)
	if _changing or player == null or not is_instance_valid(player) or player.dead:
		return
	if Game.story_active:
		return
	for p in portals:
		var r: Rect2 = p["rect"]
		if r.has_point(player.global_position):
			var need := str(p.get("need_quest", ""))
			if need != "" and Game.pd != null and Game.pd.quest_state(need) != "done":
				# cổng bị khoá: báo một lần rồi đẩy người chơi ra khỏi vùng cổng
				if _locked_msg_t <= 0.0:
					_locked_msg_t = 2.5
					Game.msg(str(p.get("locked_text", "Cổng này chưa mở. Hãy hoàn thành nhiệm vụ trước.")), Color(1.0, 0.75, 0.45))
				var center := r.get_center()
				var away := (player.global_position - center).normalized()
				if away == Vector2.ZERO:
					away = Vector2.LEFT
				player.global_position = center + away * (maxf(r.size.x, r.size.y) * 0.5 + 12.0)
				return
			_changing = true
			Game.change_map(p["to"], p["spawn"])
			return


# ------------------------------------------------------------------ API cho các thành phần khác
func spawn_text(pos: Vector2, text: String, color: Color = Color.WHITE, size: int = 14) -> void:
	var t := FloatText.new()
	t.setup(text, color, size)
	t.position = pos
	add_child(t)


func spawn_effect(kind: String, pos: Vector2, radius: float, color: Color, duration: float = 0.3, dir: Vector2 = Vector2.RIGHT) -> void:
	var e := Effect.new()
	e.setup(kind, radius, color, duration, dir)
	e.position = pos
	add_child(e)


## Tia thẳng từ điểm from đến điểm to (mũi tên, tia băng, đường chém...).
func spawn_beam(from: Vector2, to: Vector2, color: Color, width: float = 4.0, duration: float = 0.2) -> void:
	var e := Effect.new()
	e.setup("beam", from.distance_to(to), color, duration, to - from)
	e.width = width
	e.position = from
	add_child(e)


## quality: phẩm chất của món rơi (trang bị quái rơi ra được roll phẩm chất; "" = phẩm chất mặc định của vật phẩm).
func spawn_loot(item_id: String, count: int, gold: int, pos: Vector2, gems: int = 0, quality: String = "") -> void:
	var l := LootDrop.new()
	l.setup(item_id, count, gold, pos, gems, quality)
	add_child(l)


func add_projectile(p: Node2D) -> void:
	add_child(p)


## Vùng cảnh báo của Boss / Tinh Anh, vẽ trên nền nhưng dưới nhân vật.
func add_telegraph(t: Telegraph) -> void:
	fx_floor.add_child(t)


# ------------------------------------------------------------------ quái Tinh Anh, quái triệu hồi
func _add_monster(monster_id: String, pos: Vector2, mode: String) -> Monster:
	var m := Monster.new()
	m.setup(monster_id, pos, null, mode)
	entities.add_child(m)
	return m


## Sinh một quái tại pos (dùng cho bảng GM). mode: "" = đúng như khai báo (Boss vẫn là Boss), "elite" = bản Tinh Anh,
## "chieftain" = bản Thủ lĩnh.
func spawn_monster_at(monster_id: String, pos: Vector2, mode: String = "") -> Monster:
	if not DB.monsters.has(monster_id):
		return null
	return _add_monster(monster_id, pos, mode)


# ------------------------------------------------------------------ NPC hóa Boss (xem NpcForm)
## Người chơi đồng ý khiêu chiến: phát cảnh hóa thân (nếu có) rồi NPC biến thành Boss tại chỗ và đuổi đánh người chơi.
func npc_transform(n: NPC) -> void:
	var bf := NpcForm.def_of(n.def)
	if bf.is_empty() or n.transformed or is_safe_form_blocked():
		return
	var sc: Variant = bf.get("scene", {})
	var scene: Dictionary = sc if typeof(sc) == TYPE_DICTIONARY else {}
	BossScene.run(scene, n.def, n.npc_id, n.display_name(), n.color, func() -> void: _npc_become_boss(n))


## Phó bản không có NPC hóa Boss; đang gục thì cũng không bắt đầu trận mới.
func is_safe_form_blocked() -> bool:
	return Game.dying or defense != null


func _npc_become_boss(n: NPC) -> void:
	if not is_instance_valid(n) or n.transformed:
		return
	var bf := NpcForm.def_of(n.def)
	var pos := n.global_position
	n.set_transformed(true)
	spawn_effect("ring", pos, 46.0, n.color, 0.7)
	spawn_effect("ring", pos, 24.0, Color.WHITE, 0.4)
	var m := spawn_monster_at(str(bf.get("monster", "")), pos, "npcform")
	if m == null:
		n.set_transformed(false)
		return
	m.npc_form_of = n.npc_id
	Game.msg("%s lộ nguyên hình!" % n.display_name(), Color(1.0, 0.45, 0.35))


func _find_transformed_npc(npc_id: String) -> NPC:
	for c in entities.get_children():
		var n := c as NPC
		if n != null and n.transformed and n.npc_id == npc_id:
			return n
	return null


## Boss hóa thân bị hạ (Monster._die gọi): phát cảnh kết (nếu có) rồi NPC quay lại hoặc biến mất hẳn.
func npc_form_defeated(npc_id: String, _pos: Vector2) -> void:
	var n := _find_transformed_npc(npc_id)
	if n == null:
		return
	var bf := NpcForm.def_of(n.def)
	var after := str(bf.get("after", "return"))
	var delay := maxf(0.5, float(bf.get("return_delay", 3.0)))
	var finish := func() -> void:
		if not is_instance_valid(n):
			return
		if after == "vanish":
			if Game.pd != null:
				Game.pd.npc_gone[NpcForm.key(map_id, n.npc_id)] = true
			spawn_effect("ring", n.global_position, 40.0, n.color, 0.6)
			Game.msg(str(bf.get("vanish_text", "%s đã biến mất." % n.display_name())), Color(0.8, 0.85, 1.0))
			n.queue_free()
			Game.save_game()
		else:
			n.set_transformed(false)
			spawn_effect("ring", n.global_position, 36.0, n.color, 0.6)
			Game.msg(str(bf.get("return_text", "%s đã trở lại." % n.display_name())), Color(0.7, 1.0, 0.8))
	var ot: Variant = bf.get("outro", {})
	var outro: Dictionary = ot if typeof(ot) == TYPE_DICTIONARY else {}
	get_tree().create_timer(1.2 if not outro.is_empty() else delay).timeout.connect(func() -> void:
		if outro.is_empty():
			finish.call()
		else:
			BossScene.run(outro, n.def, n.npc_id, n.display_name(), n.color, func() -> void:
				get_tree().create_timer(maxf(0.3, delay - 1.2)).timeout.connect(finish)))


## Gọi mỗi khi một quái THƯỜNG bị hạ: có xác suất nhỏ sinh ra bản Tinh Anh ngay tại chỗ xác.
## Tỉ lệ và chỉ số lấy từ khối "elite" trong config.json; từng quái có thể ghi đè bằng khối "elite" riêng
## hoặc tắt hẳn bằng "elite": false. Map an toàn không sinh Tinh Anh; mỗi map tối đa "max_alive" con cùng lúc.
func try_spawn_elite(monster_id: String, pos: Vector2) -> bool:
	if is_safe():
		return false
	var base: Dictionary = DB.monsters.get(monster_id, {})
	var flag: Variant = base.get("elite", {})
	if typeof(flag) == TYPE_BOOL and not flag:
		return false
	var cfg: Dictionary = {}
	var raw_cfg: Variant = DB.cfg("elite", {})
	if typeof(raw_cfg) == TYPE_DICTIONARY:
		cfg = raw_cfg
	var chance := float(cfg.get("chance", 0.04))
	if typeof(flag) == TYPE_DICTIONARY:
		chance = float((flag as Dictionary).get("chance", chance))
	if Game.cheat("elite_always"):
		chance = 1.0
	if randf() >= chance:
		return false
	if get_tree().get_nodes_in_group("elites").size() >= int(cfg.get("max_alive", 2)):
		return false
	var m := _add_monster(monster_id, pos, "elite")
	spawn_effect("ring", pos, 46.0, Color(1.0, 0.8, 0.2), 0.9)
	Game.msg("Quái Tinh Anh xuất hiện: %s!" % m.display_name(), Color(1.0, 0.82, 0.25))
	return true


## Cấu hình quái Thủ lĩnh (config.json -> "chieftain").
func chieftain_cfg() -> Dictionary:
	var raw: Variant = DB.cfg("chieftain", {})
	if typeof(raw) == TYPE_DICTIONARY:
		return raw
	return {}


## Tỉ lệ ra Thủ lĩnh khi hạ thêm một Tinh Anh, biết map đã hạ tổng cộng kills Tinh Anh (tính cả con vừa hạ).
## Chưa đủ "kills_required" thì bằng 0; đủ rồi thì "chance" + mỗi Tinh Anh vượt mức cộng thêm "chance_per_kill", trần "max_chance".
func chieftain_chance(kills: int) -> float:
	var cfg := chieftain_cfg()
	var need := int(cfg.get("kills_required", 10))
	if kills < need:
		return 0.0
	var c := float(cfg.get("chance", 0.08)) + float(kills - need) * float(cfg.get("chance_per_kill", 0.01))
	return clampf(c, 0.0, float(cfg.get("max_chance", 0.3)))


## Gọi mỗi khi một quái Tinh Anh bị hạ: cộng bộ đếm Tinh Anh của map. Hạ đủ nhiều thì mỗi lần hạ thêm có tỉ lệ nhỏ
## để xác Tinh Anh biến thành Thủ lĩnh cùng loài (xem chieftain_chance). Sinh ra rồi thì bộ đếm của map về 0.
## Quái có "chieftain": false không bao giờ ra Thủ lĩnh (vẫn được tính vào bộ đếm); "chance_mult" trong khối riêng nhân tỉ lệ.
func on_elite_killed(monster_id: String, pos: Vector2) -> void:
	var kills := Game.pd.add_elite_kill(map_id)
	var base: Dictionary = DB.monsters.get(monster_id, {})
	var flag: Variant = base.get("chieftain", {})
	if typeof(flag) == TYPE_BOOL and not flag:
		return
	var chance := chieftain_chance(kills)
	if typeof(flag) == TYPE_DICTIONARY:
		chance = clampf(chance * float((flag as Dictionary).get("chance_mult", 1.0)), 0.0, 1.0)
	if Game.cheat("chieftain_always"):
		chance = 1.0
	if chance <= 0.0 or randf() >= chance:
		return
	if get_tree().get_nodes_in_group("chieftains").size() >= int(chieftain_cfg().get("max_alive", 1)):
		return
	Game.pd.set_elite_kills(map_id, 0)
	var m := _add_monster(monster_id, pos, "chieftain")
	spawn_effect("ring", pos, 80.0, Color(0.78, 0.5, 1.0), 1.2)
	spawn_effect("ring", pos, 46.0, Color(1.0, 0.85, 0.3), 0.8)
	Game.msg("Thủ lĩnh xuất hiện: %s!" % m.display_name(), Color(0.78, 0.5, 1.0))


## Boss gọi quái đến hỗ trợ, xuất hiện quanh Boss.
func summon_minions(owner_m: Monster, monster_id: String, count: int) -> void:
	if not DB.monsters.has(monster_id):
		return
	for i in count:
		var pos := owner_m.global_position
		for attempt in 10:
			var cand := owner_m.global_position + Vector2.from_angle(randf() * TAU) * randf_range(36.0, 72.0)
			if not is_solid_at(cand):
				pos = cand
				break
		var m := _add_monster(monster_id, pos, "summon")
		m.summoner = owner_m
		if owner_m.defense_unit:
			m.inherit_march(owner_m)
			m.set_meta("lane", int(owner_m.get_meta("lane", -1)))


## Boss chết thì quái nó triệu hồi tan theo.
func clear_summons(owner_m: Monster) -> void:
	for s in get_tree().get_nodes_in_group("summons"):
		if is_instance_valid(s) and s.get("summoner") == owner_m:
			s.vanish()


func talk_to_npc(npc: NPC) -> void:
	if StoryScenes.try_trigger("npc", {"npc": npc.npc_id}):
		return  # NPC này có cảnh cốt truyện gắn với "nói chuyện": phát cảnh thay vì mở hộp thoại thường
	if Teleports.is_stone(npc.def):
		# đá dịch chuyển: ghi nhớ map này rồi mở thẳng bảng chọn khu vực
		Teleports.discover(map_id)
		if Game.hud != null and Game.hud.has_method("open_teleport"):
			Game.hud.open_teleport(npc)
		return
	if Storage.is_chest(npc.def):
		# rương đồ: mở thẳng bảng Kho đồ, không qua hội thoại
		if Game.hud != null and Game.hud.has_method("open_storage"):
			Game.hud.open_storage(npc)
		return
	if Game.hud != null and Game.hud.has_method("open_dialogue"):
		Game.hud.open_dialogue(npc)
