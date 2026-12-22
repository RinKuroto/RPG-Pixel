class_name GM
extends RefCounted
## Công cụ GM / cheat để thử game, điều khiển từ GMPanel (F1 hoặc nút "GM" trên HUD).
## Bật / tắt bằng "gm_enabled" trong data/config.json. Đặt false trước khi phát hành: bảng GM không còn được tạo
## và Game.cheat() / Game.cheat_num() luôn trả về giá trị mặc định, nên mọi cờ chế độ thử đều vô hiệu.
## Các cờ chế độ thử nằm trong Game.cheats (không lưu vào file save, mất khi vào lại game):
##   god (bất tử), inf_mp (MP vô hạn), no_cd (không hồi chiêu), one_hit (giết 1 đòn),
##   passive_mobs (quái đứng yên), elite_always (Tinh Anh luôn xuất hiện),
##   chieftain_always (hạ Tinh Anh là ra Thủ lĩnh), core_god (thiên thạch phó bản không mất máu),
##   dmg_x / speed_x / expgold_x / drop_x (hệ số sát thương / tốc độ / EXP và vàng / tỉ lệ rơi đồ).

const FLAG_NAMES := {
	"god": "Bất tử",
	"inf_mp": "MP vô hạn",
	"no_cd": "Không hồi chiêu",
	"one_hit": "Giết 1 đòn",
	"passive_mobs": "Quái đứng yên",
	"elite_always": "Tinh Anh luôn xuất hiện",
	"chieftain_always": "Thủ lĩnh luôn xuất hiện",
	"core_god": "Thiên thạch bất tử",
}
const NUM_NAMES := {
	"dmg_x": "Sát thương",
	"speed_x": "Tốc độ",
	"expgold_x": "EXP và Vàng",
	"drop_x": "Tỉ lệ rơi đồ",
}
const OK_COLOR := Color(1.0, 0.6, 0.6)
const DUMMY_ID := "training_dummy"  ## id quái bù nhìn tập luyện trong data/monsters.json


static func enabled() -> bool:
	return bool(DB.cfg("gm_enabled", false))


## Các chế độ thử đang bật, hiện trên HUD để không quên tắt ("" nếu không có).
static func active_text() -> String:
	var parts: Array = []
	for k in FLAG_NAMES.keys():
		if Game.cheat(str(k)):
			parts.append(str(FLAG_NAMES[k]))
	for k in NUM_NAMES.keys():
		var v := Game.cheat_num(str(k))
		if not is_equal_approx(v, 1.0):
			parts.append("%s x%s" % [str(NUM_NAMES[k]), UIKit.num(v)])
	return ", ".join(parts)


static func _say(text: String) -> void:
	Game.msg("[GM] " + text, OK_COLOR)


# ------------------------------------------------------------------ nhân vật
## Đặt cấp. Tăng cấp: cộng thêm điểm chỉ số / kỹ năng của các cấp mới. Hạ cấp: bỏ hết điểm đã cộng và tính lại theo cấp mới.
static func set_level(target_level: int) -> void:
	var pd := Game.pd
	if pd == null:
		return
	var n := clampi(target_level, 1, int(DB.cfg("max_level", 50)))
	var ppl: Dictionary = DB.cfg("points_per_level", {})
	var per_attr := int(ppl.get("attr", 5))
	var per_skill := int(ppl.get("skill", 1))
	if n < pd.level:
		pd.attrs.clear()
		pd.skill_levels.clear()
		pd.attr_points = (n - 1) * per_attr
		pd.skill_points = (n - 1) * per_skill
	else:
		pd.attr_points += (n - pd.level) * per_attr
		pd.skill_points += (n - pd.level) * per_skill
	pd.level = n
	pd.xp = 0
	pd.invalidate_stats()
	pd.hp = pd.max_hp()
	pd.mp = pd.max_mp()
	pd.stats_changed.emit()
	pd.leveled_up.emit(n)
	_say("Đặt cấp nhân vật = %d" % n)


