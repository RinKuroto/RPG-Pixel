class_name Appearance
extends RefCounted
## Diện mạo nhân vật người chơi: gom lớp, giới tính và trang bị đang mặc thành một "mô hình" để Paperdoll vẽ.
##
## Cơ thể chia thành các BỘ PHẬN (data/appearance.json -> "parts"): Chân (quần), Thân (áo giáp), Đầu (mũ).
## Trang bị ở ô tương ứng thay riêng bộ phận đó; món ở ô Ngụy trang ("disguise") thay TOÀN BỘ cơ thể.
##
## Mỗi bộ phận lấy hình theo thứ tự ưu tiên:
##   1. Ảnh của món đồ đang mặc:  assets/characters/gear/<id món>_<lớp>.png, rồi _<giới tính> (male / female), rồi <id món>.png
##   2. Ảnh bộ phận mặc định của lớp (đồ nhân vật mặc khi chưa có trang bị):  <sprite.path của lớp>_<bộ phận>.png, ví dụ characters/mage_head.png
##   3. Chưa có ảnh nào: vẽ hình tạm bằng code (Paperdoll) theo màu, loại và phẩm chất của món đồ.
## Mọi ảnh ghép lớp dùng CÙNG kích thước khung và bố cục với sprite của lớp (classes.json -> "sprite"), nên chồng khít lên nhau.
## Nếu lớp chỉ có một sprite nguyên khối (characters/<lớp>.png, chưa tách bộ phận) thì vẫn chạy như cũ: ảnh trang bị (nếu có)
## được vẽ ĐÈ lên, còn ảnh Ngụy trang thay hẳn.
##
## Khai báo trong data (tất cả tuỳ chọn):
##   classes.json  "gender": "male" | "female"
##                 "look": {"skin", "hair", "hair_style": "short|long|ponytail|none", "kinds": {"head","body","legs": loại đồ ép cho lớp},
##                          "default": {"head"|"body"|"legs": {"kind", "color"}}, "parts": {"head"|"body"|"legs": đường dẫn ảnh mặc định}}
##   items.json    "gender": "female" (chỉ giới tính đó mặc được)
##                 "look": {"kind", "color", "tier", "mode": "replace|overlay", "path", "sprite": {...ghi đè khung}, "height",
##                          "placeholder": {...} (chỉ cho Ngụy trang: kind "blob" hoặc "parts")}

const DOLL_BASE_H := 36.0
const MAX_TIER := 5  ## bậc hình tạm cao nhất (0 = Trắng ... 5 = Đỏ); phẩm chất cao hơn nữa dùng chung bậc này

static var _sig: String = ""
static var _model: Dictionary = {}


# ------------------------------------------------------------------ giới tính
static func gender_of(class_id: String) -> String:
	var g := str(DB.classes.get(class_id, {}).get("gender", "male"))
	var gs: Dictionary = DB.appearance.get("genders", {})
	return g if gs.has(g) else "male"


static func gender_name(g: String) -> String:
	var gs: Dictionary = DB.appearance.get("genders", {})
	return str(gs.get(g, g))


## "" nếu món mặc được theo giới tính của lớp, ngược lại là lý do.
static func gender_blocker(def: Dictionary, class_id: String) -> String:
	var want := str(def.get("gender", ""))
	if want == "" or want == gender_of(class_id):
		return ""
	return "Chỉ %s mặc được" % gender_name(want).to_lower()


static func disguise_slot() -> String:
	return str(DB.appearance.get("disguise_slot", "disguise"))


# ------------------------------------------------------------------ mô hình
## Chữ ký gồm lớp + id các món ảnh hưởng ngoại hình; đổi chữ ký thì dựng lại mô hình.
static func signature(pd: PlayerData) -> String:
	var ids := PackedStringArray([pd.class_id])
	for p in DB.appearance.get("parts", []):
		ids.append(pd.equipped_id(str((p as Dictionary).get("slot", ""))))
	ids.append(pd.equipped_id(disguise_slot()))
	ids.append(Wings.look_key(pd))  # Cánh: đổi cánh hoặc đổi bậc lông thì dựng lại
	return "|".join(ids)


