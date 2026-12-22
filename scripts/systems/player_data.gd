class_name PlayerData
extends RefCounted
## Toàn bộ dữ liệu của người chơi: cấp, kinh nghiệm, vàng, túi đồ, trang bị, nhiệm vụ.
## Không phụ thuộc vào node nào nên dễ lưu / tải và dễ nối với server về sau.
##
## Trang bị là "instance" có chỉ số ngẫu nhiên riêng (xem ItemGen): ô túi đồ = {"id", "count", "lines", "plus"?, "sockets"?},
## ô trang bị = cùng dạng đó hoặc null nếu trống. "plus" = cấp cường hóa, "sockets" = các lỗ khảm (id đá hoặc "" nếu trống).

signal stats_changed
signal inventory_changed
signal quests_changed
signal leveled_up(new_level: int)
signal message(text: String, color: Color)
signal companions_changed  ## đổi thú cưng / thú cưỡi / đồng hành (nhận mới, triệu hồi, lên cấp, cưỡi / xuống)
signal bonds_changed  ## đổi điểm hảo hữu, cảnh đã xem hoặc đồng hành
signal storage_changed  ## đổi đồ trong kho (cất / lấy / xếp lại), xem Storage
signal chest_opened(chest_id: String, results: Array)  ## mở rương báu: kết quả [{item,count} | {gold} | {gem}] (Game hiện chữ nổi)
signal recovered(hp_gain: int, mp_gain: int)  ## vừa dùng bình / đồ ăn hồi được HP, MP (số thực tế hồi): Game phát hoạt ảnh hồi phục

## Các ô trang bị của nhân vật. Nếu đổi danh sách này, cập nhật luôn EQUIP_SLOTS trong tools/validate.py.
const SLOTS := ["weapon", "helmet", "armor", "gloves", "pants", "boots", "necklace", "ring1", "ring2", "disguise", "wings"]
const SLOT_NAMES := {
	"weapon": "Vũ khí", "helmet": "Mũ", "armor": "Áo giáp", "gloves": "Găng tay", "pants": "Quần",
	"boots": "Giày", "necklace": "Dây chuyền", "ring1": "Nhẫn 1", "ring2": "Nhẫn 2", "disguise": "Ngụy trang", "wings": "Cánh",
}
## Loại trang bị (trường "slot" trong items.json) -> các ô có thể mặc. Nhẫn mặc được ở cả 2 ô.
const ITEM_SLOT_TARGETS := {
	"weapon": ["weapon"], "helmet": ["helmet"], "armor": ["armor"], "gloves": ["gloves"], "pants": ["pants"],
	"boots": ["boots"], "necklace": ["necklace"], "ring": ["ring1", "ring2"], "disguise": ["disguise"], "wings": ["wings"],
}
## Loại kỹ năng được tính là "kỹ năng tấn công" (trang bị cộng "Kỹ năng tấn công +N" cho các loại này).
const HOTBAR_SIZE := 5  ## số ô phím tắt kỹ năng (phím 1-5)
const ATTACK_SKILL_KINDS := ["target_hit", "aoe_self", "aoe_target", "projectile", "beam", "dash", "chain_dash", "area", "volley",
		"spike_line", "lightning_strike", "chain_lightning", "turret", "meteor", "shockwave", "cone", "orbit", "vortex", "boomerang", "leap"]

var player_name: String = "Hiệp sĩ"
var class_id: String = "warrior"
var level: int = 1
var xp: int = 0  ## kinh nghiệm hiện có (không đặt là "exp" vì trùng hàm exp() của Godot)
var gold: int = 0
var gems: int = 0  ## tiền tệ hiếm (Gem): rơi từ quái / Boss, nhận từ nhiệm vụ, dùng mua cỏ may mắn và đục lỗ
var hp: int = 1
var mp: int = 0
var inventory: Array = []
var storage: Dictionary = {}  ## kho đồ riêng (rương đồ): id kho -> mảng ô (instance hoặc null), xem Storage
var equipment: Dictionary = {}  ## ô trang bị -> instance {"id", "count", "lines"} hoặc null (trống), khởi tạo trong _init()
## quest_id -> {"state": "active" | "done", "progress": {"<chỉ số mục tiêu>": số}}
var quests: Dictionary = {}
var map_id: String = "village"
var pos: Vector2 = Vector2.ZERO
var play_time: float = 0.0
var boss_respawn: Dictionary = {}  ## id Boss -> thời điểm (giây unix) Boss được xuất hiện lại
var roaming: Dictionary = {}  ## Boss ngẫu nhiên (xem RoamingBosses): {"next_roll": giây unix, "active": {id: {"map", "until", "hp"}}, "cooldown": {id: giây unix}, "intro_seen": {id: true}}
var npc_gone: Dictionary = {}  ## "id map:id NPC" -> true: NPC đã biến mất hẳn sau khi hạ Boss hóa thân (xem World.npc_form_defeated)
var elite_kills: Dictionary = {}  ## id map -> số quái Tinh Anh đã hạ kể từ lần Thủ lĩnh gần nhất ở map đó (xem World.on_elite_killed)
var bonds: Dictionary = {}  ## id NPC -> điểm hảo hữu (xem Bonds)
var dungeon_days: Dictionary = {}  ## id phó bản -> {"day": "YYYY-MM-DD", "runs": số lượt đã vào hôm đó} (xem Dungeons)
var dungeon_best: Dictionary = {}  ## id phó bản -> tầng cao nhất từng vượt qua
var dungeon_clears: Dictionary = {}  ## id phó bản -> số lần thông quan
var death_seen: Dictionary = {}  ## id cảnh gục -> số lần đã xem (cảnh có "first_only" chỉ chiếu lời thoại lần đầu), xem DeathScenes
var story_seen: Dictionary = {}  ## id cảnh cốt truyện -> true: đã phát (cảnh có "once" không phát lại), xem StoryScenes
var bond_day: Dictionary = {}  ## id NPC -> {"day": "YYYY-MM-DD", "talked": bool, "gifts": số quà đã tặng hôm đó}
var scenes_seen: Array = []  ## id các cảnh riêng đã xem
var teleports: Array = []  ## id các map đã chạm vào đá dịch chuyển (điểm đến của bảng đá, xem Teleports)
var allies: Array = []  ## id NPC đã được chiêu mộ (mở khóa, có thể triệu tập)
var active_allies: Array = []  ## đồng hành đang đi cùng (tối đa Bonds.max_active_allies())
var pets: Dictionary = {}  ## thú cưng đã có: id -> {"level": int, "exp": int}
var mounts: Array = []  ## id các thú cưỡi đã có
var active_pet: String = ""  ## thú cưng đang triệu hồi ("" = không có)
var active_mount: String = ""  ## thú cưỡi được chọn để cưỡi
var mounted: bool = false  ## đang cưỡi thú (chỉ trong phiên chơi, không lưu vào save)
var _last_pet: String = ""  ## thú cưng triệu hồi gần nhất, để phím tắt gọi lại
var attr_points: int = 0  ## điểm cộng chỉ số chưa dùng (mỗi cấp +5, xem "points_per_level" trong config.json)
var skill_points: int = 0  ## điểm cộng kỹ năng chưa dùng (mỗi cấp +1)
var attrs: Dictionary = {}  ## khoá thuộc tính ("str", "agi", "vit", "int") -> số điểm đã cộng
var skill_levels: Dictionary = {}  ## id kỹ năng -> cấp đã nâng bằng điểm (không có = cấp 1)
var learned_skills: Array = []  ## kỹ năng đã học qua sách / NPC dạy (khối "learn" trong skills.json, xem SkillLearn)
var auto: Dictionary = {}  ## cài đặt Auto của nhân vật (tự đánh, kỹ năng, nhặt đồ), xem AutoPlay
var item_buffs: Dictionary = {}  ## hiệu ứng theo thời gian từ vật phẩm: kind (exp / damage / guard / luck) -> {amount, time (giây còn lại), total, item}. Xem ItemEffects
var hunger: float = -1.0  ## điểm đói hiện có; âm = chưa đặt (coi như đầy). Giảm khi đánh quái, về 0 thì không đánh quái được nữa
var potion_cd: Dictionary = {"hp": 0.0, "mp": 0.0}  ## giây còn lại trước khi dùng được đồ hồi "hp" / "mp" tiếp (không lưu vào file save)
var potion_cd_total: Dictionary = {"hp": 1.0, "mp": 1.0}  ## thời gian hồi của lần dùng gần nhất, để vẽ vòng hồi chiêu trên nút bình
var skill_bar: Array = []  ## id kỹ năng người chơi đã xếp vào 5 ô phím 1-5 ("" = tự xếp); rỗng = theo thứ tự danh sách kỹ năng
var _bar_cache: Array = []  ## kết quả hotbar() (bộ nhớ đệm)
var _bar_dirty: bool = true

var _totals: Dictionary = {}  ## khoá chỉ số -> tổng từ trang bị + kỹ năng bị động (bộ nhớ đệm)
var _totals_dirty: bool = true


func _init() -> void:
	for s in SLOTS:
		equipment[s] = null


## Tên hiển thị của một loại trang bị ("ring" -> "Nhẫn").
static func slot_type_name(item_slot: String) -> String:
	return "Nhẫn" if item_slot == "ring" else str(SLOT_NAMES.get(item_slot, item_slot))


static func create_new(p_name: String, p_class: String) -> PlayerData:
	var d := PlayerData.new()
	d.player_name = p_name
	d.class_id = p_class
	d.level = 1
	d.gold = int(DB.cfg("start_gold", 0))
	d.map_id = str(DB.cfg("start_map", "village"))
	d.inventory.resize(int(DB.cfg("inventory_size", 150)))
	var c := d.class_def()
	for entry in c.get("start_items", []):
		d.add_item(str(entry["id"]), int(entry["count"]))
	var eq: Dictionary = c.get("start_equip", {})
	for slot in SLOTS:
		var start_id := str(eq.get(slot, ""))
		if start_id != "" and DB.items.has(start_id):
			d.equipment[slot] = ItemGen.make_instance(start_id)
	d.invalidate_stats()
	d.hp = d.max_hp()
	d.mp = d.max_mp()
	return d


# ---------------------------------------------------------------- chỉ số
func class_def() -> Dictionary:
	return DB.classes.get(class_id, {})


