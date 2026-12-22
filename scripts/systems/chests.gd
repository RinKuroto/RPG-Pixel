class_name Chests
extends RefCounted
## Rương báu: vật phẩm loại "chest" trong data/items.json. Bấm Dùng thì rương mất đi và người chơi nhận ngẫu nhiên
## vật phẩm / vàng / Gem từ bảng rơi của rương đó (từ đồ rác đến đồ hiếm, bạn tự chỉnh bảng trong Item Studio).
##
## Khối "chest" của vật phẩm:
##   "rolls": [nhỏ, lớn]   số lần quay mỗi lần mở (mặc định [1, 1]); mỗi lần quay chọn ĐÚNG 1 dòng theo trọng số
##   "loot":  [ dòng, ... ]  mỗi dòng có "weight" (trọng số, > 0) và đúng một trong:
##       {"item": "id", "count": [nhỏ, lớn]}   vật phẩm (trang bị được roll chỉ số riêng như đồ rơi từ quái; count mặc định [1, 1])
##       {"gold": [nhỏ, lớn]}                    vàng
##       {"gem": [nhỏ, lớn]}                     Gem
## Tỉ lệ của một dòng = weight / tổng weight của cả bảng. Phẩm chất của rương (Vàng / Tím / Cam) là trường "quality" của vật phẩm.

const KINDS := ["item", "gold", "gem"]


static func is_chest(item_id: String) -> bool:
	return str(DB.item(item_id).get("type", "")) == "chest"


static func block(item_id: String) -> Dictionary:
	var b: Variant = DB.item(item_id).get("chest", {})
	return b if typeof(b) == TYPE_DICTIONARY else {}


## Cặp số [nhỏ, lớn] (nguyên, nhỏ <= lớn) từ một giá trị JSON; sai định dạng thì trả về fallback.
static func _range(v: Variant, fallback: Array) -> Array:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() >= 2:
		var lo := int(v[0])
		var hi := int(v[1])
		return [mini(lo, hi), maxi(lo, hi)]
	if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
		return [int(v), int(v)]
	return fallback


## Số lần quay mỗi lần mở: [nhỏ, lớn], tối thiểu 1.
static func rolls_range(item_id: String) -> Array:
	var r := _range(block(item_id).get("rolls", [1, 1]), [1, 1])
	return [maxi(1, int(r[0])), maxi(1, int(r[1]))]


## Kiểu của một dòng: "item" / "gold" / "gem"; "" nếu dòng không hợp lệ.
static func kind_of(e: Dictionary) -> String:
	for k in KINDS:
		if e.has(k):
			return k
	return ""


## Các dòng hợp lệ của bảng rơi (weight > 0, vật phẩm có thật). Dòng hỏng bị bỏ qua khi quay.
static func entries(item_id: String) -> Array:
	var out: Array = []
	var loot: Variant = block(item_id).get("loot", [])
	if typeof(loot) != TYPE_ARRAY:
		return out
	for raw in loot:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = raw
		if float(e.get("weight", 0.0)) <= 0.0:
			continue
		var kind := kind_of(e)
		if kind == "" or (kind == "item" and DB.item(str(e["item"])).is_empty()):
			continue
		out.append(e)
	return out


static func total_weight(list: Array) -> float:
	var t := 0.0
	for e in list:
		t += float(e.get("weight", 0.0))
	return t


## Xác suất (0..1) trúng một dòng trong một lần quay.
static func chance(e: Dictionary, list: Array) -> float:
	var t := total_weight(list)
	return float(e.get("weight", 0.0)) / t if t > 0.0 else 0.0


## Chọn một dòng theo trọng số (roll: 0..1 để test được; mặc định ngẫu nhiên).
static func pick(list: Array, roll: float = -1.0) -> Dictionary:
	var t := total_weight(list)
	if list.is_empty() or t <= 0.0:
		return {}
	var x := (randf() if roll < 0.0 else clampf(roll, 0.0, 0.999999)) * t
	for e in list:
		x -= float(e.get("weight", 0.0))
		if x < 0.0:
			return e
	return list[list.size() - 1]


## Kết quả của một dòng: {"item": id, "count": n} | {"gold": n} | {"gem": n}.
static func result_of(e: Dictionary) -> Dictionary:
	match kind_of(e):
		"item":
			var c := _range(e.get("count", [1, 1]), [1, 1])
			return {"item": str(e["item"]), "count": maxi(1, randi_range(int(c[0]), int(c[1])))}
		"gold":
			var g := _range(e["gold"], [0, 0])
			return {"gold": maxi(0, randi_range(int(g[0]), int(g[1])))}
		"gem":
			var m := _range(e["gem"], [0, 0])
			return {"gem": maxi(0, randi_range(int(m[0]), int(m[1])))}
	return {}


## Quay một lần mở rương: danh sách kết quả (rỗng nếu bảng rơi không có dòng hợp lệ).
static func roll(item_id: String) -> Array:
	var list := entries(item_id)
	var out: Array = []
	if list.is_empty():
		return out
	var r := rolls_range(item_id)
	for i in randi_range(int(r[0]), int(r[1])):
		var res := result_of(pick(list))
		if not res.is_empty():
			out.append(res)
	return out


## Số ô túi tối thiểu phải trống để mở rương (tính trường hợp xấu nhất: mọi lần quay đều ra thứ chiếm nhiều ô nhất),
## để không bao giờ mất đồ và không thể "mở lại cho tới khi ra ít đồ".
static func slots_needed(item_id: String) -> int:
	var worst := 0
	for e in entries(item_id):
		if kind_of(e) != "item":
			continue
		var def := DB.item(str(e["item"]))
		var cmax := maxi(1, int(_range(e.get("count", [1, 1]), [1, 1])[1]))
		var is_eq := str(def.get("type", "")) == "equip"  # trang bị không xếp chồng: mỗi món một ô
		var per_draw := cmax if is_eq else int(ceil(float(cmax) / float(maxi(1, int(def.get("stack", 1))))))
		worst = maxi(worst, per_draw)
	return worst * int(rolls_range(item_id)[1])


## Mô tả một kết quả của Chests.roll để hiện ra (nhật ký, chữ nổi, hoạt ảnh mở rương):
## {"kind": "item"|"gold"|"gem", "label": chữ hiện, "color": Color, "rank": hạng phẩm chất (-1 = không có),
##  "id"/"count" (vật phẩm), "amount" (vàng / Gem)}. label của vàng / Gem không có dấu "+" ("85 vàng", "2 Gem").
static func describe(r: Dictionary) -> Dictionary:
	if r.has("item"):
		var iid := str(r["item"])
		var cnt := int(r.get("count", 1))
		var rank := DB.quality_rank(iid)
		return {
			"kind": "item", "id": iid, "count": cnt, "rank": rank,
			"label": "%s%s" % [DB.item_name(iid), " x%d" % cnt if cnt > 1 else ""],
			"color": DB.quality_color(iid) if rank >= 0 else Color(0.85, 0.95, 0.85),
		}
	if r.has("gold"):
		return {"kind": "gold", "amount": int(r["gold"]), "rank": -1, "label": "%d vàng" % int(r["gold"]), "color": Color(1.0, 0.88, 0.3)}
	return {"kind": "gem", "amount": int(r.get("gem", 0)), "rank": -1, "label": "%d Gem" % int(r.get("gem", 0)), "color": Color(0.5, 0.88, 1.0)}