static func add_exp(amount: int) -> void:
	if Game.pd != null and amount > 0:
		Game.pd.gain_exp(amount)


static func add_gold(amount: int) -> void:
	if Game.pd != null and amount > 0:
		Game.pd.add_gold(amount)
		_say("+%d vàng" % amount)


static func add_gems(amount: int) -> void:
	if Game.pd != null and amount > 0:
		Game.pd.add_gems(amount)
		_say("+%d Gem" % amount)


## Bộ đồ để thử cường hóa / đục lỗ / khảm đá: vật liệu, cỏ may mắn, Đục huyền bí, vàng, Gem và đá khảm cấp 1-5 mỗi loại.
static func forge_kit() -> void:
	var pd := Game.pd
	if pd == null:
		return
	pd.add_gold(200000)
	pd.add_gems(50)
	var wanted := {"forge_shard": 99, "enhance_stone": 99, "clover_3": 20, "clover_4": 20, "mystic_drill": 10}
	for id in wanted.keys():
		pd.add_item(str(id), int(wanted[id]))
	for kind in DB.forge.get("socket", {}).get("stones", {}).keys():
		for lvl in range(1, 6):
			pd.add_item("stone_%s_%d" % [str(kind), lvl], 2)
	_say("Nhận bộ thử cường hóa: 200000 vàng, 50 Gem, vật liệu, cỏ, Đục huyền bí, đá khảm (cần túi trống)")


## Bộ thử Cánh: đủ lông xanh / vàng / tím / cam và xương cánh để chế tạo một chiếc rồi cường hóa lên cấp tối đa (cần túi trống).
static func wing_kit() -> void:
	var pd := Game.pd
	if pd == null:
		return
	var total: Dictionary = {}
	for k in Wings.COST_KEYS:
		if k == "gold":
			continue
		var need := int(Wings.craft_cost("str").get(k, 0))
		for step in DB.wings.get("enhance", {}).get("steps", []):
			need += int((step as Dictionary).get(k, 0))
		total[k] = need
	var lost := 0
	for k in total.keys():
		var id := Wings.cost_item(str(k))
		if id != "":
			lost += pd.add_item(id, int(total[k]))
	pd.add_gold(20000)
	_say("Nhận bộ thử Cánh: lông xanh / vàng / tím / cam + xương cánh đủ chế tạo và cường hóa tối đa%s" % (" (túi đầy, thiếu một phần)" if lost > 0 else ""))


## Nhận mọi thú cưng và thú cưỡi để thử.
static func give_companions() -> void:
	var pd := Game.pd
	if pd == null:
		return
	var added := 0
	for id in DB.pets.keys():
		if not pd.owns_pet(str(id)):
			pd.pets[str(id)] = {"level": 1, "exp": 0}
			added += 1
	for id in DB.mounts.keys():
		if not pd.owns_mount(str(id)):
			pd.mounts.append(str(id))
			added += 1
	if pd.active_pet == "" and not pd.pets.is_empty():
		pd.active_pet = str(pd.pets.keys()[0])
	if pd.active_mount == "" and not pd.mounts.is_empty():
		pd.active_mount = str(pd.mounts[0])
	pd.companions_changed.emit()
	_say("Nhận thêm %d thú cưng / thú cưỡi" % added)


## Đặt điểm hảo hữu của mọi NPC có khối "bond" (n < 0: đặt tối đa) và cho phép tặng quà / trò chuyện lại ngay.
static func set_bonds(n: int) -> void:
	var pd := Game.pd
	if pd == null:
		return
	var v := Bonds.max_points() if n < 0 else n
	var count := 0
	for nid in DB.npcs.keys():
		if Bonds.has_bond(str(nid)):
			pd.bonds[str(nid)] = clampi(v, 0, Bonds.max_points())
			count += 1
	pd.bond_day.clear()
	pd.bonds_changed.emit()
	_say("Hảo hữu của %d NPC đặt thành %d; đã làm mới lượt trò chuyện / tặng quà hôm nay" % [count, clampi(v, 0, Bonds.max_points())])