## Mô hình diện mạo hiện tại của người chơi (có nhớ đệm, tự dựng lại khi đổi trang bị).
static func current(pd: PlayerData) -> Dictionary:
	if pd == null:
		return {}
	var sig := signature(pd)
	if sig != _sig or _model.is_empty():
		_sig = sig
		_model = build(pd)
	return _model


static func invalidate() -> void:
	_sig = ""
	_model = {}


## Mô hình: {"class", "gender", "skin", "hair", "hair_style", "base_spec", "base": "doll|sheet|layers", "parts": [...],
## "disguise": {...} hoặc {}, "wing": {...} hoặc {} (xem Wings.look), "height": chiều cao vẽ (cho thanh tên), "body_height": chiều cao thân (tâm cơ thể), "vector": hình vẽ bằng code}.
## Mỗi phần tử parts: {"id", "kind": "sheet|doll|none", "spec" | "style", "mode", "under"?}.
static func build(pd: PlayerData) -> Dictionary:
	var app: Dictionary = DB.appearance
	var class_id := pd.class_id
	var cdef := pd.class_def()
	var gender := gender_of(class_id)
	var dl: Dictionary = app.get("default_look", {})
	var cl: Dictionary = cdef.get("look", {})
	var base_spec: Dictionary = cdef.get("sprite", {})
	var m: Dictionary = {
		"class": class_id,
		"gender": gender,
		"skin": _color(cl.get("skin", dl.get("skin", "#efc9a4")), Color(0.94, 0.79, 0.64)),
		"hair": _color(cl.get("hair", dl.get("hair", "#4a3020")), Color(0.29, 0.19, 0.13)),
		"hair_style": str(cl.get("hair_style", dl.get("hair_style", "short"))),
		"base_spec": base_spec,
		"base": "doll",
		"parts": [],
		"disguise": {},
		"wing": Wings.look(pd),  # {} nếu không mặc Cánh; Paperdoll vẽ phía sau lưng (phía trước khi quay lưng)
		"vector": false,
	}
	var part_defs: Array = app.get("parts", [])
	var default_specs: Dictionary = {}
	for pd0 in part_defs:
		var pid := str((pd0 as Dictionary).get("id", ""))
		var dsp := _default_part_spec(base_spec, cl, pid)
		if not dsp.is_empty():
			default_specs[pid] = dsp
	if not default_specs.is_empty():
		m["base"] = "layers"
	elif Assets.tex(str(base_spec.get("path", ""))) != null:
		m["base"] = "sheet"
	var base := str(m["base"])

	var entries: Array = []
	var head_style: Dictionary = {"kind": "none", "color": Color.WHITE, "tier": 0}
	for pd1 in part_defs:
		var pdef: Dictionary = pd1
		var pid := str(pdef.get("id", ""))
		var eq: Dictionary = pd.equipped(str(pdef.get("slot", "")))
		var item_id := str(eq.get("id", ""))
		var item_q := str(eq.get("q", ""))
		var idef: Dictionary = DB.item(item_id) if item_id != "" else {}
		var look: Dictionary = _dict(idef.get("look", {}))
		var entry: Dictionary = {"id": pid, "kind": "none"}
		var spec: Dictionary = _gear_spec(base_spec, look, item_id, class_id, gender) if item_id != "" else {}
		if not spec.is_empty():
			entry = {"id": pid, "kind": "sheet", "spec": spec, "mode": str(look.get("mode", "replace"))}
			if str(entry["mode"]) == "overlay" and default_specs.has(pid):
				entry["under"] = default_specs[pid]
		elif default_specs.has(pid):
			entry = {"id": pid, "kind": "sheet", "spec": default_specs[pid], "mode": "replace"}
		elif base == "doll":
			entry = {"id": pid, "kind": "doll", "style": _part_style(pid, item_id, idef, look, cl, dl, gender, class_id, item_q)}
			if pid == "head":
				head_style = entry["style"]
		entries.append(entry)
	m["parts"] = entries

	# ---- chiều cao
	var h := DOLL_BASE_H
	if base == "doll":
		h = doll_height(head_style)
		m["vector"] = true
	else:
		h = _base_height(base_spec, default_specs)
	m["height"] = h
	m["body_height"] = minf(h, DOLL_BASE_H - 2.0) if base == "doll" else h

	# ---- Ngụy trang: thay toàn bộ
	var did := pd.equipped_id(disguise_slot())
	if did != "":
		var dis := _disguise(did, base_spec, class_id, gender, m, part_defs)
		if not dis.is_empty():
			m["disguise"] = dis
			m["height"] = float(dis.get("height", h))
			m["body_height"] = minf(float(m["height"]), DOLL_BASE_H - 2.0) if bool(dis.get("vector", false)) else float(m["height"])
			m["vector"] = bool(dis.get("vector", false))
	return m