func _base_stat(stat_name: String) -> float:
	var c := class_def()
	var b: Dictionary = c.get("base", {})
	var g: Dictionary = c.get("growth", {})
	return float(b.get(stat_name, 0)) + float(g.get(stat_name, 0)) * float(level - 1)


## Báo rằng trang bị / cấp độ đã đổi để tính lại tổng chỉ số (các hàm bên dưới tự gọi khi cần).
func invalidate_stats() -> void:
	_totals_dirty = true


## Instance đang mặc ở một ô ({} nếu trống).
func equipped(slot: String) -> Dictionary:
	var e: Variant = equipment.get(slot)
	if typeof(e) == TYPE_DICTIONARY:
		return e
	return {}


func equipped_id(slot: String) -> String:
	return str(equipped(slot).get("id", ""))


## Tổng một chỉ số từ trang bị đang mang và kỹ năng bị động, chưa áp giới hạn.
## Chỉ số ghép (HP và Mana %, Hồi HP và Mana %) đã được cộng vào từng chỉ số thành phần.
func gear_stat(key: String) -> float:
	if _totals_dirty:
		_rebuild_totals()
	return float(_totals.get(key, 0.0))


## Như gear_stat nhưng đã áp giới hạn tối đa (stat_rules.json -> "caps": chí mạng, né đòn, giảm sát thương, kháng hiệu ứng).
func stat(key: String) -> float:
	var v := gear_stat(key)
	var caps: Dictionary = DB.stat_rules.get("caps", {})
	if caps.has(key):
		v = minf(v, float(caps[key]))
	return v


func is_capped(key: String) -> bool:
	var caps: Dictionary = DB.stat_rules.get("caps", {})
	return caps.has(key) and gear_stat(key) > float(caps[key])


func _rebuild_totals() -> void:
	_totals.clear()
	for slot in SLOTS:
		var piece := equipped(slot)
		if piece.is_empty():
			continue
		var from_piece := ItemGen.item_stats(piece)  # dòng chỉ số đã nhân cấp cường hóa + chỉ số đá khảm
		for k in from_piece.keys():
			_add_stat(str(k), float(from_piece[k]))
	# Điểm cộng thuộc tính (Sức mạnh, Nhanh nhẹn, Thể lực, Tinh thần): giá trị mỗi điểm lấy từ config.json -> "attributes".
	# Điểm tự cộng + điểm thuộc tính do trang bị đem lại (Cánh Sức Mạnh... cộng vào khoá str / agi / vit / int của tổng trang bị).
	for key in attr_keys():
		var pts := attr_value(str(key)) + int(round(float(_totals.get(str(key), 0.0))))  # không gọi gear_stat ở đây: đang dựng lại bảng tổng
		if pts <= 0 or not attr_active(str(key)):
			continue
		var per: Dictionary = attr_effects(str(key))
		for st in per.keys():
			_add_stat(str(st), float(per[st]) * float(pts))
	# Kỹ năng bị động đã mở khoá: giá trị tăng theo cấp bị động (1 + "Kỹ năng bị động +N" từ trang bị).
	var level_mult := 1.0 + float(DB.stat_rules.get("passive_level_scale", 0.5)) * float(int(_totals.get("passive_lv", 0.0)))
	for sid in class_skills():
		var sk: Dictionary = DB.skills.get(str(sid), {})
		if str(sk.get("kind", "")) != "passive" or level < int(sk.get("unlock_level", 1)):
			continue
		var effects: Dictionary = sk.get("stats", {})
		for k in effects.keys():
			_add_stat(str(k), float(effects[k]) * level_mult)
	_totals_dirty = false


func _add_stat(key: String, v: float) -> void:
	_totals[key] = float(_totals.get(key, 0.0)) + v
	for part in ItemGen.stat_def(key).get("alias", []):
		_totals[str(part)] = float(_totals.get(str(part), 0.0)) + v


## Chỉ số cuối cùng (chưa làm tròn) = (gốc theo lớp + cộng phẳng) x (1 + % cộng thêm).
func _stat_total(stat_name: String) -> float:
	var flat := _base_stat(stat_name) + gear_stat(stat_name)
	match stat_name:
		"hp":
			return flat * (1.0 + gear_stat("hp_pct") / 100.0)
		"mp":
			return flat * (1.0 + gear_stat("mp_pct") / 100.0)
		"def":
			return flat * (1.0 + gear_stat("def_pct") / 100.0)
	return flat


## Phần chỉ số do trang bị và kỹ năng bị động mang lại (tổng trừ chỉ số gốc theo lớp / cấp).
func equip_bonus(stat_name: String) -> float:
	return _stat_total(stat_name) - _base_stat(stat_name)


func max_hp() -> int:
	return int(_stat_total("hp"))


func max_mp() -> int:
	return int(_stat_total("mp"))


func atk() -> int:
	return int(_stat_total("atk"))


func defense() -> int:
	return int(_stat_total("def"))


func speed() -> float:
	return _stat_total("speed")


# ---- chỉ số chiến đấu lấy từ trang bị
func dmg_mult() -> float:
	return 1.0 + stat("dmg_pct") / 100.0


func crit_chance() -> float:
	return float(DB.cfg("crit_chance", 0.08)) + stat("crit") / 100.0


func crit_multiplier() -> float:
	return float(DB.cfg("crit_multiplier", 1.6)) + stat("crit_dmg") / 100.0


func dodge_chance() -> float:
	return stat("dodge") / 100.0


func dmg_reduction() -> float:
	return stat("dmg_reduce") / 100.0


func effect_resist() -> float:
	return stat("effect_resist") / 100.0


## EXP và Vàng nhận khi hạ quái nhân với hệ số này.
func exp_gold_mult() -> float:
	return (1.0 + stat("expgold_pct") / 100.0) * Game.cheat_num("expgold_x")


## Khoảng thời gian (giây) mà các chỉ số hồi HP / Mana tính theo: "% mỗi regen_interval giây" (config.json, mặc định 5).
func regen_interval() -> float:
	return maxf(0.5, float(DB.cfg("regen_interval", 5.0)))


## % máu / mana hồi MỖI regen_interval GIÂY (gốc + trang bị).
func hp_regen_pct() -> float:
	return float(DB.cfg("hp_regen_pct", 2.0)) + stat("hp_regen")


func mp_regen_pct() -> float:
	return float(DB.cfg("mp_regen_pct", 5.0)) + stat("mp_regen")


# ---- điểm cộng thuộc tính
func attr_keys() -> Array:
	var cfg: Dictionary = DB.cfg("attributes", {})
	return cfg.keys()


func attr_value(key: String) -> int:
	return int(attrs.get(key, 0))


## Điểm thuộc tính cộng thêm từ trang bị (Cánh), không tính điểm đã tự cộng. Dùng được cả khi bảng tổng chưa dựng.
func attr_gear_bonus(key: String) -> int:
	return int(round(gear_stat(key)))


## Thuộc tính có tác dụng với lớp này không (Sức mạnh vô hiệu với Pháp sư: "attr_off" trong classes.json).
func attr_active(key: String) -> bool:
	return not (key in class_def().get("attr_off", []))


## Chỉ số cộng cho MỖI điểm của một thuộc tính: khoá chỉ số -> giá trị (gồm phần thưởng riêng của lớp "attr_bonus").
func attr_effects(key: String) -> Dictionary:
	var cfg: Dictionary = DB.cfg("attributes", {})
	var out: Dictionary = {}
	var per: Dictionary = cfg.get(key, {}).get("per_point", {})
	for st in per.keys():
		out[str(st)] = float(per[st])
	var extra: Dictionary = class_def().get("attr_bonus", {}).get(key, {})
	for st in extra.keys():
		out[str(st)] = float(out.get(str(st), 0.0)) + float(extra[st])
	return out


func add_attr(key: String, n: int = 1) -> bool:
	var cfg: Dictionary = DB.cfg("attributes", {})
	if n <= 0 or attr_points <= 0 or not cfg.has(key):
		return false
	if not attr_active(key):
		message.emit("%s không có tác dụng với %s" % [str(cfg[key].get("name", key)), str(class_def().get("name", ""))], Color(1.0, 0.7, 0.5))
		return false
	n = mini(n, attr_points)
	attrs[key] = attr_value(key) + n
	attr_points -= n
	invalidate_stats()
	stats_changed.emit()
	return true


# ---- cấp kỹ năng
## Số cấp trang bị cộng thêm cho một kỹ năng ("Kỹ năng tấn công +N" cho kỹ năng tấn công, "Kỹ năng bị động +N" cho bị động).
func skill_bonus_level(skill_id: String) -> int:
	var kind := str(DB.skills.get(skill_id, {}).get("kind", ""))
	if kind == "passive":
		return int(gear_stat("passive_lv"))
	if kind in ATTACK_SKILL_KINDS:
		return int(gear_stat("attack_skill_lv"))
	return 0


# ---------------------------------------------------------------- danh sách kỹ năng, học kỹ năng, ô phím tắt
## Mọi kỹ năng nhân vật đang có: danh sách "skills" của lớp (bỏ kỹ năng chỉ học được mà chưa học)
## + kỹ năng đã học qua sách / NPC mà lớp này học được (xếp sau, theo thứ tự đã học).
func class_skills() -> Array:
	var out: Array = []
	for sid in class_def().get("skills", []):
		var key := str(sid)
		if DB.skills.has(key) and not out.has(key) and (not SkillLearn.learn_only(key) or learned_skills.has(key)):
			out.append(key)
	for sid in learned_skills:
		var key := str(sid)
		if DB.skills.has(key) and not out.has(key) and SkillLearn.class_allowed(key, class_id):
			out.append(key)
	return out


## Gọi sau khi sửa trực tiếp learned_skills / skill_bar (GM): dựng lại thanh phím và chỉ số bị động.
func skills_changed() -> void:
	_bar_dirty = true
	invalidate_stats()
	stats_changed.emit()


func knows_skill(skill_id: String) -> bool:
	return class_skills().has(skill_id)


