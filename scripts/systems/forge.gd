class_name Forge
extends RefCounted
## Luật cường hóa trang bị (Thợ rèn) và đục lỗ / khảm đá (Pháp sư). Toàn bộ số liệu đọc từ data/forge.json.
## Mọi hàm làm việc trực tiếp trên một instance trang bị (Dictionary, xem ItemGen) nên dùng được cho cả món
## đang mặc lẫn món trong túi. Các hàm hành động trả về {"ok", "success", ...}; "ok" = false nghĩa là không đủ điều kiện
## (không tốn gì), "success" cho biết lần thử có thành công không. Tham số roll (0..100) chỉ dùng để kiểm thử.

const GEM_COLOR := Color(0.45, 0.9, 1.0)


# ------------------------------------------------------------------ đọc số liệu
static func _enh() -> Dictionary:
	return DB.forge.get("enhance", {})


static func _sock() -> Dictionary:
	return DB.forge.get("socket", {})


static func _at(arr: Variant, i: int, fallback: float = 0.0) -> float:
	if typeof(arr) != TYPE_ARRAY or (arr as Array).is_empty():
		return fallback
	return float((arr as Array)[clampi(i, 0, (arr as Array).size() - 1)])


static func max_plus() -> int:
	return int(_enh().get("max_level", 10))


static func bonus_per_level() -> float:
	return float(_enh().get("bonus_per_level", 0.1))


static func max_sockets() -> int:
	return int(_sock().get("max_sockets", 5))


static func clover_def(clover_id: String) -> Dictionary:
	return _enh().get("clovers", {}).get(clover_id, {})


## Mọi loại cỏ có thể dùng khi cường hóa (id vật phẩm), theo thứ tự trong forge.json.
static func clover_ids() -> Array:
	return _enh().get("clovers", {}).keys()


# ------------------------------------------------------------------ đá khảm
## Đá khảm (vật phẩm có trường "stone" hợp lệ)?
static func is_stone(item_id: String) -> bool:
	var st: Variant = DB.item(item_id).get("stone")
	if typeof(st) != TYPE_DICTIONARY:
		return false
	var kind := str(st.get("kind", ""))
	var lvl := int(st.get("level", 0))
	return _sock().get("stones", {}).has(kind) and lvl >= 1 and lvl <= 5


static func stone_kind(item_id: String) -> String:
	return str(DB.item(item_id).get("stone", {}).get("kind", ""))


static func stone_level(item_id: String) -> int:
	return int(DB.item(item_id).get("stone", {}).get("level", 0))


static func stone_def(item_id: String) -> Dictionary:
	return _sock().get("stones", {}).get(stone_kind(item_id), {})


## Chỉ số một viên đá đem lại: {khoá chỉ số: giá trị}. Rỗng nếu không phải đá hợp lệ.
static func stone_stats(item_id: String) -> Dictionary:
	if not is_stone(item_id):
		return {}
	var idx := stone_level(item_id) - 1
	var out: Dictionary = {}
	var per: Dictionary = stone_def(item_id).get("stats", {})
	for k in per.keys():
		out[str(k)] = _at(per[k], idx)
	return out


static func stone_color(item_id: String) -> Color:
	return Color.html(str(stone_def(item_id).get("color", "#ffffff")))


## "Lục bảo cấp 3: HP +3%, Giảm sát thương +1.2%" — dùng cho tooltip.
static func stone_text(item_id: String) -> String:
	var parts: PackedStringArray = []
	var st := stone_stats(item_id)
	for k in st.keys():
		var d := ItemGen.stat_def(str(k))
		parts.append("%s +%s%s" % [str(d.get("name", k)), ItemGen.fmt_value(str(k), float(st[k])), str(d.get("unit", ""))])
	return ", ".join(parts)


## Trả về "" nếu viên đá khảm được vào món này, ngược lại là lý do.
static func stone_fits(stone_id: String, inst: Dictionary) -> String:
	if not is_stone(stone_id):
		return "Không phải đá khảm"
	var allowed: Array = stone_def(stone_id).get("slots", [])
	if allowed.is_empty():
		return ""
	var item_slot := str(DB.item(str(inst.get("id", ""))).get("slot", ""))
	if item_slot in allowed:
		return ""
	var names: PackedStringArray = []
	for s in allowed:
		names.append(PlayerData.slot_type_name(str(s)))
	return "Chỉ khảm được vào: " + ", ".join(names)


## Chọn ngẫu nhiên một viên đá theo trọng số cấp ({"1": 50, "2": 35, ...}) và loại đá đều nhau. Trả về id vật phẩm.
static func random_stone(levels: Dictionary) -> String:
	var kinds: Array = _sock().get("stones", {}).keys()
	if kinds.is_empty() or levels.is_empty():
		return ""
	var total := 0.0
	for k in levels.keys():
		total += maxf(0.0, float(levels[k]))
	if total <= 0.0:
		return ""
	var r := randf() * total
	var lvl := int(levels.keys()[0])
	for k in levels.keys():
		r -= maxf(0.0, float(levels[k]))
		if r <= 0.0:
			lvl = int(k)
			break
	var kind := str(kinds[randi() % kinds.size()])
	return "stone_%s_%d" % [kind, lvl]


