class_name AutoPlay
extends RefCounted
## Auto: tự đánh, tự dùng kỹ năng, tự nhặt đồ. Cài đặt lưu THEO TỪNG NHÂN VẬT ở PlayerData.auto (khoá "auto" trong file save):
##   attack          tự chọn quái gần nhất rồi đuổi đánh (phím T bật / tắt)
##   skills          tự dùng kỹ năng TẤN CÔNG khi đang có mục tiêu trong tầm
##   skill_auto      {id kỹ năng: bool} bật / tắt từng kỹ năng. Chưa đặt thì kỹ năng tấn công = bật, buff / hồi máu = tắt.
##                   Buff và hồi máu tự dùng riêng theo ô này, không phụ thuộc "skills".
##   pickup          bật: tự đi nhặt đồ ở gần và CHỈ nhặt vật phẩm từ phẩm chất pickup_quality trở lên (vàng và Gem luôn nhặt)
##   pickup_quality  id phẩm chất thấp nhất vẫn nhặt (white, blue, ... theo data/qualities.json)
##   pickup_plain    vật phẩm không có phẩm chất (nguyên liệu, bình thuốc, quà...) có nhặt không; mặc định có
##   potion_hp / potion_mp          tự dùng bình HP / MP trong túi
##   potion_hp_pct / potion_mp_pct  dùng khi HP / MP xuống DƯỚI mức % này (người chơi đặt, 5-95; mặc định HP 50, MP 30)
## Vòng lặp chạy trong Player (_auto_tick, _auto_skills); luật nhặt đồ dùng ở LootDrop; giao diện ở AutoTab (tab Auto trong Menu).
## Thông số chỉnh trong data/config.json, khối "auto" (xem README, mục Auto).

const DEFAULT_FLAGS := {"attack": false, "skills": false, "pickup": false, "pickup_plain": true, "potion_hp": false, "potion_mp": false, "revive": false}
const DEFAULT_POTION_PCT := {"hp": 50, "mp": 30}
const PCT_MIN := 5
const PCT_MAX := 95


## Thông số trong config.json -> auto (aggro_radius, contact_radius, pickup_radius, heal_below, skill_tick, pause_after_input, loot_stuck_seconds, potion_interval).
static func num(key: String, default_value: float) -> float:
	var c: Variant = DB.cfg("auto", {})
	if c is Dictionary:
		return float((c as Dictionary).get(key, default_value))
	return default_value


static func state() -> Dictionary:
	return Game.pd.auto if Game.pd != null else {}


static func flag(key: String) -> bool:
	return bool(state().get(key, DEFAULT_FLAGS.get(key, false)))


static func set_flag(key: String, on: bool) -> void:
	if Game.pd == null:
		return
	Game.pd.auto[key] = on
	if key == "attack" and not on:
		var pl := Game.player as Player
		if pl != null and is_instance_valid(pl):
			pl.auto_chase = false  # tắt tự đánh: thôi đuổi mục tiêu hiện tại


## Có đang bật bất kỳ chức năng auto nào không (để HUD hiện chữ AUTO).
static func any_active() -> bool:
	return flag("attack") or flag("skills") or flag("pickup") or flag("potion_hp") or flag("potion_mp") or flag("revive") or _any_auto_support_skill()


static func _any_auto_support_skill() -> bool:
	for sid in skill_ids():
		var role := skill_role(str(sid))
		if (role == "buff" or role == "heal") and skill_enabled(str(sid)):
			return true
	return false


## Chữ ngắn cho HUD, ví dụ "AUTO: Đánh · Kỹ năng · Nhặt". Rỗng nếu không bật gì.
static func summary_text() -> String:
	var parts: Array = []
	if flag("attack"):
		parts.append("Đánh")
	if flag("skills"):
		parts.append("Kỹ năng")
	if _any_auto_support_skill():
		parts.append("Buff")
	if flag("pickup"):
		parts.append("Nhặt")
	if flag("potion_hp") or flag("potion_mp"):
		parts.append("Bình")
	if flag("revive"):
		parts.append("Hồi sinh")
	if parts.is_empty():
		return ""
	return "AUTO: " + " · ".join(parts)