## Lý do chưa học được kỹ năng ("" nếu học được). Chưa tính học phí (xem npc_learn_blocker).
func learn_blocker(skill_id: String) -> String:
	var sk: Dictionary = DB.skills.get(skill_id, {})
	if sk.is_empty():
		return "Kỹ năng không tồn tại"
	if not SkillLearn.learn_only(skill_id):
		return "Kỹ năng này tự mở khóa khi lên cấp"
	if learned_skills.has(skill_id):
		return "Bạn đã học %s rồi" % str(sk.get("name", skill_id))
	if not SkillLearn.class_allowed(skill_id, class_id):
		return "Lớp %s không học được kỹ năng này" % str(class_def().get("name", class_id))
	if level < SkillLearn.min_level(skill_id):
		return "Cần đạt cấp %d để học" % SkillLearn.min_level(skill_id)
	return ""


## Học kỹ năng không tốn phí (dùng sách kỹ năng, GM). Trả về false nếu chưa học được.
func learn_skill(skill_id: String) -> bool:
	var why := learn_blocker(skill_id)
	if why != "":
		message.emit(why, Color(1.0, 0.8, 0.5))
		return false
	learned_skills.append(skill_id)
	_bar_dirty = true
	invalidate_stats()
	stats_changed.emit()
	message.emit("Đã học kỹ năng %s!" % str(DB.skills[skill_id].get("name", skill_id)), Color(0.7, 1.0, 0.8))
	return true


## Lý do chưa học được kỹ năng từ NPC này ("" nếu học được): gồm điều kiện cấp / lớp và học phí.
func npc_learn_blocker(skill_id: String, npc_id: String) -> String:
	if not SkillLearn.trainers(skill_id).has(npc_id):
		return "NPC này không dạy kỹ năng đó"
	var why := learn_blocker(skill_id)
	if why != "":
		return why
	var c: Dictionary = SkillLearn.block(skill_id)
	if gold < int(c.get("gold", 0)):
		return "Không đủ vàng (cần %d)" % int(c.get("gold", 0))
	if gems < int(c.get("gems", 0)):
		return "Không đủ Gem (cần %d)" % int(c.get("gems", 0))
	for it in SkillLearn.cost_items(skill_id):
		if count_item(str(it["id"])) < int(it["count"]):
			return "Thiếu %s x%d" % [DB.item_name(str(it["id"])), int(it["count"])]
	return ""


## Học kỹ năng từ NPC: trừ học phí rồi học.
func learn_from_npc(skill_id: String, npc_id: String) -> bool:
	var why := npc_learn_blocker(skill_id, npc_id)
	if why != "":
		message.emit(why, Color(1.0, 0.8, 0.5))
		return false
	var c: Dictionary = SkillLearn.block(skill_id)
	if int(c.get("gold", 0)) > 0:
		spend_gold(int(c["gold"]))
	if int(c.get("gems", 0)) > 0:
		spend_gems(int(c["gems"]))
	for it in SkillLearn.cost_items(skill_id):
		remove_item(str(it["id"]), int(it["count"]))
	return learn_skill(skill_id)


## 5 ô phím tắt 1-5: id kỹ năng chủ động ("" = trống). Chưa sắp xếp thì theo thứ tự class_skills(); ô trống tự nhận
## kỹ năng chủ động chưa có chỗ nên kỹ năng mới học nằm vào ô trống đầu tiên. Bị động không nằm trên thanh.
func hotbar() -> Array:
	if not _bar_dirty:
		return _bar_cache
	var pool: Array = []
	for sid in class_skills():
		if str(DB.skills.get(str(sid), {}).get("kind", "")) != "passive":
			pool.append(str(sid))
	var bar: Array = []
	for i in HOTBAR_SIZE:
		var want := str(skill_bar[i]) if i < skill_bar.size() else ""
		bar.append(want if want != "" and pool.has(want) and not bar.has(want) else "")
	for i in HOTBAR_SIZE:
		if str(bar[i]) != "":
			continue
		for sid in pool:
			if not bar.has(sid):
				bar[i] = sid
				break
	_bar_cache = bar
	_bar_dirty = false
	return bar


## Ô phím (0-4) đang chứa kỹ năng, -1 nếu không nằm trên thanh.
func hotbar_slot(skill_id: String) -> int:
	return hotbar().find(skill_id)


## Đặt kỹ năng chủ động vào ô phím slot (0-4). Kỹ năng đang ở ô khác thì hai ô đổi chỗ cho nhau.
func set_hotbar(skill_id: String, slot: int) -> bool:
	if slot < 0 or slot >= HOTBAR_SIZE or not class_skills().has(skill_id):
		return false
	if str(DB.skills.get(skill_id, {}).get("kind", "")) == "passive":
		return false
	var bar: Array = hotbar().duplicate()
	var old_slot := bar.find(skill_id)
	var displaced := str(bar[slot])
	bar[slot] = skill_id
	if old_slot >= 0 and old_slot != slot:
		bar[old_slot] = displaced
	skill_bar = bar
	_bar_dirty = true
	stats_changed.emit()
	return true


## Cấp tối đa nâng bằng điểm kỹ năng (mặc định "max_skill_level" trong config.json, từng kỹ năng ghi đè bằng "max_level").
func skill_max_level(skill_id: String) -> int:
	return maxi(1, int(DB.skills.get(skill_id, {}).get("max_level", DB.cfg("max_skill_level", 10))))


## Cấp đã nâng bằng điểm (chưa gồm trang bị). Kỹ năng mở khoá ở cấp 1.
func skill_base_level(skill_id: String) -> int:
	return clampi(int(skill_levels.get(skill_id, 1)), 1, skill_max_level(skill_id))


## Cấp kỹ năng đang có hiệu lực = cấp nâng bằng điểm + cấp từ trang bị (vượt cấp tối đa được).
func skill_level(skill_id: String) -> int:
	return skill_base_level(skill_id) + skill_bonus_level(skill_id)


## Cấp kỹ năng cần đạt để kích hoạt hiệu ứng đặc biệt ("special" trong skills.json).
func special_level(skill_id: String) -> int:
	return int(DB.skills.get(skill_id, {}).get("special_level", DB.cfg("special_level", 10)))


func special_active(skill_id: String) -> bool:
	var sk: Dictionary = DB.skills.get(skill_id, {})
	return sk.has("special") and level >= int(sk.get("unlock_level", 1)) and skill_level(skill_id) >= special_level(skill_id)


## Lý do chưa nâng được kỹ năng ("" nếu nâng được).
func upgrade_blocker(skill_id: String) -> String:
	var sk: Dictionary = DB.skills.get(skill_id, {})
	if sk.is_empty():
		return "Kỹ năng không tồn tại"
	if level < int(sk.get("unlock_level", 1)):
		return "Chưa mở khóa (cần cấp %d)" % int(sk.get("unlock_level", 1))
	if skill_base_level(skill_id) >= skill_max_level(skill_id):
		return "Đã đạt cấp tối đa"
	if skill_points <= 0:
		return "Hết điểm kỹ năng"
	return ""


func upgrade_skill(skill_id: String) -> bool:
	if upgrade_blocker(skill_id) != "":
		return false
	skill_levels[skill_id] = skill_base_level(skill_id) + 1
	skill_points -= 1
	var sk: Dictionary = DB.skills.get(skill_id, {})
	message.emit("%s đạt cấp %d" % [str(sk.get("name", skill_id)), skill_level(skill_id)], Color(0.7, 1.0, 0.8))
	if special_active(skill_id) and skill_base_level(skill_id) == special_level(skill_id):
		message.emit("Mở hiệu ứng đặc biệt của %s!" % str(sk.get("name", skill_id)), Color(1.0, 0.85, 0.3))
	invalidate_stats()
	stats_changed.emit()
	return true


## Hệ số sát thương của kỹ năng tấn công theo cấp (mỗi cấp thêm "skill_level_scale", mặc định 12% sát thương gốc).
func skill_damage_mult(skill_id: String) -> float:
	var sk: Dictionary = DB.skills.get(skill_id, {})
	var per_level := float(sk.get("level_scale", DB.stat_rules.get("skill_level_scale", 0.12)))
	return float(sk.get("damage_mult", 1.0)) * (1.0 + per_level * float(skill_level(skill_id) - 1))


## Hiệu quả hiện tại của một kỹ năng bị động: khoá chỉ số -> giá trị (đã nhân theo cấp bị động).
func passive_effects(skill_id: String) -> Dictionary:
	var out: Dictionary = {}
	var sk: Dictionary = DB.skills.get(skill_id, {})
	var level_mult := 1.0 + float(DB.stat_rules.get("passive_level_scale", 0.5)) * float(skill_bonus_level(skill_id))
	var effects: Dictionary = sk.get("stats", {})
	for k in effects.keys():
		out[str(k)] = float(effects[k]) * level_mult
	return out


func exp_to_next() -> int:
	if level >= int(DB.cfg("max_level", 50)):
		return 0
	return int(float(DB.cfg("exp_base", 40)) * pow(float(level), float(DB.cfg("exp_power", 1.55))))


func gain_exp(amount: int) -> void:
	if amount <= 0 or level >= int(DB.cfg("max_level", 50)):
		return
	xp += amount
	message.emit("+%d kinh nghiệm" % amount, Color(0.7, 0.9, 1.0))
	var leveled := false
	var gained := 0
	while level < int(DB.cfg("max_level", 50)) and xp >= exp_to_next():
		xp -= exp_to_next()
		level += 1
		gained += 1
		leveled = true
	if leveled:
		var ppl: Dictionary = DB.cfg("points_per_level", {})
		attr_points += gained * int(ppl.get("attr", 5))
		skill_points += gained * int(ppl.get("skill", 1))
		invalidate_stats()  # kỹ năng bị động có thể vừa mở khoá
		hp = max_hp()
		mp = max_mp()
		message.emit("Chúc mừng! Bạn lên cấp %d" % level, Color(1.0, 0.9, 0.3))
		message.emit("Nhận %d điểm chỉ số và %d điểm kỹ năng (bấm C để cộng)" % [gained * int(ppl.get("attr", 5)), gained * int(ppl.get("skill", 1))], Color(0.7, 1.0, 0.8))
		leveled_up.emit(level)
	stats_changed.emit()


func heal(hp_amount: int, mp_amount: int = 0) -> void:
	hp = clampi(hp + hp_amount, 0, max_hp())
	mp = clampi(mp + mp_amount, 0, max_mp())
	stats_changed.emit()


func add_gold(n: int) -> void:
	gold += n
	stats_changed.emit()


func spend_gold(n: int) -> bool:
	if gold < n:
		return false
	gold -= n
	stats_changed.emit()
	return true