static func _disguise(did: String, base_spec: Dictionary, class_id: String, gender: String, m: Dictionary, part_defs: Array) -> Dictionary:
	var idef: Dictionary = DB.item(did)
	var look: Dictionary = _dict(idef.get("look", {}))
	var spec := _gear_spec(base_spec, look, did, class_id, gender)
	if not spec.is_empty():
		return {"kind": "sheet", "spec": spec, "height": float(look.get("height", _spec_height(spec))), "vector": false}
	var ph: Dictionary = _dict(look.get("placeholder", {}))
	var color := _color(ph.get("color", idef.get("color", "#8fd18f")), Color(0.56, 0.82, 0.56))
	if str(ph.get("kind", "blob")) != "parts":
		return {"kind": "blob", "color": color, "height": float(look.get("height", 24.0)), "vector": true}
	var styles: Dictionary = {}
	var src: Dictionary = _dict(ph.get("parts", {}))
	for pd0 in part_defs:
		var pid := str((pd0 as Dictionary).get("id", ""))
		var d: Dictionary = _dict(src.get(pid, {}))
		styles[pid] = {"kind": str(d.get("kind", "none")), "color": _color(d.get("color", ph.get("color", "#9aa4b0")), color), "tier": clampi(int(d.get("tier", 2)), 0, MAX_TIER)}
	var entries: Array = []
	for pd1 in part_defs:
		var pid := str((pd1 as Dictionary).get("id", ""))
		entries.append({"id": pid, "kind": "doll", "style": styles[pid]})
	var skin := _color(ph.get("skin", ""), m["skin"])
	var hair := _color(ph.get("hair", ""), m["hair"])
	return {
		"kind": "parts", "parts": entries, "skin": skin, "hair": hair, "hair_style": str(ph.get("hair_style", "none")),
		"height": float(look.get("height", doll_height(styles.get("head", {})))), "vector": true,
	}


## Chiều cao hình tạm (px) theo kiểu mũ: mũ phù thủy cao hơn hẳn.
static func doll_height(head_style: Dictionary) -> float:
	match str(head_style.get("kind", "none")):
		"wizard":
			return DOLL_BASE_H + 16.0
		"helm":
			return DOLL_BASE_H + (6.0 if int(head_style.get("tier", 0)) >= 3 else 3.0)
		"beast":
			return DOLL_BASE_H + 7.0
		"cap":
			return DOLL_BASE_H + 2.0
		_:
			return DOLL_BASE_H


# ------------------------------------------------------------------ hình ghép lớp
static func _spec_height(spec: Dictionary) -> float:
	if spec.has("frame_h"):
		return float(spec["frame_h"]) * float(spec.get("scale", 1.0))
	var t := Assets.tex(str(spec.get("path", "")))
	return float(t.get_height()) * float(spec.get("scale", 1.0)) if t != null else DOLL_BASE_H