## Làm mới lượt trò chuyện / tặng quà hôm nay và cho xem lại mọi cảnh riêng (nhận lại thưởng cảnh).
static func reset_bond_day(reset_scenes: bool) -> void:
	var pd := Game.pd
	if pd == null:
		return
	pd.bond_day.clear()
	if reset_scenes:
		pd.scenes_seen.clear()
	pd.bonds_changed.emit()
	_say("Đã làm mới lượt hôm nay" + (" và các cảnh riêng" if reset_scenes else ""))


## Nhận mỗi món quà tặng 5 cái.
static func give_gifts() -> void:
	var pd := Game.pd
	if pd == null:
		return
	var n := 0
	for id in DB.items.keys():
		if int(DB.items[id].get("gift", 0)) > 0:
			pd.add_item(str(id), 5)
			n += 1
	_say("Nhận %d loại quà tặng (mỗi loại 5)" % n)


## Chiêu mộ sẵn mọi NPC đồng hành (bỏ qua hảo hữu và phí) và cho đi cùng theo số tối đa.
static func unlock_allies() -> void:
	var pd := Game.pd
	if pd == null:
		return
	for nid in DB.npcs.keys():
		if Bonds.can_recruit(str(nid)) and not pd.is_ally(str(nid)):
			pd.allies.append(str(nid))
	for nid in pd.allies:
		if not pd.is_ally_active(str(nid)) and pd.active_allies.size() < Bonds.max_active_allies():
			pd.active_allies.append(str(nid))
	pd.companions_changed.emit()
	pd.bonds_changed.emit()
	_say("Đã mở khóa %d đồng hành" % pd.allies.size())


## Tăng cấp cho thú cưng đang theo (tối đa theo config pets.max_level).
static func pet_levels(n: int) -> void:
	var pd := Game.pd
	if pd == null or pd.active_pet == "":
		_say("Chưa triệu hồi thú cưng nào")
		return
	var lv := clampi(pd.pet_level(pd.active_pet) + n, 1, Companions.max_level())
	pd.pets[pd.active_pet] = {"level": lv, "exp": 0}
	pd.companions_changed.emit()
	_say("Thú cưng %s lên cấp %d" % [str(DB.pets[pd.active_pet].get("name", "")), lv])


static func add_points(attr_n: int, skill_n: int) -> void:
	var pd := Game.pd
	if pd == null:
		return
	pd.attr_points += maxi(0, attr_n)
	pd.skill_points += maxi(0, skill_n)
	pd.stats_changed.emit()
	_say("+%d điểm chỉ số, +%d điểm kỹ năng" % [maxi(0, attr_n), maxi(0, skill_n)])


## Thu hồi mọi điểm chỉ số đã cộng để cộng lại từ đầu.
static func reset_attr_points() -> void:
	var pd := Game.pd
	if pd == null:
		return
	var total := pd.attr_points
	for k in pd.attrs.keys():
		total += int(pd.attrs[k])
	pd.attrs.clear()
	pd.attr_points = total
	pd.invalidate_stats()
	pd.stats_changed.emit()
	_say("Đã đặt lại điểm chỉ số (%d điểm)" % total)


## Thu hồi mọi điểm kỹ năng đã nâng (mỗi kỹ năng về cấp 1).
static func reset_skill_points() -> void:
	var pd := Game.pd
	if pd == null:
		return
	var total := pd.skill_points
	for k in pd.skill_levels.keys():
		total += maxi(0, int(pd.skill_levels[k]) - 1)
	pd.skill_levels.clear()
	pd.skill_points = total
	pd.invalidate_stats()
	pd.stats_changed.emit()
	_say("Đã đặt lại điểm kỹ năng (%d điểm)" % total)