func add_gems(n: int) -> void:
	gems += n
	stats_changed.emit()


func spend_gems(n: int) -> bool:
	if gems < n:
		return false
	gems -= n
	stats_changed.emit()
	return true


# ---------------------------------------------------------------- túi đồ
func count_item(id: String) -> int:
	var total := 0
	for s in inventory:
		if s != null and s["id"] == id:
			total += int(s["count"])
	return total


func free_slots() -> int:
	var n := 0
	for s in inventory:
		if s == null:
			n += 1
	return n


## Thêm vật phẩm, trả về số lượng KHÔNG nhét vừa (0 = thành công hoàn toàn).
## Trang bị không xếp chồng: mỗi món được roll chỉ số ngẫu nhiên riêng (ItemGen).
## quality: phẩm chất của món (trang bị quái rơi ra được roll phẩm chất); "" = phẩm chất mặc định của vật phẩm.
func add_item(id: String, count: int = 1, quality: String = "") -> int:
	var def: Dictionary = DB.item(id)
	if def.is_empty():
		push_warning("Vật phẩm không tồn tại: " + id)
		return 0
	if ItemGen.is_equip(id):
		var left_equip := count
		for n in count:
			if not _put_instance(ItemGen.make_instance(id, 1, quality)):
				break
			left_equip -= 1
		inventory_changed.emit()
		quests_changed.emit()
		return left_equip
	var stack_max := int(def.get("stack", 1))
	var left := count
	for i in inventory.size():
		if left <= 0:
			break
		var s: Variant = inventory[i]
		if s != null and s["id"] == id and int(s["count"]) < stack_max:
			var add := mini(left, stack_max - int(s["count"]))
			s["count"] = int(s["count"]) + add
			left -= add
	for i in inventory.size():
		if left <= 0:
			break
		if inventory[i] == null:
			var add2 := mini(left, stack_max)
			inventory[i] = {"id": id, "count": add2}
			left -= add2
	inventory_changed.emit()
	quests_changed.emit()
	return left


## Túi còn chỗ cho count món này không (không thay đổi gì). Trang bị chiếm một ô mỗi món; còn lại gộp chồng trước rồi tới ô trống.
func has_room_for(id: String, count: int = 1) -> bool:
	var def: Dictionary = DB.item(id)
	if def.is_empty():
		return false
	var left := count
	var stack_max := 1 if ItemGen.is_equip(id) else int(def.get("stack", 1))
	if stack_max > 1:
		for s in inventory:
			if s != null and s["id"] == id and int(s["count"]) < stack_max:
				left -= stack_max - int(s["count"])
				if left <= 0:
					return true
	for s2 in inventory:
		if s2 == null:
			left -= stack_max
			if left <= 0:
				return true
	return left <= 0


## Bỏ nguyên một instance đã có sẵn chỉ số (ví dụ món vừa tháo ra) vào túi. Trả về false nếu túi đầy.
func add_instance(inst: Dictionary) -> bool:
	var ok := _put_instance(inst)
	inventory_changed.emit()
	quests_changed.emit()
	return ok


func _put_instance(inst: Dictionary) -> bool:
	for i in inventory.size():
		if inventory[i] == null:
			inventory[i] = inst
			return true
	return false


func remove_item(id: String, count: int = 1) -> bool:
	if count_item(id) < count:
		return false
	var left := count
	for i in range(inventory.size() - 1, -1, -1):
		if left <= 0:
			break
		var s: Variant = inventory[i]
		if s != null and s["id"] == id:
			var take := mini(left, int(s["count"]))
			s["count"] = int(s["count"]) - take
			left -= take
			if int(s["count"]) <= 0:
				inventory[i] = null
	inventory_changed.emit()
	quests_changed.emit()
	return true


# ---------------------------------------------------------------- kho đồ (rương đồ)
## Mảng ô của kho `sid`, tạo mới nếu chưa có và nới ra cho đủ `slots` ô (không bao giờ cắt bớt ô đang có đồ).
func stash(sid: String, slots: int) -> Array:
	var arr: Array = storage.get(sid, [])
	if arr.size() < slots:
		arr.resize(slots)
	storage[sid] = arr
	return arr


## Cất vật phẩm ở ô túi `bag_index` vào kho. Trả về số lượng đã cất (0 = kho đầy).
func stash_deposit(sid: String, slots: int, bag_index: int, count: int = 1 << 30) -> int:
	var moved := Storage.move(inventory, bag_index, stash(sid, slots), count)
	if moved > 0:
		_stash_moved()
	return moved


## Lấy vật phẩm ở ô kho `index` ra túi. Trả về số lượng đã lấy (0 = túi đầy).
func stash_withdraw(sid: String, slots: int, index: int, count: int = 1 << 30) -> int:
	var moved := Storage.move(stash(sid, slots), index, inventory, count)
	if moved > 0:
		_stash_moved()
	return moved


## Gộp chồng và xếp gọn kho.
func stash_sort(sid: String, slots: int) -> void:
	Storage.sort(stash(sid, slots))
	storage_changed.emit()


func _stash_moved() -> void:
	storage_changed.emit()
	inventory_changed.emit()
	quests_changed.emit()  # nhiệm vụ thu thập đếm theo túi đồ nên đổi khi cất / lấy


func remove_at(index: int, count: int = 1) -> void:
	var s: Variant = inventory[index]
	if s == null:
		return
	s["count"] = int(s["count"]) - count
	if int(s["count"]) <= 0:
		inventory[index] = null
	inventory_changed.emit()
	quests_changed.emit()


## Trả về "" nếu mặc được, ngược lại trả về lý do.
func can_equip(id: String) -> String:
	var def: Dictionary = DB.item(id)
	if def.get("type", "") != "equip":
		return "Không phải trang bị"
	if level < int(def.get("req_level", 1)):
		return "Cần cấp %d" % int(def.get("req_level", 1))
	var classes: Array = def.get("classes", [])
	if not classes.is_empty() and not (class_id in classes):
		return "Không dùng được cho lớp này"
	return Appearance.gender_blocker(def, class_id)


## Dùng vật phẩm ở ô index: uống thuốc hoặc mặc trang bị.
# ------------------------------------------------------------------ thú cưng / thú cưỡi
func owns_pet(pet_id: String) -> bool:
	return pets.has(pet_id)


func owns_mount(mount_id: String) -> bool:
	return mount_id in mounts


func pet_level(pet_id: String) -> int:
	return int(pets.get(pet_id, {}).get("level", 1))


func pet_exp(pet_id: String) -> int:
	return int(pets.get(pet_id, {}).get("exp", 0))


## Nhận một thú cưng ("pet") hoặc thú cưỡi ("mount") mới. Trả về false nếu id sai hoặc đã có (không mất gì).
## Con đầu tiên mỗi loại tự được chọn: thú cưng đầu tiên được triệu hồi, thú cưỡi đầu tiên được chọn để cưỡi.
func unlock_companion(kind: String, comp_id: String) -> bool:
	if kind == "pet" and DB.pets.has(comp_id):
		if pets.has(comp_id):
			message.emit("Bạn đã có %s rồi" % str(DB.pets[comp_id].get("name", comp_id)), Color(1, 0.8, 0.5))
			return false
		pets[comp_id] = {"level": 1, "exp": 0}
		message.emit("Bạn nhận được thú cưng %s!" % str(DB.pets[comp_id].get("name", comp_id)), Color(1.0, 0.9, 0.4))
		if active_pet == "":
			active_pet = comp_id
			_last_pet = comp_id
	elif kind == "mount" and DB.mounts.has(comp_id):
		if owns_mount(comp_id):
			message.emit("Bạn đã có %s rồi" % str(DB.mounts[comp_id].get("name", comp_id)), Color(1, 0.8, 0.5))
			return false
		mounts.append(comp_id)
		message.emit("Bạn nhận được thú cưỡi %s!" % str(DB.mounts[comp_id].get("name", comp_id)), Color(1.0, 0.9, 0.4))
		if active_mount == "":
			active_mount = comp_id
	else:
		return false
	companions_changed.emit()
	return true


## Triệu hồi thú cưng pet_id, hoặc cất thú cưng đang theo khi pet_id = "".
func summon_pet(pet_id: String) -> void:
	if pet_id != "" and not owns_pet(pet_id):
		return
	active_pet = pet_id
	if pet_id != "":
		_last_pet = pet_id
	companions_changed.emit()


## Phím tắt: đang có thú cưng theo thì cất, không thì gọi lại con gần nhất (hoặc con đầu tiên đang có).
func toggle_pet() -> void:
	if active_pet != "":
		summon_pet("")
		return
	if owns_pet(_last_pet):
		summon_pet(_last_pet)
	elif not pets.is_empty():
		summon_pet(str(pets.keys()[0]))
	else:
		message.emit("Bạn chưa có thú cưng", Color(1, 0.8, 0.5))


## Chọn thú cưỡi sẽ cưỡi. Đang cưỡi thì đổi sang con mới ngay.
func select_mount(mount_id: String) -> void:
	if not owns_mount(mount_id):
		return
	active_mount = mount_id
	companions_changed.emit()


## Chia một phần EXP quái cho thú cưng đang theo (config pets.exp_share). Gọi khi hạ quái.
func pet_gain_exp(kill_exp: int) -> void:
	if active_pet == "" or not pets.has(active_pet) or kill_exp <= 0:
		return
	var amount := int(round(float(kill_exp) * float(Companions.cfg().get("exp_share", 0.5))))
	var st: Dictionary = pets[active_pet]
	var lv := int(st.get("level", 1))
	if amount <= 0 or lv >= Companions.max_level():
		return
	var xp_now := int(st.get("exp", 0)) + amount
	var up := 0
	while lv < Companions.max_level() and xp_now >= Companions.exp_to_next(lv):
		xp_now -= Companions.exp_to_next(lv)
		lv += 1
		up += 1
		for sk in Companions.skills_of(active_pet):
			if int(sk.get("unlock_level", 1)) == lv:
				message.emit("%s học được chiêu %s!" % [str(DB.pets[active_pet].get("name", "")), str(sk.get("name", ""))], Color(0.7, 1.0, 0.8))
	st["level"] = lv
	st["exp"] = 0 if lv >= Companions.max_level() else xp_now
	if up > 0:
		message.emit("%s lên cấp %d!" % [str(DB.pets[active_pet].get("name", "")), lv], Color(1.0, 0.9, 0.3))
	companions_changed.emit()


