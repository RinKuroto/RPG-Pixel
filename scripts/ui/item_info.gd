class_name ItemInfo
extends RefCounted
## Dựng bảng thông tin vật phẩm: tooltip khi đưa trỏ chuột vào ô đồ, khung chi tiết trong túi đồ / trang bị / cửa hàng.
##
## Nhận vào một "instance" {"id", "count", "lines"?, "plus"?, "sockets"?}:
##   - có "lines": hiện đúng các chỉ số đã roll của món đó (kèm khoảng giá trị có thể roll, ví dụ "HP +25  (20~30)")
##   - không có "lines" (món trong cửa hàng, chưa roll): hiện khoảng chỉ số sẽ nhận được ("HP +20 ~ 30")
## opts (tuỳ chọn):
##   "equipped": true  món đang mặc (hiện nhãn "Đang mang", không so sánh)
##   "compare":  false tắt phần so sánh với món đang mang cùng ô
##   "price":    số    hiện "Giá mua" bằng vàng thay cho "Giá bán" (cửa hàng)
##   "gem_price": số    hiện "Giá mua" bằng Gem (cửa hàng bán vật phẩm bằng Gem)

const WIDTH := 256.0
const COL_DIM := Color(0.62, 0.68, 0.80)
const COL_GOOD := Color(0.5, 1.0, 0.6)
const COL_BAD := Color(1.0, 0.5, 0.45)
const TYPE_NAMES := {"consumable": "Vật phẩm tiêu hao", "material": "Nguyên liệu", "gift": "Quà tặng", "chest": "Rương báu", "skillbook": "Sách kỹ năng"}


## Tooltip hoàn chỉnh (có khung, viền theo màu phẩm chất). Trả về null nếu vật phẩm không tồn tại.
static func tooltip(inst: Dictionary, opts: Dictionary = {}) -> Control:
	var id := str(inst.get("id", ""))
	if DB.item(id).is_empty():
		return null
	var border := DB.quality_color_of(inst) if DB.quality_rank_of(inst) >= 0 else UIKit.COL_BORDER
	if Forge.is_stone(id):
		border = Forge.stone_color(id)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.box(Color(0.05, 0.07, 0.12, 0.97), border, 6, 2, 10))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(body(inst, opts))
	return panel


