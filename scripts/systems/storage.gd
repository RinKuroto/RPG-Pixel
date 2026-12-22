class_name Storage
extends RefCounted
## Rương đồ (kho): một dạng NPC (khối "storage" trong data/npcs.json) mở một hành trang RIÊNG ngoài túi đồ, mặc định 50 ô.
## Bấm vào rương là mở thẳng bảng Kho đồ (không qua hội thoại); cất đồ từ túi vào kho và lấy đồ từ kho ra túi.
##   - Kho nằm trong file save (PlayerData.storage: id kho -> mảng ô). Đồ trong kho GIỮ NGUYÊN chỉ số, cường hóa, lỗ khảm.
##   - Mọi rương có cùng "id" kho dùng CHUNG một kho (mặc định "main": rương ở làng nào cũng thấy đồ của mình).
##     Muốn một rương có kho riêng thì đặt "id" khác.
##   - Đồ trong kho KHÔNG tính vào túi đồ: không dùng được, không tính cho nhiệm vụ thu thập, không bị bán nhầm.
## Khối "storage" của NPC: {"id": id kho (mặc định "main"), "slots": số ô (mặc định config.storage.slots = 50), "title": tên bảng (mặc định = tên NPC)}.
## NPC thường cũng mở được kho bằng dịch vụ "storage" (trường "services"): nút "Kho đồ" trong hội thoại, dùng id và số ô mặc định.

const DEFAULT_ID := "main"
const DEFAULT_SLOTS := 50
const MAX_SLOTS := 400  ## trần an toàn: bảng chỉ dựng tối đa chừng này ô


static func cfg() -> Dictionary:
	var c: Variant = DB.cfg("storage", {})
	return c if typeof(c) == TYPE_DICTIONARY else {}


## Số ô mặc định của một kho (config.json → storage.slots).
static func default_slots() -> int:
	return clampi(int(cfg().get("slots", DEFAULT_SLOTS)), 1, MAX_SLOTS)


## NPC (hoặc định nghĩa NPC) này có phải rương đồ không (có khối "storage").
static func is_chest(def: Dictionary) -> bool:
	return typeof(def.get("storage")) == TYPE_DICTIONARY


## Thông số kho mà NPC này mở: {"id", "slots", "title"}. NPC không có khối "storage" (dịch vụ "storage") dùng giá trị mặc định.
static func spec(def: Dictionary) -> Dictionary:
	var b: Variant = def.get("storage", {})
	var blk: Dictionary = b if typeof(b) == TYPE_DICTIONARY else {}
	var sid := str(blk.get("id", DEFAULT_ID)).strip_edges()
	if sid == "":
		sid = DEFAULT_ID
	var title := str(blk.get("title", "")).strip_edges()
	if title == "":
		title = str(def.get("name", "Rương đồ"))
	return {"id": sid, "slots": clampi(int(blk.get("slots", default_slots())), 1, MAX_SLOTS), "title": title}


## Số ô đang có đồ.
static func used(arr: Array) -> int:
	var n := 0
	for s in arr:
		if s != null:
			n += 1
	return n


## Chuyển vật phẩm ở ô si của mảng src sang mảng dst (túi -> kho hoặc kho -> túi). Trả về SỐ LƯỢNG đã chuyển (0 = không chuyển được vì hết chỗ).
## Trang bị và vật phẩm không xếp chồng được chuyển nguyên instance (giữ chỉ số). Vật phẩm xếp chồng: chuyển tối đa `count` cái,
## dồn vào chồng cùng loại còn chỗ trước rồi mới dùng ô trống; chỗ chứa không đủ thì chuyển được bao nhiêu hay bấy nhiêu.
static func move(src: Array, si: int, dst: Array, count: int = 1 << 30) -> int:
	if si < 0 or si >= src.size() or typeof(src[si]) != TYPE_DICTIONARY:
		return 0
	var inst: Dictionary = src[si]
	var id := str(inst.get("id", ""))
	var have := maxi(1, int(inst.get("count", 1)))
	var stack_max := int(DB.item(id).get("stack", 1))
	if ItemGen.is_equip(id) or stack_max <= 1:
		for k in dst.size():
			if dst[k] == null:
				dst[k] = inst
				src[si] = null
				return have
		return 0
	var want := clampi(count, 1, have)
	var left := want
	for k in dst.size():
		if left <= 0:
			break
		if typeof(dst[k]) == TYPE_DICTIONARY:
			var d: Dictionary = dst[k]
			if str(d.get("id", "")) == id and int(d.get("count", 1)) < stack_max:
				var add := mini(left, stack_max - int(d.get("count", 1)))
				d["count"] = int(d.get("count", 1)) + add
				left -= add
	for k in dst.size():
		if left <= 0:
			break
		if dst[k] == null:
			var put := mini(left, stack_max)
			dst[k] = {"id": id, "count": put}
			left -= put
	var moved := want - left
	if moved > 0:
		inst["count"] = have - moved
		if int(inst["count"]) <= 0:
			src[si] = null
	return moved


## Gộp các chồng cùng loại rồi xếp gọn: trang bị trước, phẩm chất cao trước, rồi theo id; ô trống dồn xuống cuối.
static func sort(arr: Array) -> void:
	var items: Array = []
	for s in arr:
		if typeof(s) == TYPE_DICTIONARY:
			items.append(s)
	var merged: Array = []
	for s in items:
		var inst: Dictionary = s
		var id := str(inst.get("id", ""))
		var stack_max := int(DB.item(id).get("stack", 1))
		if not ItemGen.is_equip(id) and stack_max > 1:
			var left := int(inst.get("count", 1))
			for m in merged:
				var md: Dictionary = m
				if left <= 0:
					break
				if str(md.get("id", "")) == id and int(md.get("count", 1)) < stack_max:
					var add := mini(left, stack_max - int(md.get("count", 1)))
					md["count"] = int(md.get("count", 1)) + add
					left -= add
			if left > 0:
				inst["count"] = left
				merged.append(inst)
		else:
			merged.append(inst)
	merged.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ia := str(a.get("id", ""))
		var ib := str(b.get("id", ""))
		var ea := 0 if ItemGen.is_equip(ia) else 1
		var eb := 0 if ItemGen.is_equip(ib) else 1
		if ea != eb:
			return ea < eb
		var qa := DB.quality_rank_of(a)
		var qb := DB.quality_rank_of(b)
		if qa != qb:
			return qa > qb
		if ia != ib:
			return ia < ib
		return int(a.get("count", 1)) > int(b.get("count", 1)))
	for i in arr.size():
		arr[i] = merged[i] if i < merged.size() else null