## Đưa mọi kỹ năng tấn công của lớp lên cấp tối đa, không tốn điểm.
static func max_all_skills() -> void:
	var pd := Game.pd
	if pd == null:
		return
	for sid in pd.class_skills():
		var key := str(sid)
		if str(DB.skills.get(key, {}).get("kind", "")) in PlayerData.ATTACK_SKILL_KINDS:
			pd.skill_levels[key] = pd.skill_max_level(key)
	pd.invalidate_stats()
	pd.stats_changed.emit()
	_say("Mọi kỹ năng tấn công đạt cấp tối đa")


## Học mọi kỹ năng học được (sách / NPC dạy) của lớp này, bỏ qua học phí và điều kiện cấp.
static func learn_all_skills() -> void:
	var pd := Game.pd
	if pd == null:
		return
	var n := 0
	for sid in DB.skills.keys():
		var key := str(sid)
		if SkillLearn.learn_only(key) and not pd.learned_skills.has(key) and SkillLearn.class_allowed(key, pd.class_id):
			pd.learned_skills.append(key)
			n += 1
	pd.skills_changed()
	_say("Đã học %d kỹ năng học được" % n)


static func forget_learned_skills() -> void:
	var pd := Game.pd
	if pd == null:
		return
	var n := pd.learned_skills.size()
	pd.learned_skills.clear()
	pd.skill_bar.clear()
	pd.skills_changed()
	_say("Đã quên %d kỹ năng đã học" % n)


static func heal_full() -> void:
	var pd := Game.pd
	if pd == null:
		return
	pd.hp = pd.max_hp()
	pd.mp = pd.max_mp()
	pd.stats_changed.emit()
	_say("Hồi đầy HP / MP")


# ------------------------------------------------------------------ vật phẩm
static func give_item(item_id: String, count: int) -> void:
	var pd := Game.pd
	if pd == null or not DB.items.has(item_id):
		return
	var left := pd.add_item(item_id, maxi(1, count))
	var got := maxi(1, count) - left
	if left > 0:
		_say("Túi đồ đầy: chỉ nhận được %d / %d %s" % [got, count, DB.item_name(item_id)])
	else:
		_say("Nhận %d x %s" % [got, DB.item_name(item_id)])


## Nhận một bộ trang bị đủ các ô (2 nhẫn) của một phẩm chất, chọn món đầu tiên phù hợp với lớp hiện tại ở mỗi ô.
## Trang bị GM nhận theo phẩm chất được chọn (món mang phẩm chất đó, chỉ số roll theo phẩm chất đó).
static func give_set(quality: String) -> void:
	var pd := Game.pd
	if pd == null:
		return
	var picked: Dictionary = {}
	for id in DB.items.keys():
		var d: Dictionary = DB.items[id]
		if str(d.get("type", "")) != "equip" or str(d.get("quality", "")) != quality:
			continue
		var allowed: Array = d.get("classes", [])
		if not allowed.is_empty() and not (pd.class_id in allowed):
			continue
		if Appearance.gender_blocker(d, pd.class_id) != "" or ItemGen.is_cosmetic(str(id)):
			continue  # đồ của giới tính khác / Ngụy trang (chỉ đổi ngoại hình) không nằm trong bộ
		var item_slot := str(d.get("slot", ""))
		if not picked.has(item_slot):
			picked[item_slot] = str(id)
	var given := 0
	var wanted := 0
	for item_slot in picked.keys():
		var n := 2 if str(item_slot) == "ring" else 1
		wanted += n
		given += n - pd.add_item(str(picked[item_slot]), n, quality)
	var qname := str(DB.qualities.get(quality, {}).get("name", quality))
	if given < wanted:
		_say("Túi đồ đầy: nhận %d / %d món phẩm %s" % [given, wanted, qname])
	else:
		_say("Nhận bộ trang bị phẩm %s (%d món)" % [qname, given])