func use_item(index: int) -> bool:
	var s: Variant = inventory[index]
	if s == null:
		return false
	var id: String = s["id"]
	var def: Dictionary = DB.item(id)
	match str(def.get("type", "")):
		"consumable":
			return _use_consumable(index, id, def)
		"equip":
			return equip_from_inventory(index)
		"chest":  # rương báu: nhận ngẫu nhiên vật phẩm / vàng / Gem theo bảng rơi của rương (xem Chests)
			return _open_chest(index)
		"skillbook":  # sách kỹ năng: học kỹ năng rồi sách mất đi (xem SkillLearn)
			if learn_skill(SkillLearn.book_skill(id)):
				remove_at(index, 1)
				return true
			return false
		"companion":  # trứng thú cưng / dây cương thú cưỡi: dùng một lần để nhận thú
			var comp: Dictionary = def.get("companion", {})
			if unlock_companion(str(comp.get("kind", "")), str(comp.get("id", ""))):
				remove_at(index, 1)
				return true
			return false
	message.emit("Không thể dùng vật phẩm này", Color(1, 0.8, 0.5))
	return false


## Dùng vật phẩm tiêu thụ: hồi máu / mana, hồi điểm đói, buff theo thời gian (xem ItemEffects). Không có tác dụng nào thì giữ nguyên vật phẩm.
func _use_consumable(index: int, id: String, def: Dictionary) -> bool:
	if ItemEffects.is_revive(def):
		message.emit("%s tự dùng khi bạn gục ngã (hộp thoại hồi sinh, hoặc bật trong Menu > Auto)." % str(def.get("name", id)), Color(1, 0.9, 0.6))
		return false
	var eff := ItemEffects.effect_of(def)
	var hp_add := int(eff.get("hp", 0))
	var mp_add := int(eff.get("mp", 0))
	var food := float(eff.get("hunger", 0.0))
	var buffs := ItemEffects.buffs_of(eff)
	var can_buff := false
	for b in buffs:
		var bd: Dictionary = b
		if item_buff_accepts(str(bd["kind"]), float(bd["amount"])):
			can_buff = true
	var useful := (hp_add > 0 and hp < max_hp()) or (mp_add > 0 and mp < max_mp()) \
			or (food > 0.0 and hunger_enabled() and hunger_now() < hunger_max()) or can_buff
	if not useful:
		if not buffs.is_empty() and hp_add == 0 and mp_add == 0 and food <= 0.0:
			message.emit("Đang có hiệu ứng tương tự mạnh hơn hoặc bằng, chưa cần dùng", Color(1, 0.8, 0.5))
		else:
			message.emit("Chỉ số đã đầy", Color(1, 0.8, 0.5))
		return false
	var wait := item_wait(def)
	if wait > 0.0:
		message.emit("%s đang hồi, còn %.1f giây" % [str(def.get("name", id)), wait], Color(1, 0.8, 0.5))
		return false
	var hp_gain := clampi(hp_add, 0, maxi(0, max_hp() - hp))
	var mp_gain := clampi(mp_add, 0, maxi(0, max_mp() - mp))
	remove_at(index, 1)
	heal(hp_add, mp_add)
	for g in ItemEffects.cooldown_groups(def):
		var gs := str(g)
		var cd := ItemEffects.cooldown_of(def, gs)
		if cd > 0.0:
			potion_cd[gs] = cd
			potion_cd_total[gs] = cd
	if hp_gain > 0 or mp_gain > 0:
		recovered.emit(hp_gain, mp_gain)
	if food > 0.0:
		add_hunger(food)
	message.emit("Đã dùng %s" % def.get("name", id), Color(0.8, 1, 0.8))
	for b in buffs:
		var bd2: Dictionary = b
		if add_item_buff(str(bd2["kind"]), float(bd2["amount"]), float(bd2["duration"]), id):
			message.emit("  %s trong %s" % [ItemEffects.buff_text(str(bd2["kind"]), float(bd2["amount"])), ItemEffects.duration_text(float(bd2["duration"]))],
					ItemEffects.color_of(str(bd2["kind"])))
	return true


# ---------------------------------------------------------------- thời gian hồi của bình thuốc
## Gọi mỗi khung hình khi người chơi đang hoạt động.
func tick_potion_cd(delta: float) -> void:
	for k in ["hp", "mp"]:
		var left := float(potion_cd[k])
		if left > 0.0:
			potion_cd[k] = maxf(0.0, left - delta)


## Giây còn phải chờ trước khi dùng được đồ hồi "hp" / "mp" (0 = dùng được).
func potion_wait(kind: String) -> float:
	return float(potion_cd.get(kind, 0.0))


## 0..1 (1 = vừa dùng xong): cho vòng hồi chiêu trên nút bình.
func potion_cd_ratio(kind: String) -> float:
	var left := potion_wait(kind)
	if left <= 0.0:
		return 0.0
	return clampf(left / maxf(0.01, float(potion_cd_total.get(kind, 1.0))), 0.0, 1.0)


## Giây còn phải chờ trước khi dùng được vật phẩm tiêu thụ này (0 = dùng được).
func item_wait(def: Dictionary) -> float:
	var w := 0.0
	for g in ItemEffects.cooldown_groups(def):
		var gs := str(g)
		if ItemEffects.cooldown_of(def, gs) > 0.0:
			w = maxf(w, potion_wait(gs))
	return w


# ---------------------------------------------------------------- buff từ vật phẩm (thời gian thật, lưu cùng file save)
func item_buff(kind: String) -> float:
	var b: Variant = item_buffs.get(kind, null)
	if b is Dictionary:
		var bd: Dictionary = b
		return float(bd.get("amount", 0.0))
	return 0.0


## Buff mới có được nhận không: chưa có buff cùng loại, hoặc buff mới mạnh hơn / bằng (làm mới thời gian). Yếu hơn thì từ chối để không phí vật phẩm.
func item_buff_accepts(kind: String, amount: float) -> bool:
	return amount >= item_buff(kind) - 0.0001


func add_item_buff(kind: String, amount: float, duration: float, item_id: String = "") -> bool:
	if amount <= 0.0 or duration <= 0.0 or not item_buff_accepts(kind, amount):
		return false
	var cur: Variant = item_buffs.get(kind, null)
	var left := duration
	if cur is Dictionary:
		var cd: Dictionary = cur
		if absf(float(cd.get("amount", 0.0)) - amount) < 0.0001:  # cùng độ mạnh: cộng dồn thời gian
			left = float(cd.get("time", 0.0)) + duration
	item_buffs[kind] = {"amount": amount, "time": left, "total": maxf(left, duration), "item": item_id}
	stats_changed.emit()
	return true


## Gọi mỗi khung hình khi người chơi đang hoạt động: trừ thời gian, hết hạn thì xoá và báo.
func tick_item_buffs(delta: float) -> void:
	if item_buffs.is_empty():
		return
	var expired: Array = []
	for k in item_buffs.keys():
		var b: Dictionary = item_buffs[k]
		b["time"] = float(b.get("time", 0.0)) - delta
		if float(b["time"]) <= 0.0:
			expired.append(str(k))
	for k in expired:
		item_buffs.erase(k)
		message.emit("Hiệu ứng \"%s\" đã hết." % ItemEffects.kind_name(k), Color(0.8, 0.85, 1.0))
	if not expired.is_empty():
		stats_changed.emit()


func exp_buff_mult() -> float:
	return 1.0 + item_buff("exp")


func damage_buff_mult() -> float:
	return 1.0 + item_buff("damage")


func guard_buff() -> float:
	return clampf(item_buff("guard"), 0.0, 0.9)


## Hệ số nhân tỉ lệ rơi của một vật phẩm theo buff may mắn: chỉ áp cho đồ có phẩm chất từ luck_min_rank trở lên.
## quality: phẩm chất của món ("" = phẩm chất mặc định của vật phẩm).
func luck_mult_for(item_id: String, quality: String = "") -> float:
	var lk := item_buff("luck")
	if lk <= 0.0:
		return 1.0
	return 1.0 + lk if DB.quality_rank(item_id, quality) >= ItemEffects.luck_min_rank() else 1.0


# ---------------------------------------------------------------- điểm đói (config.json -> "hunger")
func hunger_enabled() -> bool:
	return bool(_hunger_cfg().get("enabled", true))


func _hunger_cfg() -> Dictionary:
	var raw: Variant = DB.cfg("hunger", {})
	if raw is Dictionary:
		var d: Dictionary = raw
		return d
	return {}


func hunger_max() -> float:
	return maxf(1.0, float(_hunger_cfg().get("max", 100.0)))


## Thông số trong config.json -> hunger: per_attack, per_skill, rest_regen, rest_delay, warn_below.
func hunger_num(key: String, default_value: float) -> float:
	return float(_hunger_cfg().get(key, default_value))


func hunger_now() -> float:
	if hunger < 0.0:
		return hunger_max()
	return clampf(hunger, 0.0, hunger_max())


## Hết đói: đang bật tính năng và điểm đói về 0, người chơi không đánh quái được.
func hunger_empty() -> bool:
	return hunger_enabled() and hunger_now() <= 0.0


func add_hunger(n: float) -> void:
	hunger = clampf(hunger_now() + n, 0.0, hunger_max())


func spend_hunger(n: float) -> void:
	if hunger_enabled() and n > 0.0:
		hunger = clampf(hunger_now() - n, 0.0, hunger_max())


## Chỉ số trong túi của vật phẩm hồi sinh đầu tiên; -1 nếu không có.
func find_revive_item() -> int:
	for i in inventory.size():
		var s: Variant = inventory[i]
		if s != null and ItemEffects.is_revive(DB.item(str((s as Dictionary)["id"]))):
			return i
	return -1


## Mở rương báu ở ô index. Cần đủ ô trống cho trường hợp xấu nhất (Chests.slots_needed); chưa đủ thì giữ nguyên rương.
## Đủ chỗ trong túi để mở rương ở ô index chưa (tính trường hợp xấu nhất, xem Chests.slots_needed)?
## Mở rương cuối cùng trong ô thì chính ô đó trống ra.
func chest_has_room(index: int) -> bool:
	var s: Variant = inventory[index]
	if s == null:
		return false
	var d: Dictionary = s
	return free_slots() + (1 if int(d.get("count", 1)) <= 1 else 0) >= Chests.slots_needed(str(d["id"]))


