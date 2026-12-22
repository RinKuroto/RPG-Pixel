class_name SkillLearn
extends RefCounted
## Kỹ năng chỉ học được qua sách kỹ năng hoặc NPC dạy (không tự mở khoá khi lên cấp).
##
## Khối "learn" trong data/skills.json (CÓ khối này = kỹ năng học được; không có = tự mở khoá ở "unlock_level" như thường):
##   "npcs":  ["id npc", ...]               NPC dạy kỹ năng này: hội thoại của họ có mục "Học kỹ năng"
##   "gold":  N, "gems": N                  học phí khi học từ NPC (học bằng sách thì miễn phí)
##   "items": [{"id": "...", "count": N}]   nguyên liệu bị trừ khi học từ NPC
##   "level": N                             cấp nhân vật tối thiểu để học (mặc định = "unlock_level" của kỹ năng)
## Khối "classes": ["warrior", ...] của kỹ năng: lớp nào học được (rỗng / không có = mọi lớp). Kỹ năng tự mở khoá thì
## lớp được xác định bởi danh sách "skills" của lớp trong classes.json, không dùng "classes".
##
## Sách kỹ năng: vật phẩm loại "skillbook" với {"skillbook": {"skill": "id kỹ năng"}}. Bấm Dùng thì học kỹ năng, sách mất đi.
## Kỹ năng đã học nằm trong PlayerData.learned_skills (lưu trong save) và được thêm vào PlayerData.class_skills().


static func _dict(v: Variant) -> Dictionary:
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func _arr(v: Variant) -> Array:
	return v if typeof(v) == TYPE_ARRAY else []


## Kỹ năng này chỉ học được qua sách / NPC?
static func learn_only(skill_id: String) -> bool:
	return typeof(DB.skills.get(skill_id, {}).get("learn", null)) == TYPE_DICTIONARY


static func block(skill_id: String) -> Dictionary:
	return _dict(DB.skills.get(skill_id, {}).get("learn", null))


## Lớp class_id học được kỹ năng này không (khối "classes" rỗng = mọi lớp)?
static func class_allowed(skill_id: String, class_id: String) -> bool:
	var list: Array = _arr(DB.skills.get(skill_id, {}).get("classes", []))
	return list.is_empty() or list.has(class_id)


## Cấp nhân vật tối thiểu để học.
static func min_level(skill_id: String) -> int:
	var sk: Dictionary = DB.skills.get(skill_id, {})
	return int(block(skill_id).get("level", sk.get("unlock_level", 1)))


## id các NPC dạy kỹ năng này.
static func trainers(skill_id: String) -> Array:
	var out: Array = []
	for n in _arr(block(skill_id).get("npcs", [])):
		out.append(str(n))
	return out


## Các kỹ năng NPC này dạy, xếp theo cấp rồi theo tên.
static func taught_by(npc_id: String) -> Array:
	var out: Array = []
	for sid in DB.skills.keys():
		var key := str(sid)
		if learn_only(key) and trainers(key).has(npc_id):
			out.append(key)
	out.sort_custom(func(a: Variant, b: Variant) -> bool:
		var la := min_level(str(a))
		var lb := min_level(str(b))
		if la != lb:
			return la < lb
		return str(DB.skills[str(a)].get("name", "")) < str(DB.skills[str(b)].get("name", "")))
	return out


## id các vật phẩm sách kỹ năng dạy kỹ năng này.
static func books(skill_id: String) -> Array:
	var out: Array = []
	for iid in DB.items.keys():
		if book_skill(str(iid)) == skill_id:
			out.append(str(iid))
	return out


## Kỹ năng mà vật phẩm sách này dạy ("" nếu không phải sách kỹ năng).
static func book_skill(item_id: String) -> String:
	var d: Dictionary = DB.item(item_id)
	if str(d.get("type", "")) != "skillbook":
		return ""
	return str(_dict(d.get("skillbook", null)).get("skill", ""))


## Nguyên liệu học phí: [{"id": ..., "count": N}, ...] (bỏ dòng sai).
static func cost_items(skill_id: String) -> Array:
	var out: Array = []
	for it in _arr(block(skill_id).get("items", [])):
		var d := _dict(it)
		if str(d.get("id", "")) != "" and int(d.get("count", 1)) > 0:
			out.append({"id": str(d["id"]), "count": int(d.get("count", 1))})
	return out


## Học phí dạng chữ ("500 vàng, 2 Gem, Nấm x3"); "Miễn phí" nếu không tốn gì.
static func cost_text(skill_id: String) -> String:
	var c := block(skill_id)
	var parts: Array = []
	if int(c.get("gold", 0)) > 0:
		parts.append("%d vàng" % int(c["gold"]))
	if int(c.get("gems", 0)) > 0:
		parts.append("%d Gem" % int(c["gems"]))
	for it in cost_items(skill_id):
		parts.append("%s x%d" % [DB.item_name(str(it["id"])), int(it["count"])])
	return ", ".join(parts) if not parts.is_empty() else "Miễn phí"
