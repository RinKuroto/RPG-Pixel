class_name Wings
extends RefCounted
## Cánh: ô trang bị "wings", 6 loại (mỗi loại cộng đúng 1 chỉ số chính), chế tạo và cường hóa bằng lông + xương cánh.
## Toàn bộ số liệu đọc từ data/wings.json (xem _doc ở đầu file đó). Cánh là một instance trang bị như mọi món khác
## ({"id", "count", "lines": [], "wing_lv"?: cấp cánh}); cấp cánh nằm trong "wing_lv" (thiếu = 0) và được lưu cùng món đồ.
## Hàm hành động trả về {"ok", ...}: "ok" = false nghĩa là không đủ điều kiện (không tốn gì).
## Chi phí là Dictionary khoá "blue" / "yellow" / "purple" / "orange" (lông), "bone" (xương cánh), "gold" (vàng) -> số lượng.

const COST_KEYS := ["blue", "yellow", "purple", "orange", "bone", "gold"]


static func _cfg() -> Dictionary:
	return DB.wings


static func _enh() -> Dictionary:
	return DB.wings.get("enhance", {})


static func slot() -> String:
	return str(_cfg().get("slot", "wings"))


# ------------------------------------------------------------------ loại cánh
## Id các loại cánh theo thứ tự trong wings.json.
static func type_ids() -> Array:
	return _cfg().get("types", {}).keys()


static func type_def(type_id: String) -> Dictionary:
	return _cfg().get("types", {}).get(type_id, {})


static func type_name(type_id: String) -> String:
	return str(type_def(type_id).get("name", type_id))


static func type_color(type_id: String) -> Color:
	return Color.html(str(type_def(type_id).get("color", "#cccccc")))


## Id vật phẩm cánh của một loại.
static func item_of(type_id: String) -> String:
	return str(type_def(type_id).get("item", ""))


## Vật phẩm này là Cánh (trang bị có trường "wing" trỏ tới một loại hợp lệ)?
static func is_wing(item_id: String) -> bool:
	var d: Dictionary = DB.item(item_id)
	if str(d.get("type", "")) != "equip":
		return false
	return not type_def(str(d.get("wing", ""))).is_empty()


static func type_of(item_id: String) -> String:
	return str(DB.item(item_id).get("wing", ""))


static func stat_key(type_id: String) -> String:
	return str(type_def(type_id).get("stat", ""))


# ------------------------------------------------------------------ cấp cánh + chỉ số
static func max_level() -> int:
	return maxi(1, int(_enh().get("max_level", 10)))


static func level_of(inst: Dictionary) -> int:
	return clampi(int(inst.get("wing_lv", 0)), 0, max_level())


## Chỉ số của một loại cánh ở cấp lv = base + per_level x lv.
static func stat_value(type_id: String, lv: int) -> float:
	var t := type_def(type_id)
	return float(t.get("base", 0.0)) + float(t.get("per_level", 0.0)) * float(lv)


## Chỉ số một chiếc cánh đem lại: {khoá chỉ số: giá trị}. Rỗng nếu không phải cánh.
static func stats(inst: Dictionary) -> Dictionary:
	var id := str(inst.get("id", ""))
	if not is_wing(id):
		return {}
	var t := type_of(id)
	var k := stat_key(t)
	if k == "":
		return {}
	return {k: stat_value(t, level_of(inst))}


## "Sức mạnh +18" hoặc "Chí mạng +3.2%".
static func stat_text(key: String, value: float) -> String:
	var d := ItemGen.stat_def(key)
	return "%s +%s%s" % [str(d.get("name", key)), ItemGen.fmt_value(key, value), str(d.get("unit", ""))]


## Tên chỉ số của một loại cánh ("Sức mạnh").
static func stat_name(type_id: String) -> String:
	var k := stat_key(type_id)
	return str(ItemGen.stat_def(k).get("name", k))


# ------------------------------------------------------------------ nguyên liệu
static func feather_item(color: String) -> String:
	return str(_cfg().get("feathers", {}).get(color, ""))


static func bone_item() -> String:
	return str(_cfg().get("bone_item", ""))


## Id vật phẩm ứng với một khoá chi phí ("blue" -> lông xanh, "bone" -> xương cánh); "" với vàng.
static func cost_item(key: String) -> String:
	if key == "bone":
		return bone_item()
	return feather_item(key)


