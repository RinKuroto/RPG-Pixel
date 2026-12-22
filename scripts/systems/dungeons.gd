class_name Dungeons
extends RefCounted
## Luật phó bản (dữ liệu: data/dungeons.json, bản đồ có khối "defense" trong data/maps/*.json).
##   - Lượt vào mỗi ngày (ngày thật của máy): "free_per_day" lượt miễn phí, các lượt sau tốn Gem theo "gem_costs",
##     tối đa "max_per_day" lượt mỗi ngày. Lượt tính ngay khi vào (thoát giữa chừng vẫn mất lượt).
##   - Mỗi phó bản gồm danh sách "waves" (mỗi phần tử là một tầng / một đợt quái), chạy bởi DefenseMode.
##   - Quái được nhân chỉ số theo tầng ("scale"), nhóm quái tự khai báo trong từng đợt.


static func all() -> Dictionary:
	return DB.dungeons


static func def_of(dungeon_id: String) -> Dictionary:
	var d: Variant = DB.dungeons.get(dungeon_id, {})
	return d if typeof(d) == TYPE_DICTIONARY else {}


## id phó bản chơi trên map này ("" nếu map không phải map phó bản).
static func for_map(map_id: String) -> String:
	for id in DB.dungeons.keys():
		if str(def_of(str(id)).get("map", "")) == map_id:
			return str(id)
	return ""


static func today() -> String:
	return Bonds.today()


static func entry_cfg(dungeon_id: String) -> Dictionary:
	var e: Variant = def_of(dungeon_id).get("entry", {})
	return e if typeof(e) == TYPE_DICTIONARY else {}


static func free_per_day(dungeon_id: String) -> int:
	return maxi(0, int(entry_cfg(dungeon_id).get("free_per_day", 1)))


static func max_per_day(dungeon_id: String) -> int:
	return maxi(1, int(entry_cfg(dungeon_id).get("max_per_day", 3)))


static func runs_today(dungeon_id: String) -> int:
	return Game.pd.dungeon_runs_today(dungeon_id) if Game.pd != null else 0


static func runs_left(dungeon_id: String) -> int:
	return maxi(0, max_per_day(dungeon_id) - runs_today(dungeon_id))


## Gem phải trả cho lượt vào kế tiếp (0 = miễn phí). Lượt thứ n trong ngày (n bắt đầu từ 1): n <= free_per_day thì miễn phí,
## ngoài ra lấy gem_costs[n - free_per_day - 1] (quá cuối danh sách thì dùng phần tử cuối).
static func next_cost(dungeon_id: String) -> int:
	var extra := runs_today(dungeon_id) - free_per_day(dungeon_id)
	if extra < 0:
		return 0
	var costs: Variant = entry_cfg(dungeon_id).get("gem_costs", [])
	if typeof(costs) != TYPE_ARRAY or (costs as Array).is_empty():
		return 0
	var arr: Array = costs
	return maxi(0, int(arr[mini(extra, arr.size() - 1)]))


## "" nếu vào được, ngược lại là lý do (cấp thấp, hết lượt, thiếu Gem).
static func entry_blocker(dungeon_id: String) -> String:
	var d := def_of(dungeon_id)
	if d.is_empty() or not DB.maps.has(str(d.get("map", ""))):
		return "Phó bản chưa sẵn sàng"
	var pd := Game.pd
	if pd == null:
		return "Chưa có dữ liệu người chơi"
	if pd.level < int(d.get("min_level", 1)):
		return "Cần cấp %d" % int(d.get("min_level", 1))
	if runs_left(dungeon_id) <= 0:
		return "Hôm nay đã hết lượt (tối đa %d lượt mỗi ngày)" % max_per_day(dungeon_id)
	var cost := next_cost(dungeon_id)
	if cost > 0 and pd.gems < cost:
		return "Cần %d Gem để vào thêm" % cost
	return ""


static func waves(dungeon_id: String) -> Array:
	var w: Variant = def_of(dungeon_id).get("waves", [])
	return w if typeof(w) == TYPE_ARRAY else []


static func floor_count(dungeon_id: String) -> int:
	return waves(dungeon_id).size()


## Đợt có Boss (có nhóm quái rank "boss").
static func is_boss_wave(wave: Dictionary) -> bool:
	for raw in wave.get("groups", []):
		if str((raw as Dictionary).get("rank", "normal")) == "boss":
			return true
	return false


## Hệ số chỉ số theo tầng (floor_no bắt đầu từ 1): {"hp", "atk", "def"}.
static func scale_for(dungeon_id: String, floor_no: int) -> Dictionary:
	var sc: Variant = def_of(dungeon_id).get("scale", {})
	var s: Dictionary = sc if typeof(sc) == TYPE_DICTIONARY else {}
	var n := float(maxi(0, floor_no - 1))
	return {
		"hp": 1.0 + float(s.get("hp_per_floor", 0.0)) * n,
		"atk": 1.0 + float(s.get("atk_per_floor", 0.0)) * n,
		"def": 1.0 + float(s.get("def_per_floor", 0.0)) * n,
	}


## Chữ mô tả một phần thưởng ({exp, gold, gems, items}) để hiện trên HUD / thông báo.
static func reward_text(rw: Variant) -> String:
	if typeof(rw) != TYPE_DICTIONARY:
		return ""
	var r: Dictionary = rw
	var parts: Array = []
	if int(r.get("exp", 0)) > 0:
		parts.append("%d EXP" % int(r["exp"]))
	if int(r.get("gold", 0)) > 0:
		parts.append("%d vàng" % int(r["gold"]))
	if int(r.get("gems", 0)) > 0:
		parts.append("%d Gem" % int(r["gems"]))
	for raw in r.get("items", []):
		var e: Dictionary = raw
		parts.append("%s x%d" % [DB.item_name(str(e.get("id", ""))), int(e.get("count", 1))])
	return ", ".join(parts)


## Chữ mô tả chi phí lượt vào kế tiếp để hiện trên nút.
static func cost_text(dungeon_id: String) -> String:
	var c := next_cost(dungeon_id)
	return "miễn phí" if c <= 0 else "%d Gem" % c


## Số tầng có Boss (để hiện trong mô tả).
static func boss_floors(dungeon_id: String) -> Array:
	var out: Array = []
	var ws := waves(dungeon_id)
	for i in ws.size():
		if is_boss_wave(ws[i] as Dictionary):
			out.append(i + 1)
	return out