# ------------------------------------------------------------------ cường hóa
static func can_enhance(inst: Dictionary) -> bool:
	return not inst.is_empty() and ItemGen.is_equip(str(inst.get("id", ""))) and not ItemGen.is_cosmetic(str(inst.get("id", "")))


## Tỉ lệ thành công (%) của lần nâng kế tiếp, đã cộng may mắn từ cỏ (cộng thẳng vào %, tối đa 100).
static func enhance_rate(inst: Dictionary, clover_id: String = "") -> float:
	var base := _at(_enh().get("rates", []), ItemGen.plus_of(inst), 1.0)
	var luck := float(clover_def(clover_id).get("luck", 0.0)) if clover_id != "" else 0.0
	return clampf(base + luck, 0.0, 100.0)


## Chi phí lần nâng kế tiếp: {"shard", "stone", "gold"}.
static func enhance_cost(inst: Dictionary) -> Dictionary:
	var costs: Array = _enh().get("costs", [])
	var i := clampi(ItemGen.plus_of(inst), 0, maxi(0, costs.size() - 1))
	var c: Dictionary = costs[i] if i < costs.size() else {}
	return {"shard": int(c.get("shard", 0)), "stone": int(c.get("stone", 0)), "gold": int(c.get("gold", 0))}


## Nếu hụt lần nâng này thì có bị rớt 1 cấp không (từ cấp "downgrade_from_level" trở đi, trừ khi dùng cỏ bảo hộ).
static func will_downgrade(inst: Dictionary, clover_id: String = "") -> bool:
	if ItemGen.plus_of(inst) < int(_enh().get("downgrade_from_level", 4)):
		return false
	var protect := clover_id != "" and bool(clover_def(clover_id).get("protect", false))
	return not protect


## "" nếu nâng được, ngược lại là lý do (thiếu nguyên liệu, đã tối đa...).
static func enhance_blocker(pd: PlayerData, inst: Dictionary, clover_id: String = "") -> String:
	if not can_enhance(inst):
		return "Chọn một món trang bị"
	if ItemGen.plus_of(inst) >= max_plus():
		return "Đã đạt cấp cường hóa tối đa"
	var c := enhance_cost(inst)
	if pd.count_item(str(_enh().get("shard_item", ""))) < int(c["shard"]):
		return "Thiếu %s" % DB.item_name(str(_enh().get("shard_item", "")))
	if pd.count_item(str(_enh().get("stone_item", ""))) < int(c["stone"]):
		return "Thiếu %s" % DB.item_name(str(_enh().get("stone_item", "")))
	if pd.gold < int(c["gold"]):
		return "Không đủ vàng"
	if clover_id != "" and pd.count_item(clover_id) < 1:
		return "Hết %s" % DB.item_name(clover_id)
	return ""


## Thử cường hóa một lần: tiêu nguyên liệu, tung xúc xắc, tăng cấp hoặc (hụt từ cấp 4 không có cỏ 4 lá) rớt 1 cấp.
static func enhance(pd: PlayerData, inst: Dictionary, clover_id: String = "", roll: float = -1.0) -> Dictionary:
	var why := enhance_blocker(pd, inst, clover_id)
	if why != "":
		return {"ok": false, "success": false, "text": why}
	var c := enhance_cost(inst)
	var rate := enhance_rate(inst, clover_id)
	var guarded := clover_id != "" and bool(clover_def(clover_id).get("protect", false))
	var downgrade := will_downgrade(inst, clover_id)
	pd.remove_item(str(_enh().get("shard_item", "")), int(c["shard"]))
	pd.remove_item(str(_enh().get("stone_item", "")), int(c["stone"]))
	pd.spend_gold(int(c["gold"]))
	if clover_id != "":
		pd.remove_item(clover_id, 1)
	var before := ItemGen.plus_of(inst)
	var r := roll if roll >= 0.0 else randf() * 100.0
	var success := r < rate
	var after := before
	var text := ""
	if success:
		after = before + 1
		text = "Cường hóa thành công! +%d %s" % [after, DB.item_name(str(inst.get("id", "")))]
	elif downgrade:
		after = maxi(0, before - 1)
		text = "Cường hóa thất bại, rớt xuống +%d" % after
	elif guarded and before >= int(_enh().get("downgrade_from_level", 4)):
		text = "Cường hóa thất bại, nhưng cỏ 4 lá giữ nguyên cấp +%d" % before
	else:
		text = "Cường hóa thất bại, giữ nguyên +%d" % before
	if after > 0:
		inst["plus"] = after
	else:
		inst.erase("plus")
	var bones := Wings.bone_drop(pd)  # mỗi lần cường hóa (thành công hay hụt) có cơ hội nhận Xương cánh
	if bones > 0:
		text += "  Nhận được %s x%d." % [DB.item_name(Wings.bone_item()), bones]
	_refresh(pd)
	return {"ok": true, "success": success, "before": before, "after": after, "rate": rate, "bones": bones, "text": text}