static func cost_name(key: String) -> String:
	if key == "gold":
		return "Vàng"
	return DB.item_name(cost_item(key))


static func cost_color(key: String) -> Color:
	if key == "gold":
		return UIKit.COL_GOLD
	return Color.html(str(DB.item(cost_item(key)).get("color", "#ffffff")))


static func _norm_cost(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k in COST_KEYS:
		var n := maxi(0, int((raw as Dictionary).get(k, 0)))
		if n > 0:
			out[k] = n
	return out


## Chi phí chế tạo một loại cánh (loại có khối "craft" riêng trong wings.json thì dùng khối đó).
static func craft_cost(type_id: String = "") -> Dictionary:
	var own: Variant = type_def(type_id).get("craft")
	return _norm_cost(own if typeof(own) == TYPE_DICTIONARY else _cfg().get("craft", {}))


## Chi phí nâng cánh này lên cấp kế tiếp.
static func step_cost(inst: Dictionary) -> Dictionary:
	var steps: Array = _enh().get("steps", [])
	if steps.is_empty():
		return {}
	return _norm_cost(steps[clampi(level_of(inst), 0, steps.size() - 1)])


## Tỉ lệ thành công (%) của lần nâng kế tiếp.
static func enhance_rate(inst: Dictionary) -> float:
	var rates: Array = _enh().get("rates", [])
	if rates.is_empty():
		return 100.0
	return clampf(float(rates[clampi(level_of(inst), 0, rates.size() - 1)]), 0.0, 100.0)


## "" nếu đủ nguyên liệu, ngược lại là lý do thiếu.
static func cost_blocker(pd: PlayerData, cost: Dictionary) -> String:
	for k in COST_KEYS:
		var n := int(cost.get(k, 0))
		if n <= 0:
			continue
		if k == "gold":
			if pd.gold < n:
				return "Không đủ vàng"
		elif pd.count_item(cost_item(k)) < n:
			return "Thiếu %s" % cost_name(k)
	return ""


static func _pay(pd: PlayerData, cost: Dictionary) -> void:
	for k in COST_KEYS:
		var n := int(cost.get(k, 0))
		if n <= 0:
			continue
		if k == "gold":
			pd.spend_gold(n)
		else:
			pd.remove_item(cost_item(k), n)


# ------------------------------------------------------------------ chế tạo
static func craft_blocker(pd: PlayerData, type_id: String) -> String:
	if type_def(type_id).is_empty():
		return "Chọn một loại cánh"
	if not DB.items.has(item_of(type_id)):
		return "Thiếu vật phẩm cánh trong dữ liệu"
	var why := cost_blocker(pd, craft_cost(type_id))
	if why != "":
		return why
	if pd.free_slots() <= 0:
		return "Túi đồ đã đầy"
	return ""


## Chế tạo một chiếc cánh cấp 0 vào túi đồ: tốn lông, xương và vàng theo craft_cost.
static func craft(pd: PlayerData, type_id: String) -> Dictionary:
	var why := craft_blocker(pd, type_id)
	if why != "":
		return {"ok": false, "text": why}
	_pay(pd, craft_cost(type_id))
	var item_id := item_of(type_id)
	pd.add_item(item_id, 1)  # đã kiểm tra còn ô trống
	_refresh(pd)
	return {"ok": true, "item": item_id, "text": "Chế tạo thành công %s! Cánh đã nằm trong túi đồ." % DB.item_name(item_id)}


# ------------------------------------------------------------------ cường hóa cánh
static func enhance_blocker(pd: PlayerData, inst: Dictionary) -> String:
	if inst.is_empty() or not is_wing(str(inst.get("id", ""))):
		return "Chọn một chiếc cánh"
	if level_of(inst) >= max_level():
		return "Cánh đã đạt cấp tối đa"
	return cost_blocker(pd, step_cost(inst))


## Nâng cánh lên 1 cấp. Hụt (khi tỉ lệ dưới 100%) thì mất nguyên liệu nhưng cánh không rớt cấp. roll (0..100) chỉ để kiểm thử.
static func enhance(pd: PlayerData, inst: Dictionary, roll: float = -1.0) -> Dictionary:
	var why := enhance_blocker(pd, inst)
	if why != "":
		return {"ok": false, "success": false, "text": why}
	var cost := step_cost(inst)
	var rate := enhance_rate(inst)
	var before := level_of(inst)
	_pay(pd, cost)
	var r := roll if roll >= 0.0 else randf() * 100.0
	var success := r < rate
	var text := "Cường hóa hụt, nguyên liệu đã mất. Cánh vẫn ở cấp %d." % before
	if success:
		inst["wing_lv"] = before + 1
		text = "Cường hóa thành công! %s lên cấp %d." % [DB.item_name(str(inst.get("id", ""))), before + 1]
	_refresh(pd)
	return {"ok": true, "success": success, "before": before, "after": before + (1 if success else 0), "rate": rate, "text": text}


# ------------------------------------------------------------------ xương cánh
## Gọi mỗi lần cường hóa trang bị ở Thợ rèn: có "bone_chance" cơ hội nhận xương cánh. Trả về số xương nhận được (0 = không trúng).
## roll (0..1) chỉ để kiểm thử.
static func bone_drop(pd: PlayerData, roll: float = -1.0) -> int:
	var bid := bone_item()
	if bid == "" or not DB.items.has(bid):
		return 0
	var r := roll if roll >= 0.0 else randf()
	if r >= clampf(float(_cfg().get("bone_chance", 0.5)), 0.0, 1.0):
		return 0
	var cr: Variant = _cfg().get("bone_count", [1, 1])
	var n := 1
	if typeof(cr) == TYPE_ARRAY and (cr as Array).size() >= 2:
		n = maxi(1, randi_range(int(cr[0]), maxi(int(cr[0]), int(cr[1]))))
	var left := pd.add_item(bid, n)
	if left > 0:
		pd.message.emit("Túi đầy, mất %s x%d" % [DB.item_name(bid), left], Color(1, 0.6, 0.5))
	return n - left


# ------------------------------------------------------------------ hình dáng
## Bậc hình dáng theo cấp cánh (chỉ số trong "tiers" của wings.json): lông xanh -> vàng -> tím -> cam.
static func tier_index(lv: int) -> int:
	var tiers: Array = _cfg().get("tiers", [])
	var idx := 0
	for i in tiers.size():
		if lv >= int(tiers[i].get("from", 0)):
			idx = i
	return idx


## Màu viền / mút lông theo bậc (màu của loại lông tương ứng).
static func tier_color(lv: int) -> Color:
	var tiers: Array = _cfg().get("tiers", [])
	if tiers.is_empty():
		return Color.WHITE
	var feather := str(tiers[tier_index(lv)].get("feather", "blue"))
	return Color.html(str(DB.item(feather_item(feather)).get("color", "#ffffff")))


## Khoá cho Appearance.signature: đổi cánh hoặc đổi bậc thì dựng lại mô hình ngoại hình.
static func look_key(pd: PlayerData) -> String:
	var w := pd.equipped(slot())
	if w.is_empty() or not is_wing(str(w.get("id", ""))):
		return ""
	return "%s:%d" % [str(w.get("id", "")), tier_index(level_of(w))]


## Mô hình cánh đang mặc để vẽ ({} nếu không mặc): {"id", "type", "level", "tier", "main": màu loại, "edge": màu bậc,
## "image": Texture2D hoặc null (ảnh characters/wings/<id>.png nếu có), "scale"}.
static func look(pd: PlayerData) -> Dictionary:
	var w := pd.equipped(slot())
	var id := str(w.get("id", ""))
	if w.is_empty() or not is_wing(id):
		return {}
	var lv := level_of(w)
	return {
		"id": id, "type": type_of(id), "level": lv, "tier": tier_index(lv),
		"main": type_color(type_of(id)), "edge": tier_color(lv),
		"image": Assets.tex("characters/wings/%s" % id), "scale": float(_cfg().get("image_scale", 1.0)),
	}


## Cập nhật lại chỉ số sau khi đổi cánh (đang mặc hoặc trong túi) và báo cho giao diện.
static func _refresh(pd: PlayerData) -> void:
	pd.invalidate_stats()
	pd.hp = mini(pd.hp, pd.max_hp())
	pd.mp = mini(pd.mp, pd.max_mp())
	pd.inventory_changed.emit()
	pd.stats_changed.emit()
