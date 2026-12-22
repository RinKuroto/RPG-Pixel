class_name ItemGen
extends RefCounted
## Sinh chỉ số NGẪU NHIÊN cho trang bị và định dạng chúng thành chữ.
##
## Mỗi món trang bị trong túi / đang mặc là một "instance": {"id": ..., "count": 1, "lines": [...], "plus"?: N, "sockets"?: [...]}.
## "plus" là cấp cường hóa (thiếu = 0), "sockets" là danh sách lỗ khảm: id vật phẩm đá đã khảm, "" = lỗ trống (xem Forge).
## "lines" là các dòng chỉ số đã roll: {"k": khoá chỉ số, "v": giá trị, "main": true nếu là dòng chính}.
## Cùng một id nhưng mỗi lần nhặt / mua / nhận thưởng sẽ roll ra giá trị khác nhau (ví dụ quần vải HP 20 đến 30).
##
## Luật roll nằm trong data, không nằm trong code:
##   items.json       "main": {"hp": [20, 30]}  khoảng giá trị của dòng chính. Nhiều khoá (găng, nhẫn) = chọn ngẫu nhiên 1 khoá.
##   stat_rules.json  "slots"        dòng thưởng của từng loại trang bị
##                    "bonus_unlock_rank" dòng thưởng thứ n xuất hiện từ phẩm chất hạng nào (0 = trắng ... 4 = cam)
##                    "bonus_scale"  hệ số nhân khoảng giá trị dòng thưởng theo phẩm chất
##                    "stats"        tên, đơn vị, số lẻ và khoảng giá trị gốc ("bonus") của từng chỉ số
## Các dòng thưởng ("bonus") của một loại trang bị có thể là:
##   {"stat": "hp_pct"}                                    cố định
##   {"by_main": {"<chỉ số chính>": "<chỉ số thưởng>"}}    phụ thuộc dòng chính (găng, nhẫn)
##   {"random_pool": [...]}                                ngẫu nhiên một chỉ số trong danh sách
##   {"stat": "def", "random_from_rank": 3, "random_pool": [...]}   cố định, nhưng từ hạng 3 trở lên đổi thành ngẫu nhiên


static func stat_def(key: String) -> Dictionary:
	var stats: Dictionary = DB.stat_rules.get("stats", {})
	return stats.get(key, {})


static func is_equip(item_id: String) -> bool:
	return str(DB.item(item_id).get("type", "")) == "equip"


## Trang bị chỉ đổi ngoại hình (Ngụy trang không khai báo "main"): không roll chỉ số, không cường hóa / khảm đá được.
static func is_cosmetic(item_id: String) -> bool:
	var d: Dictionary = DB.item(item_id)
	return str(d.get("type", "")) == "equip" and (d.get("main", {}) as Dictionary).is_empty()


## Tạo một instance mới của vật phẩm. Trang bị được roll chỉ số, vật phẩm khác thì không có "lines".
## quality: phẩm chất của món này ("white".."red"); "" = phẩm chất mặc định của vật phẩm trong items.json.
## Món rơi từ quái truyền phẩm chất đã roll vào đây (xem roll_drop_quality), instance lưu ở khoá "q".
static func make_instance(item_id: String, count: int = 1, quality: String = "") -> Dictionary:
	var inst: Dictionary = {"id": item_id, "count": count}
	var q := DB.quality_id(item_id, quality)
	if is_equip(item_id):
		if q != "" and q != DB.quality_id(item_id):
			inst["q"] = q
		inst["lines"] = roll(item_id, q)
	return inst