func _open_chest(index: int) -> bool:
	var s: Dictionary = inventory[index]
	var id := str(s["id"])
	var chest_name := DB.item_name(id)
	if Chests.entries(id).is_empty():
		message.emit("%s trống rỗng (chưa có bảng rơi hợp lệ)." % chest_name, Color(1, 0.8, 0.5))
		return false
	if not chest_has_room(index):
		message.emit("Túi đồ không đủ chỗ: cần ít nhất %d ô trống để mở %s." % [Chests.slots_needed(id), chest_name], Color(1, 0.6, 0.5))
		return false
	var results := Chests.roll(id)
	remove_at(index, 1)
	message.emit("Mở %s:" % chest_name, DB.quality_color(id))
	for r in results:  # phần thưởng vào túi ngay (đóng game giữa hoạt ảnh cũng không mất đồ)
		if r.has("item"):
			var iid := str(r["item"])
			var left := add_item(iid, int(r["count"]))
			if left > 0 and Game.world != null and Game.world.player != null:  # không xảy ra nếu slots_needed đúng; phòng hờ
				Game.world.spawn_loot(iid, left, 0, Game.world.player.global_position)
		elif r.has("gold"):
			add_gold(int(r["gold"]))
		elif r.has("gem"):
			add_gems(int(r["gem"]))
	if not Game.chest_anim_on():  # có hoạt ảnh thì từng dòng nhật ký hiện đúng lúc phần thưởng lộ ra (ChestAnim)
		for r in results:
			var d := Chests.describe(r)
			message.emit("  + %s" % str(d["label"]), d["color"])
	chest_opened.emit(id, results)
	return true


func equip_from_inventory(index: int) -> bool:
	var s: Variant = inventory[index]
	if s == null:
		return false
	var id: String = s["id"]
	var reason := can_equip(id)
	if reason != "":
		message.emit(reason, Color(1, 0.6, 0.5))
		return false
	var slot := _target_slot(str(DB.item(id).get("slot", "")))
	if slot == "":
		return false
	var old: Dictionary = equipped(slot)
	var worn: Dictionary = (s as Dictionary).duplicate(true)  # giữ nguyên chỉ số roll, cấp cường hóa và đá đã khảm
	worn["count"] = 1
	equipment[slot] = worn
	message.emit("Đã mặc %s" % DB.item_name(id), DB.quality_color_of(worn))
	inventory[index] = null
	if not old.is_empty():
		inventory[index] = old  # món cũ về đúng ô vừa trống, giữ nguyên chỉ số đã roll
	invalidate_stats()
	hp = mini(hp, max_hp())
	mp = mini(mp, max_mp())
	inventory_changed.emit()
	stats_changed.emit()
	return true


## Ô mà một loại trang bị sẽ được mặc vào (xem _target_slot).
func target_slot(item_slot: String) -> String:
	return _target_slot(item_slot)


## Chọn ô để mặc một loại trang bị: ưu tiên ô đang trống, hết chỗ thì thay ô đầu tiên (nhẫn 1).
## Trả về "" nếu loại trang bị không hợp lệ.
func _target_slot(item_slot: String) -> String:
	var targets: Array = ITEM_SLOT_TARGETS.get(item_slot, [])
	for s in targets:
		if equipped_id(str(s)) == "":
			return str(s)
	return str(targets[0]) if not targets.is_empty() else ""


func unequip(slot: String) -> bool:
	var e := equipped(slot)
	if e.is_empty():
		return false
	if free_slots() <= 0:
		message.emit("Túi đồ đã đầy", Color(1, 0.6, 0.5))
		return false
	equipment[slot] = null
	add_instance(e)
	invalidate_stats()
	hp = mini(hp, max_hp())
	mp = mini(mp, max_mp())
	message.emit("Đã tháo %s" % DB.item_name(str(e.get("id", ""))), DB.quality_color_of(e))
	stats_changed.emit()
	return true


func sell_at(index: int, count: int = 1) -> bool:
	var s: Variant = inventory[index]
	if s == null:
		return false
	var def: Dictionary = DB.item(str(s["id"]))
	if bool(def.get("no_sell", false)):  # items.json: "no_sell": true (Cánh, lông, xương cánh...) không bán được
		message.emit("%s không thể bán" % str(def.get("name", "?")), Color(1, 0.6, 0.5))
		return false
	var n := mini(count, int(s["count"]))
	add_gold(int(def.get("sell", 0)) * n)
	remove_at(index, n)
	message.emit("Đã bán %s x%d" % [def.get("name", "?"), n], Color(1, 0.9, 0.5))
	return true


## Giá bán trong shop: {"gold": vàng, "gems": Gem} cho một đơn vị. Vật phẩm có "gem_price" thì mua bằng Gem.
func shop_price(id: String) -> Dictionary:
	var def: Dictionary = DB.item(id)
	var g := int(def.get("gem_price", 0))
	if g > 0:
		return {"gold": 0, "gems": g}
	return {"gold": int(def.get("price", 0)), "gems": 0}


func buy(id: String, count: int = 1) -> bool:
	var def: Dictionary = DB.item(id)
	var price := shop_price(id)
	var cost := int(price["gold"]) * count
	var gem_cost := int(price["gems"]) * count
	if gold < cost:
		message.emit("Không đủ vàng", Color(1, 0.6, 0.5))
		return false
	if gems < gem_cost:
		message.emit("Không đủ Gem", Color(1, 0.6, 0.5))
		return false
	var stack_max := int(def.get("stack", 1))
	var room := free_slots() * stack_max
	for s in inventory:
		if s != null and s["id"] == id:
			room += stack_max - int(s["count"])
	if room < count:
		message.emit("Túi đồ đã đầy", Color(1, 0.6, 0.5))
		return false
	spend_gold(cost)
	spend_gems(gem_cost)
	add_item(id, count)
	message.emit("Đã mua %s x%d" % [def.get("name", "?"), count], Color(0.8, 1, 0.8))
	return true


# ---------------------------------------------------------------- hảo hữu & đồng hành
func bond_points(npc_id: String) -> int:
	return int(bonds.get(npc_id, 0))


func bond_level(npc_id: String) -> int:
	return Bonds.level_index(npc_id, bond_points(npc_id))


## Cộng (hoặc trừ, n âm) điểm hảo hữu, chặn trong [0, max_points]. Trả về số điểm thực sự thay đổi.
func add_bond(npc_id: String, n: int) -> int:
	var before := bond_points(npc_id)
	var after := clampi(before + n, 0, Bonds.max_points())
	if after == before:
		return 0
	bonds[npc_id] = after
	var old_lv := Bonds.level_index(npc_id, before)
	var new_lv := Bonds.level_index(npc_id, after)
	if new_lv > old_lv:
		message.emit("Hảo hữu với %s tăng: %s!" % [str(DB.npcs.get(npc_id, {}).get("name", npc_id)), Bonds.level_title(npc_id, new_lv)], Color(1.0, 0.7, 0.85))
	bonds_changed.emit()
	return after - before


## Trạng thái "hôm nay" của NPC; qua ngày thật mới thì tự đặt lại.
func _day_state(npc_id: String) -> Dictionary:
	var today := Bonds.today()
	var raw: Variant = bond_day.get(npc_id, null)
	if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("day", "")) == today:
		return raw as Dictionary
	var fresh: Dictionary = {"day": today, "talked": false, "gifts": 0}
	bond_day[npc_id] = fresh
	return fresh


func can_chat_today(npc_id: String) -> bool:
	return not bool(_day_state(npc_id).get("talked", false))


func gifts_left(npc_id: String) -> int:
	return maxi(0, int(Bonds.cfg().get("gifts_per_day", 3)) - int(_day_state(npc_id).get("gifts", 0)))


## Trò chuyện: lần đầu trong ngày thì được cộng điểm. Trả về điểm nhận được (0 nếu hôm nay đã trò chuyện).
func chat_with(npc_id: String) -> int:
	var st := _day_state(npc_id)
	if bool(st.get("talked", false)):
		return 0
	st["talked"] = true
	return add_bond(npc_id, int(Bonds.cfg().get("talk_points", 2)))


## Tặng quà từ ô túi index. Trả về {"ok": bool, "delta": điểm đổi, "taste": like / neutral / dislike / full}.
func give_gift(npc_id: String, index: int) -> Dictionary:
	var s: Variant = inventory[index] if index >= 0 and index < inventory.size() else null
	if s == null or not Bonds.is_giftable(npc_id, str(s["id"])):
		return {"ok": false, "delta": 0, "taste": ""}
	if gifts_left(npc_id) <= 0:
		return {"ok": false, "delta": 0, "taste": "full"}
	var item_id := str(s["id"])
	var kind := Bonds.taste(npc_id, item_id)
	var value := Bonds.gift_value(npc_id, item_id)
	var st := _day_state(npc_id)
	st["gifts"] = int(st.get("gifts", 0)) + 1
	remove_at(index, 1)
	var delta := add_bond(npc_id, value)
	if delta == 0:
		bonds_changed.emit()
	return {"ok": true, "delta": value, "taste": kind}


func scene_seen(scene_id: String) -> bool:
	return scene_id in scenes_seen


## Xem xong một cảnh: lần đầu thì nhận thưởng (exp, vàng, Gem, vật phẩm, điểm hảo hữu).
func finish_scene(npc_id: String, scene: Dictionary) -> void:
	var sid := str(scene.get("id", ""))
	if sid == "" or sid in scenes_seen:
		return
	scenes_seen.append(sid)
	var rw: Variant = scene.get("reward", {})
	if typeof(rw) == TYPE_DICTIONARY:
		give_reward(rw as Dictionary)
		if int((rw as Dictionary).get("bond", 0)) > 0:
			add_bond(npc_id, int((rw as Dictionary)["bond"]))
	bonds_changed.emit()