static func _base_height(base_spec: Dictionary, default_specs: Dictionary) -> float:
	if base_spec.has("frame_h"):
		return _spec_height(base_spec)
	if Assets.tex(str(base_spec.get("path", ""))) != null:
		return _spec_height(base_spec)
	for k in default_specs.keys():
		return _spec_height(default_specs[k])
	return DOLL_BASE_H


## Ảnh bộ phận mặc định của lớp (đồ mặc khi chưa có trang bị); {} nếu chưa có file.
static func _default_part_spec(base_spec: Dictionary, cl: Dictionary, pid: String) -> Dictionary:
	var custom: Dictionary = _dict(cl.get("parts", {}))
	var path := str(custom.get(pid, ""))
	if path == "":
		var bp := str(base_spec.get("path", ""))
		if bp == "":
			return {}
		path = "%s_%s" % [bp, pid]
	if Assets.tex(path) == null:
		return {}
	var sp := base_spec.duplicate()
	sp["path"] = path
	return sp


## Ảnh của một món đồ: thử <đường dẫn>_<lớp>, <đường dẫn>_<giới tính>, <đường dẫn>. {} nếu chưa có file.
static func _gear_spec(base_spec: Dictionary, look: Dictionary, item_id: String, class_id: String, gender: String) -> Dictionary:
	var gp := str(DB.appearance.get("gear_path", "characters/gear/"))
	var root := str(look.get("path", gp + item_id))
	for c in ["%s_%s" % [root, class_id], "%s_%s" % [root, gender], root]:
		if Assets.tex(str(c)) == null:
			continue
		var sp := base_spec.duplicate()
		var over: Dictionary = _dict(look.get("sprite", {}))
		for k in over.keys():
			sp[k] = over[k]
		sp["path"] = str(c)
		return sp
	return {}


# ------------------------------------------------------------------ hình tạm
## Kiểu vẽ một bộ phận của hình tạm: {"kind", "color", "tier"}.
static func _part_style(pid: String, item_id: String, idef: Dictionary, look: Dictionary, cl: Dictionary, dl: Dictionary, gender: String, class_id: String, item_q: String = "") -> Dictionary:
	var kind := ""
	var color := Color(0.78, 0.72, 0.6)
	var tier := 0
	if item_id != "":
		tier = clampi(maxi(DB.quality_rank(item_id, item_q), 0), 0, MAX_TIER)
		if look.has("tier"):
			tier = clampi(int(look["tier"]), 0, MAX_TIER)
		color = _color(look.get("color", idef.get("color", "#c8b89a")), color)
		kind = _pick(look.get("kind", ""), gender, class_id)
		if kind == "":
			kind = str(_dict(cl.get("kinds", {})).get(pid, ""))
		if kind == "":
			var auto: Dictionary = _dict(DB.appearance.get("auto_kinds", {}))
			var by_gender: Dictionary = _dict(auto.get(gender, auto.get("male", {})))
			var arr: Array = by_gender.get(pid, [])
			if not arr.is_empty():
				kind = str(arr[mini(tier, arr.size() - 1)])
	else:
		var d: Dictionary = _dict(_dict(cl.get("default", {})).get(pid, {}))
		if d.is_empty():
			d = _dict(_dict(dl.get("default", {})).get(pid, {}))
		kind = str(d.get("kind", "none"))
		color = _color(d.get("color", "#8a6a4a"), Color(0.54, 0.42, 0.29))
	return {"kind": kind if kind != "" else "none", "color": color, "tier": tier}


## Giá trị có thể là chuỗi hoặc {"<lớp>" | "<giới tính>": chuỗi}.
static func _pick(v: Variant, gender: String, class_id: String) -> String:
	if typeof(v) == TYPE_DICTIONARY:
		var d: Dictionary = v
		return str(d.get(class_id, d.get(gender, "")))
	return str(v)


static func _dict(v: Variant) -> Dictionary:
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func _color(v: Variant, fallback: Color) -> Color:
	if typeof(v) == TYPE_COLOR:
		return v
	var s := str(v)
	if s == "":
		return fallback
	return Color.from_string(s, fallback)