static func clear_bag() -> void:
	var pd := Game.pd
	if pd == null:
		return
	for i in pd.inventory.size():
		pd.inventory[i] = null
	pd.inventory_changed.emit()
	pd.quests_changed.emit()
	_say("Đã dọn sạch túi đồ")


# ------------------------------------------------------------------ quái và map
## Sinh count con quái quanh người chơi. variant: "" = như khai báo, "elite" = bản Tinh Anh, "chieftain" = bản Thủ lĩnh
## (hai bản này chỉ có tác dụng với quái thường, Boss giữ nguyên là Boss; quái tắt "chieftain": false cũng không có bản Thủ lĩnh).
static func spawn_monsters(monster_id: String, count: int, variant: String = "") -> void:
	var w := Game.world
	var me := Game.player
	if w == null or me == null or not is_instance_valid(me) or not DB.monsters.has(monster_id):
		return
	var mode := ""
	var def: Dictionary = DB.monsters[monster_id]
	if variant != "" and str(def.get("rank", "normal")) == "normal":
		mode = variant
		var flag: Variant = def.get(variant, {})
		if typeof(flag) == TYPE_BOOL and not flag:
			mode = ""
	for i in maxi(1, count):
		var pos := me.global_position
		for attempt in 12:
			var cand := me.global_position + Vector2.from_angle(randf() * TAU) * randf_range(70.0, 140.0)
			if not w.is_solid_at(cand):
				pos = cand
				break
		w.spawn_monster_at(monster_id, pos, mode)
	_say("Sinh %d x %s" % [maxi(1, count), str(DB.monsters[monster_id].get("name", monster_id))])


## Gọi bù nhìn tập luyện (monsters.json: "dummy": true) ngay cạnh người chơi. Bù nhìn bất tử, không AI,
## hiện sát thương lần trước nhận được và sát thương theo thời gian (độc, bỏng lạnh...) ngay trên đầu.
static func spawn_dummy(count: int = 1) -> void:
	var w := Game.world
	var me := Game.player
	if w == null or me == null or not is_instance_valid(me) or not DB.monsters.has(DUMMY_ID):
		return
	for i in maxi(1, count):
		var pos := me.global_position + Vector2(48.0, 0.0)
		for attempt in 16:
			var cand := me.global_position + Vector2.from_angle(randf() * TAU) * randf_range(56.0, 110.0)
			if not w.is_solid_at(cand):
				pos = cand
				break
		w.spawn_monster_at(DUMMY_ID, pos, "")
	_say("Đã gọi %d bù nhìn tập luyện" % maxi(1, count))


## Xoá mọi bù nhìn tập luyện trong map hiện tại.
static func clear_dummies() -> void:
	var n := 0
	for m in Game.get_tree().get_nodes_in_group("dummies"):
		if is_instance_valid(m):
			m.vanish()
			n += 1
	_say("Đã xoá %d bù nhìn tập luyện" % n)


## Đặt bộ đếm Tinh Anh đã hạ của map hiện tại (n < 0: đặt đúng bằng số cần để bắt đầu có tỉ lệ ra Thủ lĩnh).
static func set_elite_kills(n: int) -> void:
	var w := Game.world
	if w == null or Game.pd == null:
		return
	var need := int(w.chieftain_cfg().get("kills_required", 10))
	var v := need if n < 0 else n
	Game.pd.set_elite_kills(w.get_map_id(), v)
	_say("Bộ đếm Tinh Anh của map: %d (cần %d, tỉ lệ ra Thủ lĩnh khi hạ thêm 1 Tinh Anh: %d%%)" % [v, need, int(round(w.chieftain_chance(v + 1) * 100.0))])


