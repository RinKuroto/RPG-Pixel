class_name Bonds
extends RefCounted
## Luật hảo hữu (điểm thân thiết) giữa người chơi và NPC.
## Dữ liệu: khối "bond" trong data/npcs.json của từng NPC (likes, dislikes, chat, levels, gift_lines, scenes, recruit)
## và giá trị chung ở config.json -> "bond". Điểm của người chơi lưu trong PlayerData.bonds.
##   - Trò chuyện (1 lần mỗi ngày thật) và tặng quà (tối đa gifts_per_day lần mỗi ngày) tăng điểm.
##   - Đủ điểm thì mở cảnh riêng (scenes) và khả năng mời đi cùng (recruit).
##   - Đồng hành (Ally) có cấp = cấp hảo hữu + 1, mạnh dần theo cấp.


static func cfg() -> Dictionary:
	var c: Variant = DB.cfg("bond", {})
	return c if typeof(c) == TYPE_DICTIONARY else {}


static func def_of(npc_id: String) -> Dictionary:
	var b: Variant = DB.npcs.get(npc_id, {}).get("bond", {})
	return b if typeof(b) == TYPE_DICTIONARY else {}


## NPC có tham gia hệ thống hảo hữu không (có khối "bond" không rỗng).
static func has_bond(npc_id: String) -> bool:
	return not def_of(npc_id).is_empty()


static func today() -> String:
	return Time.get_date_string_from_system()


static func max_points() -> int:
	return int(cfg().get("max_points", 250))


## Danh sách cấp hảo hữu của NPC: "levels" riêng nếu có, không thì của config. Mỗi phần tử {"at", "title", "greeting"?}.
static func levels(npc_id: String) -> Array:
	var own: Variant = def_of(npc_id).get("levels", [])
	if typeof(own) == TYPE_ARRAY and not (own as Array).is_empty():
		return own
	var common: Variant = cfg().get("levels", [])
	if typeof(common) == TYPE_ARRAY and not (common as Array).is_empty():
		return common
	return [{"at": 0, "title": "Người lạ"}]


## Chỉ số cấp (từ 0) ứng với số điểm.
static func level_index(npc_id: String, points: int) -> int:
	var lv := levels(npc_id)
	var idx := 0
	for i in lv.size():
		if points >= int((lv[i] as Dictionary).get("at", 0)):
			idx = i
	return idx


static func level_title(npc_id: String, idx: int) -> String:
	var lv := levels(npc_id)
	idx = clampi(idx, 0, lv.size() - 1)
	return str((lv[idx] as Dictionary).get("title", "Cấp %d" % (idx + 1)))


## Số điểm cần để lên cấp kế tiếp, -1 nếu đã tối đa.
static func next_at(npc_id: String, idx: int) -> int:
	var lv := levels(npc_id)
	if idx + 1 >= lv.size():
		return -1
	return int((lv[idx + 1] as Dictionary).get("at", 0))


## Lời chào theo cấp hảo hữu: "greeting" của cấp (nếu có) thay lời chào mặc định của NPC.
static func greeting_lines(npc_id: String, idx: int) -> Array:
	var lv := levels(npc_id)
	idx = clampi(idx, 0, lv.size() - 1)
	var g: Variant = (lv[idx] as Dictionary).get("greeting", [])
	if typeof(g) == TYPE_ARRAY and not (g as Array).is_empty():
		return g
	var base: Variant = DB.npcs.get(npc_id, {}).get("greeting", ["..."])
	return base if typeof(base) == TYPE_ARRAY else ["..."]


static func chat_lines(npc_id: String) -> Array:
	var own: Variant = def_of(npc_id).get("chat", [])
	if typeof(own) == TYPE_ARRAY and not (own as Array).is_empty():
		return own
	var common: Variant = cfg().get("chat", [])
	return common if typeof(common) == TYPE_ARRAY else []


## Quà có tặng được cho NPC này không: vật phẩm có "gift" > 0, hoặc nằm trong "likes" / "dislikes" của NPC.
static func is_giftable(npc_id: String, item_id: String) -> bool:
	if not DB.items.has(item_id):
		return false
	if int(DB.item(item_id).get("gift", 0)) > 0:
		return true
	var b := def_of(npc_id)
	return item_id in b.get("likes", []) or item_id in b.get("dislikes", [])