# ------------------------------------------------------------------ bình thuốc
## Ngưỡng % (kind = "hp" hoặc "mp"): tự dùng bình khi HP / MP dưới mức này.
static func potion_pct(kind: String) -> int:
	return clampi(int(state().get("potion_%s_pct" % kind, DEFAULT_POTION_PCT.get(kind, 50))), PCT_MIN, PCT_MAX)


static func set_potion_pct(kind: String, pct: int) -> void:
	if Game.pd != null:
		Game.pd.auto["potion_%s_pct" % kind] = clampi(pct, PCT_MIN, PCT_MAX)


# ------------------------------------------------------------------ kỹ năng
## "attack" | "buff" | "heal" | "passive" | "" (không tồn tại).
static func skill_role(sid: String) -> String:
	if not DB.skills.has(sid):
		return ""
	var kind := str(DB.skills[sid].get("kind", ""))
	if kind == "passive" or kind == "buff" or kind == "heal":
		return kind
	return "attack"


static func skill_enabled(sid: String) -> bool:
	var flags: Variant = state().get("skill_auto", {})
	if flags is Dictionary and (flags as Dictionary).has(sid):
		return bool((flags as Dictionary)[sid])
	return skill_role(sid) == "attack"


static func set_skill(sid: String, on: bool) -> void:
	if Game.pd == null:
		return
	var flags: Dictionary = {}
	var cur: Variant = Game.pd.auto.get("skill_auto", {})
	if cur is Dictionary:
		flags = cur
	flags[sid] = on
	Game.pd.auto["skill_auto"] = flags


## Kỹ năng chủ động mà nhân vật đang biết (cả kỹ năng không nằm trên thanh phím 1-5): thứ tự thanh phím trước, rồi tới phần còn lại.
static func skill_ids() -> Array:
	var out: Array = []
	if Game.pd == null:
		return out
	for sid in Game.pd.hotbar():
		var key := str(sid)
		if key != "" and not out.has(key):
			out.append(key)
	for sid in Game.pd.class_skills():
		var key2 := str(sid)
		if skill_role(key2) in ["attack", "buff", "heal"] and not out.has(key2):
			out.append(key2)
	return out


# ------------------------------------------------------------------ nhặt đồ
## Hạng phẩm chất thấp nhất vẫn nhặt (theo pickup_quality). Id lạ thì coi như hạng 0.
static func min_pickup_rank() -> int:
	var q := str(state().get("pickup_quality", "white"))
	return int(DB.qualities.get(q, {}).get("rank", 0))


## Vật phẩm này có được nhặt không? Tắt auto nhặt thì nhặt hết (như cũ). Bật thì lọc theo phẩm chất.
## quality: phẩm chất của món rơi (trang bị quái rơi ra được roll phẩm chất); "" = phẩm chất mặc định của vật phẩm.
static func wants_item(item_id: String, quality: String = "") -> bool:
	if not flag("pickup"):
		return true
	var rank := DB.quality_rank(item_id, quality)
	if rank < 0:
		return flag("pickup_plain")
	return rank >= min_pickup_rank()


## Món rơi gần nhất đáng đi nhặt (trong pickup_radius, đã nằm yên, qua bộ lọc, túi còn chỗ). Chỉ khi bật auto nhặt.
## fresh = true: tính cả món vừa rơi chưa nằm yên (Player dùng để chờ nhặt xong rồi mới đi tìm quái tiếp).
static func next_loot(p: Player, fresh: bool = false) -> LootDrop:
	if not flag("pickup"):
		return null
	var best: LootDrop = null
	var best_d := num("pickup_radius", 260.0)
	for n in p.get_tree().get_nodes_in_group("loot"):
		var l := n as LootDrop
		if l == null or not l.auto_ready(fresh):
			continue
		var d := l.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = l
	return best