## Hạ toàn bộ quái trong map (có nhận EXP, vàng, đồ rơi như bình thường).
static func kill_all() -> void:
	var n := 0
	for m in Game.get_tree().get_nodes_in_group("monsters"):
		if is_instance_valid(m) and not m.dead and not bool(m.get("is_dummy")):
			m.take_damage(m.hp + 1, false)
			n += 1
	_say("Đã hạ %d quái" % n)


static func teleport(map_id: String) -> void:
	if not DB.maps.has(map_id):
		return
	Game.change_map(map_id, "default")
	if Game.hud != null:
		Game.hud.close_all_panels()
	_say("Dịch chuyển tới " + str(DB.maps[map_id].get("name", map_id)))


## Mở khoá mọi đá dịch chuyển (điểm đến trong bảng đá).
static func unlock_stones() -> void:
	var n := Teleports.discover_all()
	_say("Đã mở %d đá dịch chuyển (tổng %d)" % [n, Teleports.all_maps().size()])


## Xoá giờ chờ hồi sinh của mọi Boss rồi tải lại map hiện tại để Boss xuất hiện ngay.
static func revive_bosses() -> void:
	var pd := Game.pd
	if pd == null or Game.world == null:
		return
	pd.boss_respawn.clear()
	teleport(str(Game.world.get_map_id()))
	_say("Đã đặt lại giờ chờ của Boss")


# ------------------------------------------------------------------ phó bản
## Đặt lại lượt vào phó bản hôm nay (tất cả phó bản).
static func reset_dungeon_runs() -> void:
	if Game.pd == null:
		return
	Game.pd.reset_dungeon_runs()
	_say("Đã đặt lại lượt vào phó bản hôm nay")


## Vào phó bản đầu tiên (hoặc phó bản dùng map đang chọn) mà không tốn lượt / Gem, bỏ qua cấp yêu cầu.
static func enter_dungeon_free(dungeon_id: String = "") -> void:
	if Game.pd == null:
		return
	var did := dungeon_id
	if did == "":
		for k in DB.dungeons.keys():
			did = str(k)
			break
	if did == "" or not DB.maps.has(str(Dungeons.def_of(did).get("map", ""))):
		_say("Chưa có phó bản nào trong data/dungeons.json")
		return
	Game.dungeon_run = {"id": did}
	Game.change_map(str(Dungeons.def_of(did).get("map", "")), "default")
	if Game.hud != null:
		Game.hud.close_all_panels()
	_say("Vào phó bản %s (không tốn lượt)" % str(Dungeons.def_of(did).get("name", did)))


# ------------------------------------------------------------------ môi trường (ánh sáng, thời tiết, bóng)
## Mọi thay đổi chỉ có tác dụng trong lần chơi này (EnvData.gm_*), không lưu vào file save.
static func _env_fx() -> EnvironmentFX:
	var w := Game.world as World
	return w.env_fx if w != null else null


## Đặt giờ trong game (0-24); âm = theo đồng hồ. Chỉ map có "time": "cycle" mới đổi theo giờ.
static func env_set_hour(h: float) -> void:
	EnvData.gm_hour = h if h >= 0.0 else -1.0
	var fx := _env_fx()
	if fx != null:
		fx.refresh()
	_say("Giờ trong game: %s" % ("theo đồng hồ" if h < 0.0 else "%s giờ" % UIKit.num(h)))


static func env_set_weather(t: String) -> void:
	EnvData.gm_weather = t
	var fx := _env_fx()
	if fx != null:
		fx.refresh()
	_say("Thời tiết: %s" % ("theo map" if t == "" else t))


static func env_set_quality(q: String) -> void:
	EnvData.gm_quality = q
	var fx := _env_fx()
	if fx != null:
		fx.rebuild(false)
	_say("Chất lượng môi trường: %s" % EnvData.quality())


