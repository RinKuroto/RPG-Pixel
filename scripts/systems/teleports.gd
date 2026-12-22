class_name Teleports
extends RefCounted
## Đá dịch chuyển: một dạng NPC (khối "teleport" trong data/npcs.json). Bấm vào đá thì ghi nhớ map đó, rồi hiện bảng
## các map có đá mà người chơi từng chạm vào; chọn một map để dịch chuyển tới (trả một ít vàng).
##   - Khoá ghi nhớ là id MAP (PlayerData.teleports), nên một NPC "đá" dùng chung cho được nhiều map.
##   - Điểm đến của một map là viên đá ĐẦU TIÊN trong danh sách "npcs" của map đó; người chơi hạ cánh ở ô trống cạnh đá.
##   - Phí = config.teleport.fee_base + fee_per_level x cấp người chơi; đá có "fee" riêng thì dùng số đó (0 = miễn phí).
##   - Không dùng được ở map phó bản (khối "defense") hay khi đang trong lượt phó bản.
## Khối "teleport" của NPC: {"area": tên khu vực hiện trong bảng (mặc định = tên map), "fee": phí riêng, "order": thứ tự trong bảng}.

const SPAWN_ID := "@stone"  ## spawn đặc biệt: world.gd đặt người chơi cạnh viên đá của map


static func cfg() -> Dictionary:
	var c: Variant = DB.cfg("teleport", {})
	return c if typeof(c) == TYPE_DICTIONARY else {}


## NPC (hoặc định nghĩa NPC) này có phải đá dịch chuyển không.
static func is_stone(def: Dictionary) -> bool:
	return typeof(def.get("teleport")) == TYPE_DICTIONARY


static func _block(def: Dictionary) -> Dictionary:
	var b: Variant = def.get("teleport", {})
	return b if typeof(b) == TYPE_DICTIONARY else {}


## Viên đá đầu tiên của map: {"npc": id NPC, "pos": [x, y]}; rỗng nếu map không có đá.
static func stone_in_map(map_id: String) -> Dictionary:
	var md: Dictionary = DB.maps.get(map_id, {})
	for n in md.get("npcs", []):
		if is_stone(DB.npcs.get(str(n.get("id", "")), {})):
			return {"npc": str(n["id"]), "pos": n["pos"]}
	return {}


## Map này có cho dịch chuyển tới không: có đá và không phải map phó bản (khối "defense").
static func is_destination(map_id: String) -> bool:
	var md: Dictionary = DB.maps.get(map_id, {})
	return not md.is_empty() and not md.has("defense") and not stone_in_map(map_id).is_empty()


## Id mọi map có thể dịch chuyển tới, theo thứ tự trong bảng: "order" của đá, rồi cấp quái trung bình (làng không quái lên đầu), rồi tên.
static func all_maps() -> Array:
	var keyed: Array = []
	for mid in DB.maps.keys():
		var id := str(mid)
		if not is_destination(id):
			continue
		var st := stone_in_map(id)
		var order := float(_block(DB.npcs.get(str(st.get("npc", "")), {})).get("order", 0))
		keyed.append([order, _avg_level(id), area_name(id), id])
	keyed.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] < b[0]
		if a[1] != b[1]:
			return a[1] < b[1]
		return str(a[2]) < str(b[2]))
	var out: Array = []
	for k in keyed:
		out.append(str(k[3]))
	return out


static func _levels(map_id: String) -> Array:
	var out: Array = []
	for s in DB.maps.get(map_id, {}).get("spawners", []):
		var mon: Dictionary = DB.monsters.get(str(s.get("monster", "")), {})
		if not mon.is_empty():
			out.append(int(mon.get("level", 1)))
	return out


static func _avg_level(map_id: String) -> float:
	var lv := _levels(map_id)
	if lv.is_empty():
		return 0.0
	var sum := 0.0
	for v in lv:
		sum += float(v)
	return sum / float(lv.size())


## Dòng phụ trong bảng: "An toàn" hoặc "Quái Lv.1 - 5" (theo các bãi quái của map).
static func info_text(map_id: String) -> String:
	var md: Dictionary = DB.maps.get(map_id, {})
	var lv := _levels(map_id)
	if lv.is_empty():
		return "An toàn" if bool(md.get("safe", false)) else "Không có quái"
	var lo: int = lv.min()
	var hi: int = lv.max()
	var txt := "Quái Lv.%d" % lo if lo == hi else "Quái Lv.%d - %d" % [lo, hi]
	return "An toàn" if bool(md.get("safe", false)) else txt