## Nội dung bảng (không có khung) để nhét vào panel khác.
static func body(inst: Dictionary, opts: Dictionary = {}) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var id := str(inst.get("id", ""))
	var d: Dictionary = DB.item(id)
	if d.is_empty():
		return box
	var pd := Game.pd
	var is_equip := str(d.get("type", "")) == "equip"
	var qcol := DB.quality_color_of(inst)
	var count := int(inst.get("count", 1))

	# --- tên + dòng phân loại
	var title := ItemGen.display_name(inst) if is_equip else DB.item_name(id)
	var is_stone := Forge.is_stone(id)
	if is_stone:
		qcol = Forge.stone_color(id)
	box.add_child(UIKit.label(title + (" x%d" % count if count > 1 else ""), 16, qcol, true))
	var sub: Array = []
	if is_equip:
		sub.append(PlayerData.slot_type_name(str(d.get("slot", ""))))
	elif is_stone:
		sub.append("Đá khảm cấp %d" % Forge.stone_level(id))
	else:
		var tn := str(TYPE_NAMES.get(str(d.get("type", "")), ""))
		if tn != "":
			sub.append(tn)
	var qn := DB.quality_name_of(inst)
	if qn != "":
		sub.append("Phẩm chất " + qn)
	var sub_row := HBoxContainer.new()
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub_label := UIKit.label("  |  ".join(sub), 12, COL_DIM)
	sub_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_row.add_child(sub_label)
	if bool(opts.get("equipped", false)):
		sub_row.add_child(UIKit.label("Đang mang", 12, COL_GOOD))
	box.add_child(sub_row)

	if is_equip:
		if pd != null:
			var req := int(d.get("req_level", 1))
			box.add_child(UIKit.label("Yêu cầu cấp %d" % req, 12, COL_DIM if pd.level >= req else COL_BAD))
		box.add_child(HSeparator.new())
		if Wings.is_wing(id):
			_add_wing(box, inst)
		elif ItemGen.is_cosmetic(id):
			box.add_child(UIKit.label("Chỉ thay đổi ngoại hình: thay toàn bộ mũ / áo / quần đang mặc. Không có chỉ số.", 12, COL_DIM, true))
		elif inst.has("lines"):
			_add_rolled_lines(box, id, inst, qcol)
			_add_sockets(box, inst)
		else:
			_add_preview_lines(box, id, qcol, str(inst.get("q", "")))
		if pd != null and inst.has("lines") and not Wings.is_wing(id) and not bool(opts.get("equipped", false)) and bool(opts.get("compare", true)):
			_add_compare(box, inst)
		var cls: Array = d.get("classes", [])
		if not cls.is_empty():
			var names: Array = []
			for c in cls:
				names.append(str(DB.classes.get(c, {}).get("name", c)))
			var ok := pd == null or (pd.class_id in cls)
			box.add_child(UIKit.label("Lớp: " + ", ".join(names), 12, COL_DIM if ok else COL_BAD))
		var gd := str(d.get("gender", ""))
		if gd != "":
			var gok := pd == null or Appearance.gender_of(pd.class_id) == gd
			box.add_child(UIKit.label("Giới tính: " + Appearance.gender_name(gd), 12, COL_DIM if gok else COL_BAD))

	if is_stone:
		box.add_child(UIKit.label(Forge.stone_text(id), 13, qcol, true))
		var allowed: Array = Forge.stone_def(id).get("slots", [])
		if not allowed.is_empty():
			var names: Array = []
			for s in allowed:
				names.append(PlayerData.slot_type_name(str(s)))
			box.add_child(UIKit.label("Chỉ khảm được vào: " + ", ".join(names), 12, COL_DIM, true))
		else:
			box.add_child(UIKit.label("Khảm được vào mọi trang bị có lỗ", 12, COL_DIM, true))
	var desc := str(d.get("desc", ""))
	if desc != "":
		var dl := UIKit.label(desc, 12, COL_DIM, true)
		dl.custom_minimum_size = Vector2(WIDTH, 0)
		box.add_child(dl)

	if str(d.get("type", "")) == "consumable":
		for ln in ItemEffects.lines(d):
			var lnd: Dictionary = ln
			var el := UIKit.label(str(lnd["text"]), 12, lnd["color"], true)
			el.custom_minimum_size = Vector2(WIDTH, 0)
			box.add_child(el)
	if str(d.get("type", "")) == "chest":
		var rr := Chests.rolls_range(id)
		var rtxt := "%d" % int(rr[0]) if int(rr[0]) == int(rr[1]) else "%d - %d" % [int(rr[0]), int(rr[1])]
		box.add_child(UIKit.label("Mở ra: nhận ngẫu nhiên %s phần thưởng (cần trống ít nhất %d ô túi)" % [rtxt, Chests.slots_needed(id)], 12, Color(1.0, 0.86, 0.5), true))
	if str(d.get("type", "")) == "skillbook":
		var bsk := SkillLearn.book_skill(id)
		var bdef: Dictionary = DB.skills.get(bsk, {})
		if bdef.is_empty():
			box.add_child(UIKit.label("(Sách trống: kỹ năng không tồn tại)", 12, COL_BAD, true))
		else:
			box.add_child(UIKit.label("Dùng để học: %s" % str(bdef.get("name", bsk)), 12, Color(0.6, 0.9, 1.0), true))
			var bcls: Array = []
			for cid in bdef.get("classes", []):
				bcls.append(str(DB.classes.get(str(cid), {}).get("name", cid)))
			if not bcls.is_empty():
				var cok := pd == null or SkillLearn.class_allowed(bsk, pd.class_id)
				box.add_child(UIKit.label("Lớp: " + ", ".join(bcls), 12, COL_DIM if cok else COL_BAD))
			var need_lv := SkillLearn.min_level(bsk)
			box.add_child(UIKit.label("Cấp yêu cầu: %d" % need_lv, 12, COL_DIM if pd == null or pd.level >= need_lv else COL_BAD))
			if pd != null and pd.learned_skills.has(bsk):
				box.add_child(UIKit.label("Bạn đã học kỹ năng này rồi", 12, COL_BAD))
	if int(d.get("gift", 0)) > 0:
		box.add_child(UIKit.label("Tặng cho NPC: +%d hảo hữu (nhiều hơn nếu họ thích)" % int(d["gift"]), 12, Color(1.0, 0.72, 0.86), true))
	if opts.has("gem_price"):
		box.add_child(UIKit.label("Giá mua: %d Gem" % int(opts["gem_price"]), 12, Forge.GEM_COLOR))
	elif opts.has("price"):
		box.add_child(UIKit.label("Giá mua: %d vàng" % int(opts["price"]), 12, UIKit.COL_GOLD))
	elif int(d.get("sell", 0)) > 0:
		box.add_child(UIKit.label("Giá bán: %d vàng" % int(d.get("sell", 0)), 12, UIKit.COL_GOLD))
	return box