# ------------------------------------------------------------------ đục lỗ
static func can_drill(inst: Dictionary) -> bool:
	return can_enhance(inst)


## Tỉ lệ đục thành công (%) cho lỗ kế tiếp.
static func drill_rate(inst: Dictionary) -> float:
	return clampf(_at(_sock().get("rates", []), ItemGen.sockets_of(inst).size(), 0.1), 0.0, 100.0)


## Chi phí đục lỗ kế tiếp: {"drill", "gold", "gems"}.
static func drill_cost(inst: Dictionary) -> Dictionary:
	var costs: Array = _sock().get("costs", [])
	var i := clampi(ItemGen.sockets_of(inst).size(), 0, maxi(0, costs.size() - 1))
	var c: Dictionary = costs[i] if i < costs.size() else {}
	return {"drill": int(c.get("drill", 1)), "gold": int(c.get("gold", 0)), "gems": int(c.get("gems", 0))}


static func drill_blocker(pd: PlayerData, inst: Dictionary) -> String:
	if not can_drill(inst):
		return "Chọn một món trang bị"
	if ItemGen.sockets_of(inst).size() >= max_sockets():
		return "Đã đủ %d lỗ" % max_sockets()
	var c := drill_cost(inst)
	var drill_id := str(_sock().get("drill_item", ""))
	if pd.count_item(drill_id) < int(c["drill"]):
		return "Thiếu %s" % DB.item_name(drill_id)
	if pd.gold < int(c["gold"]):
		return "Không đủ vàng"
	if pd.gems < int(c["gems"]):
		return "Không đủ Gem"
	return ""


## Thử đục một lỗ: tiêu Đục huyền bí + vàng + Gem; hụt thì mất nguyên liệu, món đồ giữ nguyên.
static func drill(pd: PlayerData, inst: Dictionary, roll: float = -1.0) -> Dictionary:
	var why := drill_blocker(pd, inst)
	if why != "":
		return {"ok": false, "success": false, "text": why}
	var c := drill_cost(inst)
	var rate := drill_rate(inst)
	pd.remove_item(str(_sock().get("drill_item", "")), int(c["drill"]))
	pd.spend_gold(int(c["gold"]))
	pd.spend_gems(int(c["gems"]))
	var r := roll if roll >= 0.0 else randf() * 100.0
	var success := r < rate
	var text := "Đục lỗ thất bại, nguyên liệu đã mất"
	if success:
		var holes: Array = ItemGen.sockets_of(inst).duplicate()
		holes.append("")
		inst["sockets"] = holes
		text = "Đục lỗ thành công! Giờ có %d lỗ" % holes.size()
	_refresh(pd)
	return {"ok": true, "success": success, "rate": rate, "text": text}


# ------------------------------------------------------------------ khảm đá
## "" nếu khảm được viên đá này vào lỗ thứ hole (bắt đầu từ 0), ngược lại là lý do.
static func socket_blocker(pd: PlayerData, inst: Dictionary, hole: int, stone_id: String) -> String:
	if not can_drill(inst):
		return "Chọn một món trang bị"
	if hole < 0 or hole >= ItemGen.sockets_of(inst).size():
		return "Chọn một lỗ"
	if pd.count_item(stone_id) < 1:
		return "Không có viên đá này"
	return stone_fits(stone_id, inst)


## Khảm đá vào lỗ (luôn thành công). Nếu lỗ đang có đá thì viên cũ bị phá huỷ. Trả về {"ok", "replaced"}.
static func socket_stone(pd: PlayerData, inst: Dictionary, hole: int, stone_id: String) -> Dictionary:
	var why := socket_blocker(pd, inst, hole, stone_id)
	if why != "":
		return {"ok": false, "text": why}
	var holes: Array = ItemGen.sockets_of(inst).duplicate()
	var old := str(holes[hole])
	pd.remove_item(stone_id, 1)
	holes[hole] = stone_id
	inst["sockets"] = holes
	_refresh(pd)
	return {"ok": true, "replaced": old, "text": "Đã khảm %s" % DB.item_name(stone_id)}


## Cập nhật lại chỉ số sau khi đổi một món (đang mặc hoặc trong túi) và báo cho giao diện.
static func _refresh(pd: PlayerData) -> void:
	pd.invalidate_stats()
	pd.hp = mini(pd.hp, pd.max_hp())
	pd.mp = mini(pd.mp, pd.max_mp())
	pd.inventory_changed.emit()
	pd.stats_changed.emit()