## Roll phẩm chất cho trang bị quái / Boss rơi ra: bốc theo trọng số "drop_quality" trong config.json
## (chỉ Trắng -> Cam; Đỏ không bao giờ rơi từ quái). luck: buff may mắn (0 = không có) — nhân trọng số
## của các phẩm chất từ luck_min_rank trở lên. Trả về id phẩm chất, hoặc "" nếu tắt / không có bảng.
static func roll_drop_quality(luck: float = 0.0) -> String:
	var raw: Variant = DB.cfg("drop_quality", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return ""
	var weights: Dictionary = raw
	var min_rank := ItemEffects.luck_min_rank()
	var total := 0.0
	for qid in weights.keys():
		if not DB.qualities.has(str(qid)):
			continue
		var w := float(weights[qid])
		if w <= 0.0:
			continue
		if luck > 0.0 and DB.quality_rank("", str(qid)) >= min_rank:
			w *= 1.0 + luck
		total += w
	if total <= 0.0:
		return ""
	var roll := randf() * total
	for qid in weights.keys():
		if not DB.qualities.has(str(qid)):
			continue
		var w2 := float(weights[qid])
		if w2 <= 0.0:
			continue
		if luck > 0.0 and DB.quality_rank("", str(qid)) >= min_rank:
			w2 *= 1.0 + luck
		roll -= w2
		if roll <= 0.0:
			return str(qid)
	return ""


## Roll các dòng chỉ số cho một món trang bị: dòng chính trước, rồi các dòng thưởng theo phẩm chất.
## quality: phẩm chất của món ("" = phẩm chất mặc định của vật phẩm).
static func roll(item_id: String, quality: String = "") -> Array:
	var def: Dictionary = DB.item(item_id)
	var lines: Array = []
	if str(def.get("type", "")) != "equip":
		return lines
	var q := DB.quality_id(item_id, quality)
	var rank := DB.quality_rank(item_id, q)
	var scale := _quality_scale(item_id, q)  # phẩm Trắng = 1.0 (gốc), mỗi bậc cao hơn +15%
	var main_key := ""
	var main: Dictionary = def.get("main", {})
	if not main.is_empty():
		main_key = str(main.keys().pick_random())
		var r: Array = main[main_key]
		lines.append({"k": main_key, "v": _roll_in(main_key, float(r[0]) * scale, float(r[1]) * scale), "main": true})

	if has_custom_bonus(def):  # món có "bonus" riêng: bỏ qua luật theo ô trang bị
		lines.append_array(_custom_lines(item_id, main_key, q))
		return lines

	var rules: Dictionary = DB.stat_rules
	var slot_rule: Dictionary = rules.get("slots", {}).get(str(def.get("slot", "")), {})
	var specs: Array = slot_rule.get("bonus", [])
	var unlock: Array = rules.get("bonus_unlock_rank", [1, 2])
	var taken: Array = [main_key]
	for n in specs.size():
		if n >= unlock.size() or rank < int(unlock[n]) or scale <= 0.0:
			continue
		var key := _pick_bonus_key(specs[n], main_key, rank, taken)
		if key == "":
			continue
		taken.append(key)
		var range_v := bonus_range(key, scale)
		lines.append({"k": key, "v": _roll_in(key, range_v[0], range_v[1]), "main": false})
	return lines


## Món khai báo "bonus" riêng trong items.json (mảng các dòng thưởng) thì dùng danh sách đó thay cho luật theo ô trang bị
## (stat_rules.json -> slots). Mỗi dòng: {"stat": khoá} hoặc {"pool": [khoá, ...]} (chọn ngẫu nhiên 1 trong danh sách);
## "range": [nhỏ, lớn] = giá trị tuyệt đối, không nhân hệ số phẩm chất (thiếu thì dùng khoảng mặc định của chỉ số x hệ số phẩm chất);
## "min_rank": hạng phẩm chất tối thiểu để dòng xuất hiện (mặc định 0). "bonus": [] nghĩa là món không có dòng thưởng nào.
static func has_custom_bonus(def: Dictionary) -> bool:
	return typeof(def.get("bonus")) == TYPE_ARRAY


## Các dòng thưởng riêng đủ hạng phẩm chất để xuất hiện.
static func _custom_specs(item_id: String, quality: String = "") -> Array:
	var out: Array = []
	var rank := DB.quality_rank(item_id, quality)
	for raw in DB.item(item_id).get("bonus", []):
		if typeof(raw) == TYPE_DICTIONARY and rank >= int(raw.get("min_rank", 0)):
			out.append(raw)
	return out


## Khoảng [nhỏ, lớn] của một dòng thưởng riêng. "range" là giá trị gốc (phẩm Trắng), nhân theo hệ số phẩm chất.
static func _custom_range(spec: Dictionary, key: String, scale: float) -> Array:
	var r: Variant = spec.get("range")
	if typeof(r) == TYPE_ARRAY and (r as Array).size() >= 2:
		var lo := float(r[0])
		var hi := float(r[1])
		return [minf(lo, hi) * scale, maxf(lo, hi) * scale]
	return bonus_range(key, scale)


## Roll các dòng thưởng riêng của món (dòng chính đã nằm trong main_key để khỏi trùng khi chọn ngẫu nhiên trong "pool").
static func _custom_lines(item_id: String, main_key: String, quality: String = "") -> Array:
	var lines: Array = []
	var taken: Array = [main_key]
	var scale := _quality_scale(item_id, quality)
	for raw in _custom_specs(item_id, quality):
		var spec: Dictionary = raw
		var key := ""
		if spec.has("stat"):
			key = str(spec["stat"])
		else:
			var candidates: Array = []
			for k in spec.get("pool", []):
				if not (str(k) in taken):
					candidates.append(str(k))
			if not candidates.is_empty():
				key = str(candidates.pick_random())
		if key == "" or stat_def(key).is_empty():
			continue
		if not spec.has("range") and scale <= 0.0:
			continue  # không có khoảng riêng mà phẩm chất không có hệ số thưởng (Trắng) thì không có giá trị để roll
		taken.append(key)
		var rv := _custom_range(spec, key, scale)
		lines.append({"k": key, "v": _roll_in(key, float(rv[0]), float(rv[1])), "main": false})
	return lines


## Chữ mô tả một dòng thưởng riêng cho tooltip của món chưa roll ("" nếu dòng này không hiện).
static func _custom_text(spec: Dictionary, scale: float) -> String:
	if spec.has("stat"):
		var key := str(spec["stat"])
		if not spec.has("range") and scale <= 0.0:
			return ""
		var rv := _custom_range(spec, key, scale)
		return range_text(key, float(rv[0]), float(rv[1]))
	if not spec.has("range") and scale <= 0.0:
		return ""  # nhóm ngẫu nhiên cũng không roll được khi không có khoảng riêng mà phẩm chất không có hệ số thưởng
	var names: Array = []
	for k in spec.get("pool", []):
		names.append(str(stat_def(str(k)).get("name", k)))
	return "Ngẫu nhiên: " + " / ".join(names)


## Số dòng thưởng một món được có theo phẩm chất và luật của loại trang bị (bonus_unlock_rank).
## quality: phẩm chất của món ("" = phẩm chất mặc định của vật phẩm).
static func bonus_count(item_id: String, quality: String = "") -> int:
	if has_custom_bonus(DB.item(item_id)):
		return _custom_specs(item_id, quality).size()
	var specs: Array = DB.stat_rules.get("slots", {}).get(str(DB.item(item_id).get("slot", "")), {}).get("bonus", [])
	var unlock: Array = DB.stat_rules.get("bonus_unlock_rank", [1, 2])
	var rank := DB.quality_rank(item_id, quality)
	var n := 0
	for i in mini(specs.size(), unlock.size()):
		if rank >= int(unlock[i]) and _quality_scale(item_id, quality) > 0.0:
			n += 1
	return n


# ------------------------------------------------------------------ cường hóa + lỗ khảm
static func plus_of(inst: Dictionary) -> int:
	return maxi(0, int(inst.get("plus", 0)))


## Danh sách lỗ khảm của một instance (mỗi phần tử: id đá hoặc "" nếu trống).
static func sockets_of(inst: Dictionary) -> Array:
	var s: Variant = inst.get("sockets", [])
	return s if typeof(s) == TYPE_ARRAY else []


## "+3 Kiếm sắt" nếu đã cường hóa, "Kiếm sắt" nếu chưa.
static func display_name(inst: Dictionary) -> String:
	var nm := DB.item_name(str(inst.get("id", "")))
	if Wings.is_wing(str(inst.get("id", ""))):
		var wl := Wings.level_of(inst)  # Cánh: "Cánh Sức Mạnh +3" (cấp cánh)
		return "%s +%d" % [nm, wl] if wl > 0 else nm
	var plus := plus_of(inst)
	return "+%d %s" % [plus, nm] if plus > 0 else nm


## Hệ số nhân của mọi dòng chỉ số (cả dòng chính lẫn dòng thưởng) theo cấp cường hóa.
static func enhance_mult(inst: Dictionary) -> float:
	return 1.0 + float(plus_of(inst)) * Forge.bonus_per_level()


## Giá trị hiệu lực của một dòng chỉ số: cường hóa nhân cả dòng chính lẫn dòng thưởng.
static func line_value(inst: Dictionary, line: Dictionary) -> float:
	return float(line.get("v", 0.0)) * enhance_mult(inst)


## "HP +30" theo giá trị hiệu lực (đã gồm cường hóa) của instance.
static func line_text_inst(inst: Dictionary, line: Dictionary) -> String:
	var key := str(line.get("k", ""))
	var d := stat_def(key)
	return "%s +%s%s" % [str(d.get("name", key)), fmt_value(key, line_value(inst, line)), str(d.get("unit", ""))]


## Tổng chỉ số một món đem lại: các dòng (đã gồm cường hóa) cộng với chỉ số của đá đã khảm. {khoá: giá trị}
## Cánh (xem Wings) không có dòng roll: chỉ số lấy từ loại cánh và cấp cánh.
static func item_stats(inst: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var wing_stats := Wings.stats(inst)
	for k in wing_stats.keys():
		out[str(k)] = float(out.get(str(k), 0.0)) + float(wing_stats[k])
	for line in inst.get("lines", []):
		var k := str(line.get("k", ""))
		out[k] = float(out.get(k, 0.0)) + line_value(inst, line)
	for stone_id in sockets_of(inst):
		if str(stone_id) == "":
			continue
		var st: Dictionary = Forge.stone_stats(str(stone_id))
		for k in st.keys():
			out[str(k)] = float(out.get(str(k), 0.0)) + float(st[k])
	return out


## Dựng instance từ dữ liệu đọc từ file save: dọn các dòng chỉ số, cấp cường hóa và lỗ khảm cho hợp lệ.
## Giữ phẩm chất riêng "q" của món (roll lúc rơi); save cũ không có "q" thì dùng phẩm chất mặc định.
static func load_instance(item_id: String, raw: Dictionary) -> Dictionary:
	var inst: Dictionary = {"id": item_id, "count": maxi(1, int(raw.get("count", 1)))}
	if not is_equip(item_id):
		return inst
	var q := str(raw.get("q", ""))
	if q != "" and DB.qualities.has(q) and q != DB.quality_id(item_id):
		inst["q"] = q
	inst["lines"] = sanitize(item_id, raw.get("lines"), q)
	if Wings.is_wing(item_id):
		var wl := clampi(int(raw.get("wing_lv", 0)), 0, Wings.max_level())
		if wl > 0:
			inst["wing_lv"] = wl
		return inst
	var plus := clampi(int(raw.get("plus", 0)), 0, Forge.max_plus())
	if plus > 0:
		inst["plus"] = plus
	var holes: Array = []
	var raw_holes: Variant = raw.get("sockets", [])
	if typeof(raw_holes) == TYPE_ARRAY:
		for h in raw_holes:
			if holes.size() >= Forge.max_sockets():
				break
			var sid := str(h)
			holes.append(sid if Forge.is_stone(sid) else "")
	if not holes.is_empty():
		inst["sockets"] = holes
	return inst


## Dọn danh sách dòng đọc từ file save: bỏ dòng có chỉ số không còn tồn tại, cắt bớt dòng thưởng vượt quá
## số dòng phẩm chất được phép (khi luật đổi); thiếu dòng chính thì roll lại cả món.
static func sanitize(item_id: String, lines: Variant, quality: String = "") -> Array:
	var clean: Array = []
	var has_main := false
	var bonus_left := bonus_count(item_id, quality)
	if typeof(lines) == TYPE_ARRAY:
		for raw in lines:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var key := str(raw.get("k", ""))
			if stat_def(key).is_empty():
				continue
			var is_main := bool(raw.get("main", false))
			if not is_main:
				if bonus_left <= 0:
					continue
				bonus_left -= 1
			has_main = has_main or is_main
			clean.append({"k": key, "v": float(raw.get("v", 0.0)), "main": is_main})
	if not has_main and not (DB.item(item_id).get("main", {}) as Dictionary).is_empty():
		return roll(item_id, quality)  # món phải có dòng chính mà file save không có: roll lại cả món
	return clean


# ------------------------------------------------------------------ khoảng giá trị
static func _quality_scale(item_id: String, quality: String = "") -> float:
	var scales: Dictionary = DB.stat_rules.get("bonus_scale", {})
	return float(scales.get(DB.quality_id(item_id, quality), 0.0))


## Khoảng [nhỏ nhất, lớn nhất] của một dòng thưởng, đã nhân theo phẩm chất.
static func bonus_range(key: String, scale: float) -> Array:
	var d := stat_def(key)
	if d.has("fixed"):
		return [float(d["fixed"]), float(d["fixed"])]
	var base: Array = d.get("bonus", [0, 0])
	return [float(base[0]) * scale, float(base[1]) * scale]


static func _pick_bonus_key(spec: Dictionary, main_key: String, rank: int, taken: Array) -> String:
	if spec.has("by_main"):
		return str(spec["by_main"].get(main_key, ""))
	var pool: Array = spec.get("random_pool", [])
	var use_pool := not pool.is_empty() and (not spec.has("stat") or rank >= int(spec.get("random_from_rank", 0)))
	if use_pool:
		var candidates: Array = []
		for k in pool:
			if not (str(k) in taken):
				candidates.append(str(k))
		return str(candidates.pick_random()) if not candidates.is_empty() else ""
	return str(spec.get("stat", ""))


static func _roll_in(key: String, lo: float, hi: float) -> float:
	var d := stat_def(key)
	if d.has("fixed"):
		return float(d["fixed"])
	var dec := int(d.get("decimals", 0))
	if dec <= 0:
		var a := roundi(lo)
		return float(randi_range(a, maxi(a, roundi(hi))))
	return snappedf(randf_range(lo, hi), pow(10.0, -float(dec)))


# ------------------------------------------------------------------ định dạng chữ
static func fmt_value(key: String, v: float) -> String:
	var dec := int(stat_def(key).get("decimals", 0))
	if dec <= 0:
		return str(roundi(v))
	return ("%." + str(dec) + "f") % v


## "HP +25", "Sát thương +3.2%", "Hồi HP +0.35%/5 giây", "Kỹ năng bị động +1".
static func line_text(line: Dictionary) -> String:
	var key := str(line.get("k", ""))
	var d := stat_def(key)
	return "%s +%s%s" % [str(d.get("name", key)), fmt_value(key, float(line.get("v", 0.0))), str(d.get("unit", ""))]


## "HP +20 ~ 30", "Sát thương +2.0 ~ 4.0%".
static func range_text(key: String, lo: float, hi: float) -> String:
	var d := stat_def(key)
	var unit := str(d.get("unit", ""))
	if is_equal_approx(lo, hi):
		return "%s +%s%s" % [str(d.get("name", key)), fmt_value(key, lo), unit]
	return "%s +%s ~ %s%s" % [str(d.get("name", key)), fmt_value(key, lo), fmt_value(key, hi), unit]


## Mô tả khoảng giá trị có thể roll của một loại trang bị (cho cửa hàng, nơi món đồ chưa được roll):
## {"main": [{"k", "lo", "hi"}...], "bonus": [chữ, ...]}
## quality: phẩm chất của món ("" = phẩm chất mặc định của vật phẩm).
static func preview(item_id: String, quality: String = "") -> Dictionary:
	var def: Dictionary = DB.item(item_id)
	var scale := _quality_scale(item_id, quality)
	var mains: Array = []
	var main: Dictionary = def.get("main", {})
	for k in main.keys():
		var r: Array = main[k]
		mains.append({"k": str(k), "lo": float(r[0]) * scale, "hi": float(r[1]) * scale})
	var bonus: Array = []
	var rules: Dictionary = DB.stat_rules
	var specs: Array = rules.get("slots", {}).get(str(def.get("slot", "")), {}).get("bonus", [])
	var unlock: Array = rules.get("bonus_unlock_rank", [1, 2])
	var rank := DB.quality_rank(item_id, quality)
	if has_custom_bonus(def):
		for raw in _custom_specs(item_id, quality):
			var text := _custom_text(raw, scale)
			if text != "":
				bonus.append(text)
		return {"main": mains, "bonus": bonus}
	for n in specs.size():
		if n >= unlock.size() or rank < int(unlock[n]) or scale <= 0.0:
			continue
		var spec: Dictionary = specs[n]
		if spec.has("by_main"):
			var names: Array = []
			for v in spec["by_main"].values():
				names.append(str(stat_def(str(v)).get("name", v)))
			bonus.append("Theo dòng chính: " + " / ".join(names))
		elif not spec.get("random_pool", []).is_empty() and (not spec.has("stat") or rank >= int(spec.get("random_from_rank", 0))):
			var names2: Array = []
			for v2 in spec["random_pool"]:
				names2.append(str(stat_def(str(v2)).get("name", v2)))
			bonus.append("Ngẫu nhiên: " + " / ".join(names2))
		else:
			var key := str(spec.get("stat", ""))
			var rv := bonus_range(key, scale)
			bonus.append(range_text(key, rv[0], rv[1]))
	return {"main": mains, "bonus": bonus}