## Một dòng ngắn cho danh sách cửa hàng: "[Quần] HP +25 | Cấp 5" (đã roll) hoặc "[Quần] HP +20 ~ 30 | Cấp 5" (chưa roll).
static func short_text(inst: Dictionary) -> String:
	var id := str(inst.get("id", ""))
	var d: Dictionary = DB.item(id)
	if str(d.get("type", "")) != "equip":
		return str(d.get("desc", ""))
	var parts: Array = []
	if Wings.is_wing(id):
		var wt := Wings.type_of(id)
		return "[Cánh] %s | Cấp cánh %d / %d" % [Wings.stat_text(Wings.stat_key(wt), Wings.stat_value(wt, Wings.level_of(inst))), Wings.level_of(inst), Wings.max_level()]
	if inst.has("lines"):
		for line in inst["lines"]:
			if bool(line.get("main", false)):
				parts.append(ItemGen.line_text_inst(inst, line))
	else:
		for m in ItemGen.preview(id, str(inst.get("q", "")))["main"]:
			parts.append(ItemGen.range_text(str(m["k"]), float(m["lo"]), float(m["hi"])))
	var holes := ItemGen.sockets_of(inst).size()
	var extra := "  | %d lỗ" % holes if holes > 0 else ""
	return "[%s] %s | Cấp %d%s" % [PlayerData.slot_type_name(str(d.get("slot", ""))), " / ".join(parts), int(d.get("req_level", 1)), extra]


# ------------------------------------------------------------------ các phần của bảng
static func _add_rolled_lines(box: VBoxContainer, id: String, inst: Dictionary, qcol: Color) -> void:
	var lines: Array = inst["lines"]
	var plus := ItemGen.plus_of(inst)
	var main: Dictionary = DB.item(id).get("main", {})
	var scale := ItemGen._quality_scale(id, str(inst.get("q", "")))
	var bonus_col := qcol.lightened(0.25)
	for line in lines:
		var k := str(line.get("k", ""))
		var is_main := bool(line.get("main", false))
		var hint := ""
		if plus > 0:
			hint = "(gốc %s)" % ItemGen.fmt_value(k, float(line.get("v", 0.0)))  # giá trị hiển thị đã nhân cấp cường hóa
		elif is_main and main.has(k):
			hint = _hint(k, float(main[k][0]) * scale, float(main[k][1]) * scale)
		elif not is_main:
			var r := ItemGen.bonus_range(k, scale)
			hint = _hint(k, float(r[0]), float(r[1]))
		_add_row(box, ItemGen.line_text_inst(inst, line), Color.WHITE if is_main else bonus_col, hint, 15 if is_main else 14)


## Cánh: chỉ số hiện tại, cấp cánh và chỉ số ở cấp kế tiếp.
static func _add_wing(box: VBoxContainer, inst: Dictionary) -> void:
	var id := str(inst.get("id", ""))
	var t := Wings.type_of(id)
	var k := Wings.stat_key(t)
	var lv := Wings.level_of(inst)
	var mx := Wings.max_level()
	_add_row(box, Wings.stat_text(k, Wings.stat_value(t, lv)), Color.WHITE, "Cấp cánh %d / %d" % [lv, mx], 15)
	if lv < mx:
		box.add_child(UIKit.label("Cấp %d: %s" % [lv + 1, Wings.stat_text(k, Wings.stat_value(t, lv + 1))], 12, COL_GOOD))
	else:
		box.add_child(UIKit.label("Đã đạt cấp cánh tối đa", 12, UIKit.COL_GOLD))
	var pd := Game.pd
	if pd != null and k in pd.attr_keys() and not pd.attr_active(k):
		box.add_child(UIKit.label("Không có tác dụng với %s" % str(pd.class_def().get("name", "lớp này")), 12, COL_BAD, true))
	box.add_child(UIKit.label("Cường hóa bằng lông và xương cánh tại Thợ Cánh.", 11, COL_DIM, true))