static func area_name(map_id: String) -> String:
	var st := stone_in_map(map_id)
	var area := str(_block(DB.npcs.get(str(st.get("npc", "")), {})).get("area", ""))
	if area != "":
		return area
	return str(DB.maps.get(map_id, {}).get("name", map_id))


# ------------------------------------------------------------------ ghi nhớ
static func is_known(map_id: String) -> bool:
	return Game.pd != null and map_id in Game.pd.teleports


## Ghi nhớ đá của map. Trả về true nếu là lần đầu (có báo trên nhật ký).
static func discover(map_id: String) -> bool:
	var pd := Game.pd
	if pd == null or not is_destination(map_id) or map_id in pd.teleports:
		return false
	pd.teleports.append(map_id)
	Game.msg("Đã ghi nhớ đá dịch chuyển: %s" % area_name(map_id), Color(0.55, 0.9, 1.0))
	return true


## Mở khoá mọi đá dịch chuyển (GM). Trả về số đá mới mở.
static func discover_all() -> int:
	var n := 0
	var pd := Game.pd
	if pd == null:
		return 0
	for mid in all_maps():
		if not (mid in pd.teleports):
			pd.teleports.append(mid)
			n += 1
	return n


static func known_maps() -> Array:
	var out: Array = []
	for mid in all_maps():
		if is_known(mid):
			out.append(mid)
	return out


## Số đá chưa khám phá (hiện ở cuối bảng để người chơi biết còn nơi để tìm).
static func unknown_count() -> int:
	return all_maps().size() - known_maps().size()


# ------------------------------------------------------------------ phí và điều kiện
## Phí dịch chuyển tới map đó (vàng).
static func fee(map_id: String) -> int:
	var st := stone_in_map(map_id)
	var b := _block(DB.npcs.get(str(st.get("npc", "")), {}))
	if b.has("fee"):
		return maxi(0, int(b["fee"]))
	var lv := Game.pd.level if Game.pd != null else 1
	return maxi(0, int(cfg().get("fee_base", 10)) + int(cfg().get("fee_per_level", 3)) * lv)


## Lý do không dùng được đá dịch chuyển lúc này ("" = dùng được).
static func blocker() -> String:
	if Game.world != null and Game.world.get("defense") != null:
		return "Không thể dùng đá dịch chuyển trong phó bản."
	if not Game.dungeon_run.is_empty():
		return "Không thể dùng đá dịch chuyển khi đang trong lượt phó bản."
	return ""


## Danh sách điểm đến đã biết: [{map, name, info, fee, here}].
static func destinations() -> Array:
	var here := str(Game.world.get_map_id()) if Game.world != null else ""
	var out: Array = []
	for mid in known_maps():
		out.append({"map": mid, "name": area_name(mid), "info": info_text(mid), "fee": fee(mid), "here": mid == here})
	return out


## Dịch chuyển tới map: kiểm tra điều kiện, trừ phí rồi chuyển map. Trả về true nếu đi được.
static func travel(map_id: String) -> bool:
	var pd := Game.pd
	if pd == null:
		return false
	var why := blocker()
	if why != "":
		Game.msg(why, Color(1.0, 0.6, 0.5))
		return false
	if not is_known(map_id) or not is_destination(map_id):
		Game.msg("Bạn chưa khám phá đá dịch chuyển ở đó.", Color(1.0, 0.6, 0.5))
		return false
	if Game.world != null and str(Game.world.get_map_id()) == map_id:
		Game.msg("Bạn đang ở khu vực này rồi.", Color(1.0, 0.6, 0.5))
		return false
	var cost := fee(map_id)
	if not pd.spend_gold(cost):
		Game.msg("Không đủ vàng: cần %d vàng." % cost, Color(1.0, 0.6, 0.5))
		return false
	if Game.hud != null:
		Game.hud.close_all_panels()
	Game.msg("Dịch chuyển tới %s (-%d vàng)" % [area_name(map_id), cost], Color(0.55, 0.9, 1.0))
	Game.change_map(map_id, SPAWN_ID)
	return true