## Thưởng chung: exp, gold, gems, items [{id, count}].
func give_reward(rw: Dictionary) -> void:
	add_gold(int(rw.get("gold", 0)))
	if int(rw.get("gems", 0)) > 0:
		add_gems(int(rw["gems"]))
	for entry in rw.get("items", []):
		var left := add_item(str(entry["id"]), int(entry["count"]))
		if left > 0:
			message.emit("Túi đầy, mất %s x%d" % [DB.item_name(str(entry["id"])), left], Color(1, 0.6, 0.5))
	if int(rw.get("exp", 0)) > 0:
		gain_exp(int(rw["exp"]))


func is_ally(npc_id: String) -> bool:
	return npc_id in allies


func is_ally_active(npc_id: String) -> bool:
	return npc_id in active_allies


## Lý do chưa mời được NPC đi cùng, "" nếu mời được (đủ điểm hảo hữu, đủ vàng nếu mời lần đầu).
func recruit_blocker(npc_id: String) -> String:
	var r := Bonds.recruit_def(npc_id)
	if r.is_empty():
		return "NPC này không đi cùng được"
	if bond_points(npc_id) < int(r.get("at", 0)):
		return "Cần thân thiết hơn (%d điểm hảo hữu)" % int(r.get("at", 0))
	if not is_ally(npc_id):
		var cost := int(r.get("cost", {}).get("gold", 0)) if typeof(r.get("cost", {})) == TYPE_DICTIONARY else 0
		if gold < cost:
			return "Cần %d vàng" % cost
	return ""


## Mời NPC đi cùng. Lần đầu mất phí "cost" và mở khóa vĩnh viễn; những lần sau triệu tập miễn phí.
## Đã đủ số đồng hành thì người đến trước phải ra đi.
func recruit(npc_id: String) -> bool:
	var why := recruit_blocker(npc_id)
	if why != "":
		message.emit(why, Color(1, 0.6, 0.5))
		return false
	if not is_ally(npc_id):
		var r := Bonds.recruit_def(npc_id)
		var cost_v: Variant = r.get("cost", {})
		var cost := int((cost_v as Dictionary).get("gold", 0)) if typeof(cost_v) == TYPE_DICTIONARY else 0
		if cost > 0:
			spend_gold(cost)
		allies.append(npc_id)
	if npc_id not in active_allies:
		while active_allies.size() >= Bonds.max_active_allies():
			active_allies.remove_at(0)
		active_allies.append(npc_id)
	message.emit("%s đã đi cùng bạn" % str(DB.npcs.get(npc_id, {}).get("name", npc_id)), Color(0.6, 1.0, 0.8))
	companions_changed.emit()
	bonds_changed.emit()
	return true


func dismiss_ally(npc_id: String) -> void:
	if npc_id in active_allies:
		active_allies.erase(npc_id)
		companions_changed.emit()
		bonds_changed.emit()


# ---------------------------------------------------------------- nhiệm vụ
func quest_state(qid: String) -> String:
	if not quests.has(qid):
		return ""
	return str(quests[qid]["state"])


func quest_available(qid: String) -> bool:
	var q: Dictionary = DB.quests.get(qid, {})
	if q.is_empty() or quests.has(qid):
		return false
	if level < int(q.get("min_level", 1)):
		return false
	var pre := str(q.get("prereq", ""))
	return pre == "" or quest_state(pre) == "done"


func accept_quest(qid: String) -> void:
	if not quest_available(qid):
		return
	quests[qid] = {"state": "active", "progress": {}}
	message.emit("Nhận nhiệm vụ: %s" % DB.quests[qid]["name"], Color(1, 0.9, 0.4))
	quests_changed.emit()


func objective_progress(qid: String, idx: int) -> int:
	var q: Dictionary = DB.quests.get(qid, {})
	var obj: Dictionary = q["objectives"][idx]
	var need := int(obj["count"])
	if obj["type"] == "collect":
		return mini(count_item(str(obj["item"])), need)
	var prog: Dictionary = quests.get(qid, {}).get("progress", {})
	return mini(int(prog.get(str(idx), 0)), need)


func quest_complete(qid: String) -> bool:
	if quest_state(qid) != "active":
		return false
	var q: Dictionary = DB.quests.get(qid, {})
	for i in q["objectives"].size():
		if objective_progress(qid, i) < int(q["objectives"][i]["count"]):
			return false
	return true


## Số giây còn lại cho tới khi Boss xuất hiện lại (0 = đã sẵn sàng).
func boss_wait_seconds(boss_id: String) -> float:
	return maxf(0.0, float(boss_respawn.get(boss_id, 0.0)) - Time.get_unix_time_from_system())


func set_boss_killed(boss_id: String, respawn_seconds: float) -> void:
	boss_respawn[boss_id] = Time.get_unix_time_from_system() + respawn_seconds


## Cộng 1 vào bộ đếm Tinh Anh đã hạ của map, trả về số đếm mới.
# ---------------------------------------------------------------- phó bản
## Số lượt đã vào phó bản hôm nay (ngày thật của máy; sang ngày mới thì về 0).
func dungeon_runs_today(dungeon_id: String) -> int:
	var e: Variant = dungeon_days.get(dungeon_id, null)
	if typeof(e) != TYPE_DICTIONARY:
		return 0
	var ed: Dictionary = e
	if str(ed.get("day", "")) != Dungeons.today():
		return 0
	return maxi(0, int(ed.get("runs", 0)))


func add_dungeon_run(dungeon_id: String) -> void:
	dungeon_days[dungeon_id] = {"day": Dungeons.today(), "runs": dungeon_runs_today(dungeon_id) + 1}


## Ghi nhận kết quả: floors = số tầng đã vượt qua; won = thông quan cả phó bản.
func dungeon_record(dungeon_id: String, floors: int, won: bool) -> void:
	dungeon_best[dungeon_id] = maxi(int(dungeon_best.get(dungeon_id, 0)), floors)
	if won:
		dungeon_clears[dungeon_id] = int(dungeon_clears.get(dungeon_id, 0)) + 1


## Đặt lại lượt vào hôm nay (bảng GM). dungeon_id rỗng = tất cả phó bản.
func reset_dungeon_runs(dungeon_id: String = "") -> void:
	if dungeon_id == "":
		dungeon_days.clear()
	else:
		dungeon_days.erase(dungeon_id)


func add_elite_kill(p_map_id: String) -> int:
	var n := int(elite_kills.get(p_map_id, 0)) + 1
	elite_kills[p_map_id] = n
	return n


func elite_kill_count(p_map_id: String) -> int:
	return int(elite_kills.get(p_map_id, 0))


func set_elite_kills(p_map_id: String, n: int) -> void:
	if n <= 0:
		elite_kills.erase(p_map_id)
	else:
		elite_kills[p_map_id] = n


func notify_kill(monster_id: String) -> void:
	var changed := false
	for qid in quests.keys():
		if quests[qid]["state"] != "active":
			continue
		var q: Dictionary = DB.quests.get(qid, {})
		for i in q.get("objectives", []).size():
			var obj: Dictionary = q["objectives"][i]
			if obj["type"] == "kill" and obj["target"] == monster_id:
				var key := str(i)
				var cur := int(quests[qid]["progress"].get(key, 0))
				if cur < int(obj["count"]):
					quests[qid]["progress"][key] = cur + 1
					changed = true
					message.emit("%s: %d/%d" % [q["name"], cur + 1, int(obj["count"])], Color(1, 0.95, 0.6))
	if changed:
		quests_changed.emit()


func turn_in_quest(qid: String) -> bool:
	if not quest_complete(qid):
		return false
	var q: Dictionary = DB.quests[qid]
	for obj in q["objectives"]:
		if obj["type"] == "collect":
			remove_item(str(obj["item"]), int(obj["count"]))
	var rw: Dictionary = q.get("reward", {})
	add_gold(int(rw.get("gold", 0)))
	if int(rw.get("gems", 0)) > 0:
		add_gems(int(rw["gems"]))
	for entry in rw.get("items", []):
		var left := add_item(str(entry["id"]), int(entry["count"]))
		if left > 0:
			message.emit("Túi đầy, mất %s x%d" % [DB.item_name(str(entry["id"])), left], Color(1, 0.6, 0.5))
	quests[qid]["state"] = "done"
	message.emit("Hoàn thành: %s" % q["name"], Color(0.5, 1, 0.6))
	gain_exp(int(rw.get("exp", 0)))
	quests_changed.emit()
	var done_id := qid
	Game.get_tree().create_timer(0.4).timeout.connect(func() -> void:
		if not Game.story_active:
			StoryScenes.try_trigger("quest_done", {"quest": done_id}))  # cảnh cốt truyện gắn với "trả xong nhiệm vụ"
	return true


# ---------------------------------------------------------------- lưu / tải
func to_dict() -> Dictionary:
	return {
		"name": player_name, "class": class_id, "level": level, "exp": xp, "gold": gold, "gems": gems,
		"hp": hp, "mp": mp, "inventory": inventory, "storage": storage, "equipment": equipment, "quests": quests,
		"map": map_id, "pos": [pos.x, pos.y], "play_time": play_time,
		"boss_respawn": boss_respawn, "roaming": roaming, "npc_gone": npc_gone,
		"elite_kills": elite_kills,
		"dungeon_days": dungeon_days, "dungeon_best": dungeon_best, "dungeon_clears": dungeon_clears, "death_seen": death_seen,
		"story_seen": story_seen,
		"bonds": bonds, "bond_day": bond_day, "scenes_seen": scenes_seen, "teleports": teleports, "allies": allies, "active_allies": active_allies,
		"pets": pets, "mounts": mounts, "active_pet": active_pet, "active_mount": active_mount,
		"attr_points": attr_points, "skill_points": skill_points, "attrs": attrs, "skill_levels": skill_levels,
		"learned_skills": learned_skills, "skill_bar": skill_bar, "auto": auto,
		"item_buffs": item_buffs, "hunger": hunger,
	}