## Các lỗ khảm: lỗ có đá hiện tên đá + chỉ số (màu đá), lỗ trống hiện mờ.
static func _add_sockets(box: VBoxContainer, inst: Dictionary) -> void:
	var holes := ItemGen.sockets_of(inst)
	if holes.is_empty():
		return
	box.add_child(UIKit.label("Lỗ khảm (%d/%d)" % [holes.size(), Forge.max_sockets()], 12, COL_DIM))
	for h in holes:
		var sid := str(h)
		if sid == "":
			box.add_child(UIKit.label("  ◇ Lỗ trống", 12, COL_DIM))
		else:
			box.add_child(UIKit.label("  ◆ %s: %s" % [DB.item_name(sid), Forge.stone_text(sid)], 12, Forge.stone_color(sid), true))


static func _add_preview_lines(box: VBoxContainer, id: String, qcol: Color, quality: String = "") -> void:
	var pv := ItemGen.preview(id, quality)
	for m in pv["main"]:
		_add_row(box, ItemGen.range_text(str(m["k"]), float(m["lo"]), float(m["hi"])), Color.WHITE, "", 15)
	for text in pv["bonus"]:
		_add_row(box, str(text), qcol.lightened(0.25), "", 13)
	box.add_child(UIKit.label("Chỉ số được roll ngẫu nhiên khi nhận món đồ", 11, COL_DIM, true))


## So với món đang mặc ở ô sẽ được thay: chênh lệch từng chỉ số (xanh = tăng, đỏ = giảm).
static func _add_compare(box: VBoxContainer, inst: Dictionary) -> void:
	var pd := Game.pd
	var slot := pd.target_slot(str(DB.item(str(inst["id"])).get("slot", "")))
	var cur := pd.equipped(slot)
	if cur.is_empty():
		return
	var delta: Dictionary = {}
	var mine := ItemGen.item_stats(inst)  # đã gồm cường hóa và đá khảm
	var worn := ItemGen.item_stats(cur)
	for k in mine.keys():
		delta[str(k)] = float(delta.get(str(k), 0.0)) + float(mine[k])
	for k in worn.keys():
		delta[str(k)] = float(delta.get(str(k), 0.0)) - float(worn[k])
	var rows: Array = []
	for k in delta.keys():
		var v := float(delta[k])
		var dec := int(ItemGen.stat_def(str(k)).get("decimals", 0))
		if absf(v) < 0.5 * pow(10.0, -float(dec)):
			continue
		var unit := str(ItemGen.stat_def(str(k)).get("unit", ""))
		var text := "%s %s%s%s" % [str(ItemGen.stat_def(str(k)).get("name", k)), "+" if v > 0.0 else "-", ItemGen.fmt_value(str(k), absf(v)), unit]
		rows.append([text, COL_GOOD if v > 0.0 else COL_BAD])
	box.add_child(HSeparator.new())
	box.add_child(UIKit.label("So với %s đang mang:" % ItemGen.display_name(cur), 11, COL_DIM, true))
	if rows.is_empty():
		box.add_child(UIKit.label("Không khác biệt", 12, COL_DIM))
		return
	for i in mini(rows.size(), 8):
		box.add_child(UIKit.label(str(rows[i][0]), 12, rows[i][1]))


static func _add_row(box: VBoxContainer, text: String, col: Color, hint: String, font_size: int) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UIKit.label(text, font_size, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if hint != "":
		row.add_child(UIKit.label(hint, 11, COL_DIM))
	box.add_child(row)


## "(20~30)" hoặc "(2.0~4.0%)" - khoảng giá trị có thể roll.
static func _hint(key: String, lo: float, hi: float) -> String:
	if is_equal_approx(lo, hi):
		return ""
	return "(%s~%s%s)" % [ItemGen.fmt_value(key, lo), ItemGen.fmt_value(key, hi), str(ItemGen.stat_def(key).get("unit", ""))]