## "like" / "dislike" / "neutral" của NPC với món quà.
static func taste(npc_id: String, item_id: String) -> String:
	var b := def_of(npc_id)
	if item_id in b.get("dislikes", []):
		return "dislike"
	if item_id in b.get("likes", []):
		return "like"
	return "neutral"


## Điểm hảo hữu thay đổi khi tặng món item_id (âm nếu NPC không thích).
static func gift_value(npc_id: String, item_id: String) -> int:
	var base := int(DB.item(item_id).get("gift", 0))
	if base <= 0:
		base = int(cfg().get("default_gift", 3))
	match taste(npc_id, item_id):
		"like":
			return int(round(float(base) * float(cfg().get("like_mult", 2.0))))
		"dislike":
			return -int(round(float(base) * float(cfg().get("dislike_mult", 1.0))))
	return base


## Câu NPC đáp khi nhận quà. kind: like / neutral / dislike / full. Ưu tiên "gift_lines" riêng của NPC.
static func gift_reply(npc_id: String, kind: String) -> String:
	var own: Variant = def_of(npc_id).get("gift_lines", {})
	var lines: Variant = []
	if typeof(own) == TYPE_DICTIONARY:
		lines = (own as Dictionary).get(kind, [])
	if typeof(lines) != TYPE_ARRAY or (lines as Array).is_empty():
		var common: Variant = cfg().get("gift_lines", {})
		lines = (common as Dictionary).get(kind, []) if typeof(common) == TYPE_DICTIONARY else []
	if typeof(lines) != TYPE_ARRAY or (lines as Array).is_empty():
		return "..."
	return str((lines as Array)[randi() % (lines as Array).size()])


static func scenes(npc_id: String) -> Array:
	var s: Variant = def_of(npc_id).get("scenes", [])
	return s if typeof(s) == TYPE_ARRAY else []


## Cảnh đã mở chưa: đủ điểm "at" và (nếu có) đã hoàn thành nhiệm vụ "quest".
static func scene_unlocked(npc_id: String, scene: Dictionary, pd: PlayerData) -> bool:
	if pd.bond_points(npc_id) < int(scene.get("at", 0)):
		return false
	var q := str(scene.get("quest", ""))
	return q == "" or pd.quest_state(q) == "done"


## Có cảnh nào đã mở mà chưa xem không (NPC hiện trái tim trên đầu).
static func has_new_scene(npc_id: String, pd: PlayerData) -> bool:
	for raw in scenes(npc_id):
		var sc: Dictionary = raw
		if scene_unlocked(npc_id, sc, pd) and not pd.scene_seen(str(sc.get("id", ""))):
			return true
	return false


static func recruit_def(npc_id: String) -> Dictionary:
	var r: Variant = def_of(npc_id).get("recruit", {})
	return r if typeof(r) == TYPE_DICTIONARY else {}


static func can_recruit(npc_id: String) -> bool:
	return not recruit_def(npc_id).is_empty()


## Cấp đồng hành = chỉ số cấp hảo hữu + 1 (mở chiêu theo "unlock_level" như thú cưng).
static func ally_level(npc_id: String, pd: PlayerData) -> int:
	return level_index(npc_id, pd.bond_points(npc_id)) + 1


## Hệ số sức mạnh của đồng hành theo cấp.
static func ally_power(level: int) -> float:
	return 1.0 + float(cfg().get("ally_power_per_level", 0.15)) * float(maxi(0, level - 1))


static func max_active_allies() -> int:
	return maxi(1, int(cfg().get("max_active_allies", 2)))


## Mô tả thưởng của cảnh / nhiệm vụ để hiện trên giao diện.
static func reward_text(rw: Dictionary) -> String:
	var parts: Array = []
	if int(rw.get("exp", 0)) > 0:
		parts.append("%d kinh nghiệm" % int(rw["exp"]))
	if int(rw.get("gold", 0)) > 0:
		parts.append("%d vàng" % int(rw["gold"]))
	if int(rw.get("gems", 0)) > 0:
		parts.append("%d Gem" % int(rw["gems"]))
	if int(rw.get("bond", 0)) > 0:
		parts.append("+%d hảo hữu" % int(rw["bond"]))
	for it in rw.get("items", []):
		parts.append("%s x%d" % [DB.item_name(str(it["id"])), int(it["count"])])
	return ", ".join(parts)