static func from_dict(d: Dictionary) -> PlayerData:
	var p := PlayerData.new()
	p.player_name = str(d.get("name", "Hiệp sĩ"))
	p.class_id = str(d.get("class", "warrior"))
	p.level = int(d.get("level", 1))
	p.xp = int(d.get("exp", 0))
	p.gold = int(d.get("gold", 0))
	p.gems = maxi(0, int(d.get("gems", 0)))
	p.hp = int(d.get("hp", 1))
	p.mp = int(d.get("mp", 0))
	var size := int(DB.cfg("inventory_size", 150))
	p.inventory.resize(size)
	var inv: Array = d.get("inventory", [])
	for i in mini(size, inv.size()):
		var s: Variant = inv[i]
		if s != null and DB.items.has(str(s["id"])):
			# save cũ chưa có chỉ số ngẫu nhiên thì roll lần đầu ở đây (ItemGen.sanitize); cường hóa và lỗ khảm được dọn trong load_instance
			p.inventory[i] = ItemGen.load_instance(str(s["id"]), s)
	# Kho đồ (rương đồ): giữ nguyên số ô đã lưu (không cắt ô có đồ); vật phẩm không còn tồn tại thì bỏ
	var raw_storage: Variant = d.get("storage", {})
	if typeof(raw_storage) == TYPE_DICTIONARY:
		for sid in (raw_storage as Dictionary).keys():
			var raw_arr: Variant = raw_storage[sid]
			if typeof(raw_arr) != TYPE_ARRAY:
				continue
			var arr: Array = []
			arr.resize(mini((raw_arr as Array).size(), Storage.MAX_SLOTS))
			for i in arr.size():
				var s2: Variant = (raw_arr as Array)[i]
				if typeof(s2) == TYPE_DICTIONARY and DB.items.has(str((s2 as Dictionary).get("id", ""))):
					arr[i] = ItemGen.load_instance(str((s2 as Dictionary)["id"]), s2)
			p.storage[str(sid)] = arr
	# Nạp trang bị. Save cũ lưu id (chuỗi) thay vì instance, hoặc có ô "accessory" / vật phẩm đã đổi loại:
	# xếp lại theo loại vật phẩm; món nào không còn chỗ thì bỏ vào túi đồ.
	var eq: Dictionary = d.get("equipment", {})
	for key in eq.keys():
		var raw: Variant = eq[key]
		var id := ""
		var saved: Dictionary = {}
		if typeof(raw) == TYPE_DICTIONARY:
			id = str(raw.get("id", ""))
			saved = raw
		elif raw != null:
			id = str(raw)
		if id == "" or not DB.items.has(id):
			continue
		var equip_inst: Dictionary = ItemGen.load_instance(id, saved)
		equip_inst["count"] = 1
		var item_slot := str(DB.item(id).get("slot", ""))
		var targets: Array = ITEM_SLOT_TARGETS.get(item_slot, [])
		var slot := str(key)
		if not (slot in targets) or p.equipped_id(slot) != "":
			slot = p._target_slot(item_slot)
		if slot != "" and p.equipped_id(slot) == "":
			p.equipment[slot] = equip_inst
		else:
			p.add_instance(equip_inst)
	# Điểm cộng. Save cũ (chưa có điểm) được cấp bù theo số cấp đã lên.
	var ppl: Dictionary = DB.cfg("points_per_level", {})
	if d.has("attrs") or d.has("attr_points"):
		p.attr_points = maxi(0, int(d.get("attr_points", 0)))
		p.skill_points = maxi(0, int(d.get("skill_points", 0)))
		var raw_attrs: Dictionary = d.get("attrs", {})
		for key in p.attr_keys():
			p.attrs[str(key)] = maxi(0, int(raw_attrs.get(str(key), 0)))
		var raw_levels: Dictionary = d.get("skill_levels", {})
		for sk_id in raw_levels.keys():
			if DB.skills.has(str(sk_id)):
				p.skill_levels[str(sk_id)] = clampi(int(raw_levels[sk_id]), 1, p.skill_max_level(str(sk_id)))
	else:
		p.attr_points = (p.level - 1) * int(ppl.get("attr", 5))
		p.skill_points = (p.level - 1) * int(ppl.get("skill", 1))
	var raw_learned: Variant = d.get("learned_skills", [])
	if typeof(raw_learned) == TYPE_ARRAY:
		for sk_id in raw_learned:
			if DB.skills.has(str(sk_id)) and not p.learned_skills.has(str(sk_id)):
				p.learned_skills.append(str(sk_id))
	var raw_auto: Variant = d.get("auto", {})
	if raw_auto is Dictionary:
		p.auto = (raw_auto as Dictionary).duplicate(true)
	p.hunger = float(d.get("hunger", -1.0))
	var raw_buffs: Variant = d.get("item_buffs", {})
	if raw_buffs is Dictionary:
		for k in (raw_buffs as Dictionary).keys():
			var rb: Variant = (raw_buffs as Dictionary)[k]
			if rb is Dictionary and ItemEffects.KINDS.has(str(k)) and float((rb as Dictionary).get("time", 0.0)) > 0.0 and float((rb as Dictionary).get("amount", 0.0)) > 0.0:
				var rbd: Dictionary = rb
				p.item_buffs[str(k)] = {"amount": float(rbd.get("amount", 0.0)), "time": float(rbd.get("time", 0.0)),
						"total": float(rbd.get("total", rbd.get("time", 0.0))), "item": str(rbd.get("item", ""))}
	var raw_bar: Variant = d.get("skill_bar", [])
	if typeof(raw_bar) == TYPE_ARRAY:
		for sk_id in raw_bar:
			p.skill_bar.append(str(sk_id))
	p.quests = d.get("quests", {})
	p.map_id = str(d.get("map", "village"))
	var pp: Array = d.get("pos", [0, 0])
	p.pos = Vector2(float(pp[0]), float(pp[1]))
	p.play_time = float(d.get("play_time", 0.0))
	var br: Variant = d.get("boss_respawn", {})
	if typeof(br) == TYPE_DICTIONARY:
		p.boss_respawn = br
	var rm: Variant = d.get("roaming", {})
	if typeof(rm) == TYPE_DICTIONARY:
		p.roaming = rm
	var ng: Variant = d.get("npc_gone", {})
	if typeof(ng) == TYPE_DICTIONARY:
		p.npc_gone = ng
	var ek: Variant = d.get("elite_kills", {})
	if typeof(ek) == TYPE_DICTIONARY:
		for mid in ek.keys():
			var cnt := maxi(0, int(ek[mid]))
			if cnt > 0:
				p.elite_kills[str(mid)] = cnt
	var sdd: Variant = d.get("dungeon_days", {})
	if typeof(sdd) == TYPE_DICTIONARY:
		for did in sdd.keys():
			if typeof(sdd[did]) == TYPE_DICTIONARY:
				p.dungeon_days[str(did)] = {"day": str(sdd[did].get("day", "")), "runs": maxi(0, int(sdd[did].get("runs", 0)))}
	var sdb: Variant = d.get("dungeon_best", {})
	if typeof(sdb) == TYPE_DICTIONARY:
		for did in sdb.keys():
			p.dungeon_best[str(did)] = maxi(0, int(sdb[did]))
	var sdc: Variant = d.get("dungeon_clears", {})
	if typeof(sdc) == TYPE_DICTIONARY:
		for did in sdc.keys():
			p.dungeon_clears[str(did)] = maxi(0, int(sdc[did]))
	var sds: Variant = d.get("death_seen", {})
	if typeof(sds) == TYPE_DICTIONARY:
		for sid in sds.keys():
			p.death_seen[str(sid)] = maxi(0, int(sds[sid]))
	var sst: Variant = d.get("story_seen", {})
	if typeof(sst) == TYPE_DICTIONARY:
		for sid in sst.keys():
			if bool(sst[sid]):
				p.story_seen[str(sid)] = true
	var sb: Variant = d.get("bonds", {})
	if typeof(sb) == TYPE_DICTIONARY:
		for nid in sb.keys():
			var pts := clampi(int(sb[nid]), 0, Bonds.max_points())
			if pts > 0 and DB.npcs.has(str(nid)):
				p.bonds[str(nid)] = pts
	var sd: Variant = d.get("bond_day", {})
	if typeof(sd) == TYPE_DICTIONARY:
		for nid in sd.keys():
			if typeof(sd[nid]) == TYPE_DICTIONARY:
				p.bond_day[str(nid)] = {"day": str(sd[nid].get("day", "")), "talked": bool(sd[nid].get("talked", false)), "gifts": maxi(0, int(sd[nid].get("gifts", 0)))}
	var ss: Variant = d.get("scenes_seen", [])
	if typeof(ss) == TYPE_ARRAY:
		for sid in ss:
			if not (str(sid) in p.scenes_seen):
				p.scenes_seen.append(str(sid))
	var stp: Variant = d.get("teleports", [])
	if typeof(stp) == TYPE_ARRAY:
		for mid in stp:
			if DB.maps.has(str(mid)) and not (str(mid) in p.teleports):
				p.teleports.append(str(mid))
	var sa: Variant = d.get("allies", [])
	if typeof(sa) == TYPE_ARRAY:
		for nid in sa:
			if Bonds.can_recruit(str(nid)) and not (str(nid) in p.allies):
				p.allies.append(str(nid))
	var saa: Variant = d.get("active_allies", [])
	if typeof(saa) == TYPE_ARRAY:
		for nid in saa:
			if str(nid) in p.allies and not (str(nid) in p.active_allies) and p.active_allies.size() < Bonds.max_active_allies():
				p.active_allies.append(str(nid))
	var saved_pets: Variant = d.get("pets", {})
	if typeof(saved_pets) == TYPE_DICTIONARY:
		for pid in saved_pets.keys():
			if DB.pets.has(str(pid)) and typeof(saved_pets[pid]) == TYPE_DICTIONARY:
				var lv := clampi(int(saved_pets[pid].get("level", 1)), 1, Companions.max_level())
				p.pets[str(pid)] = {"level": lv, "exp": maxi(0, int(saved_pets[pid].get("exp", 0)))}
	var saved_mounts: Variant = d.get("mounts", [])
	if typeof(saved_mounts) == TYPE_ARRAY:
		for mid in saved_mounts:
			if DB.mounts.has(str(mid)) and not (str(mid) in p.mounts):
				p.mounts.append(str(mid))
	p.active_pet = str(d.get("active_pet", "")) if p.pets.has(str(d.get("active_pet", ""))) else ""
	p._last_pet = p.active_pet
	p.active_mount = str(d.get("active_mount", "")) if (str(d.get("active_mount", "")) in p.mounts) else ""
	if p.active_mount == "" and not p.mounts.is_empty():
		p.active_mount = str(p.mounts[0])
	p.invalidate_stats()
	p.hp = clampi(p.hp, 1, p.max_hp())
	p.mp = clampi(p.mp, 0, p.max_mp())
	return p