static func env_set_shadows(v: int) -> void:
	EnvData.gm_shadows = v
	var fx := _env_fx()
	if fx != null:
		fx.rebuild(false)
	_say("Bóng đổ: %s" % ("theo map" if v < 0 else ("bật" if v == 1 else "tắt")))


static func env_reset() -> void:
	EnvData.gm_hour = -1.0
	EnvData.gm_weather = ""
	EnvData.gm_quality = ""
	EnvData.gm_shadows = -1
	var fx := _env_fx()
	if fx != null:
		fx.rebuild(false)
	_say("Môi trường về theo dữ liệu của map")


static func _defense() -> DefenseMode:
	var df: Variant = Game.world.get("defense") if Game.world != null else null
	return df as DefenseMode if df != null else null


## Bỏ qua đợt hiện tại (xoá quái còn lại, tính như đã thắng đợt) hoặc bỏ qua thời gian chờ.
static func dungeon_skip_wave() -> void:
	var df := _defense()
	if df == null:
		_say("Bạn không ở trong phó bản")
		return
	df.gm_skip_wave()
	_say("Đã bỏ qua đợt / thời gian chờ")


static func dungeon_heal_core() -> void:
	var df := _defense()
	if df == null:
		_say("Bạn không ở trong phó bản")
		return
	df.gm_heal_core()
	_say("Đã hồi đầy máu thiên thạch")


# ------------------------------------------------------------------ cảnh gục
## Xem thử một cảnh gục (data/death_scenes.json) mà không cần chết: người chơi gục giả, hết cảnh thì đứng dậy, không phạt gì.
static func preview_death_scene(scene_id: String) -> void:
	var p := Game.player
	var hud_node := Game.hud as HUD
	if p == null or not is_instance_valid(p) or hud_node == null or hud_node.root == null:
		return
	if p.dead:
		_say("Bạn đang gục")
		return
	var def := DeathScenes.scene(scene_id)
	if def.is_empty():
		_say("Không có cảnh gục \"%s\"" % scene_id)
		return
	var md: Variant = def.get("match", {})
	var m: Dictionary = md if typeof(md) == TYPE_DICTIONARY else {}
	var info := DeathScenes.killer_info(null)
	var mons: Variant = m.get("monster", [])
	var ranks: Variant = m.get("rank", [])
	info["name"] = "Quái thử"
	if typeof(mons) == TYPE_ARRAY and not (mons as Array).is_empty() and DB.monsters.has(str((mons as Array)[0])):
		var mid := str((mons as Array)[0])
		info["monster"] = mid
		info["name"] = str(DB.monsters[mid].get("name", mid))
		info["rank"] = str(DB.monsters[mid].get("rank", "normal"))
	elif typeof(ranks) == TYPE_ARRAY and not (ranks as Array).is_empty():
		var rk := str((ranks as Array)[0])
		info["rank"] = rk
		info["name"] = {"elite": "Quái Tinh Anh", "chieftain": "Quái Thủ lĩnh", "boss": "Boss"}.get(rk, "Quái vật")
	info["level"] = Game.pd.level
	info["pos"] = p.global_position + Vector2(-60.0, 0.0)
	info["has_pos"] = true
	info["dungeon"] = bool(m.get("dungeon", false))
	hud_node.close_all_panels()
	p.dead = true
	var sc := DeathScene.new()
	hud_node.root.add_child(sc)
	sc.setup(p, scene_id, def, info, bool(info["dungeon"]), true)


## Chết thật ngay (để thử cảnh gục theo hoàn cảnh hiện tại). Tắt cờ Bất tử trong lúc gục.
static func die_now() -> void:
	var p := Game.player
	if p == null or not is_instance_valid(p) or p.dead:
		return
	var god: Variant = Game.cheats.get("god", false)
	Game.cheats["god"] = false
	p.take_damage(999999999)
	Game.cheats["god"] = god
	if not p.dead:
		_say("Chưa gục được (còn bất tử sau hồi sinh), thử lại sau vài giây")
