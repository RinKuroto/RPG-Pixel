class_name ItemEffects
extends RefCounted
## Hiệu ứng của vật phẩm tiêu thụ (type "consumable" trong items.json, khối "effect"). Hướng dẫn đầy đủ: README, mục "Hiệu ứng vật phẩm tiêu thụ".
##   "hp": 50, "mp": 30                         hồi máu / mana
##   "hunger": 40                               hồi điểm đói
##   "cooldown": 4                              thời gian hồi (giây) sau khi dùng đồ hồi HP / MP; bỏ trống = lấy ở config.json -> potion_cooldown
##   "buff": {"kind": "exp", "amount": 1.0, "duration": 1800}   hiệu ứng theo thời gian (hoặc một danh sách nhiều buff)
##   "revive": true  hoặc  {"hp": 0.5, "mp": 0.5, "invincible": 3}   hồi sinh ngay tại chỗ gục (tự dùng khi gục)
## Các loại buff (kind): exp (nhân EXP hạ quái), damage (cộng sát thương gây ra), guard (giảm sát thương nhận vào),
## luck (tăng tỉ lệ rơi đồ phẩm cao). amount là phần cộng thêm: 1.0 = +100% (EXP x2), 0.3 = +30%.

const KIND_ORDER := ["exp", "damage", "guard", "luck"]
const KINDS := {
	"exp": {"name": "Kinh nghiệm", "short": "EXP", "color": "#ffd24d"},
	"damage": {"name": "Sát thương", "short": "Sát thương", "color": "#ff7a5c"},
	"guard": {"name": "Giảm sát thương nhận", "short": "Giáp", "color": "#6fb4ff"},
	"luck": {"name": "May mắn", "short": "May mắn", "color": "#7dff9a"},
}


## Khối config.json -> "item_effects" (luck_min_rank, revive_hp, revive_mp, revive_invincible, revive_prompt_seconds).
static func config() -> Dictionary:
	var raw: Variant = DB.cfg("item_effects", {})
	if raw is Dictionary:
		var d: Dictionary = raw
		return d
	return {}


static func effect_of(def: Dictionary) -> Dictionary:
	var raw: Variant = def.get("effect", {})
	if raw is Dictionary:
		var d: Dictionary = raw
		return d
	return {}


## Thời gian hồi mặc định (giây) khi config.json không khai potion_cooldown.
const DEFAULT_POTION_CD := 4.0


## Nhóm hồi chiêu ("hp" / "mp") của một vật phẩm tiêu thụ: đồ hồi máu thuộc nhóm "hp", hồi mana thuộc "mp" (hồi cả hai thì cả hai nhóm).
static func cooldown_groups(def: Dictionary) -> Array:
	var eff := effect_of(def)
	var out: Array = []
	if float(eff.get("hp", 0)) > 0.0:
		out.append("hp")
	if float(eff.get("mp", 0)) > 0.0:
		out.append("mp")
	return out


## Thời gian hồi (giây) của nhóm group sau khi dùng: effect.cooldown nếu có, không thì config.potion_cooldown.<nhóm>.
## Đồ ăn (có hồi điểm đói) mặc định không hồi chiêu, trừ khi tự khai effect.cooldown.
static func cooldown_of(def: Dictionary, group: String) -> float:
	var eff := effect_of(def)
	if eff.has("cooldown"):
		return maxf(0.0, float(eff["cooldown"]))
	if float(eff.get("hunger", 0.0)) > 0.0:
		return 0.0
	var raw: Variant = DB.cfg("potion_cooldown", {})
	if raw is Dictionary:
		var d: Dictionary = raw
		return maxf(0.0, float(d.get(group, DEFAULT_POTION_CD)))
	return DEFAULT_POTION_CD


## Danh sách buff hợp lệ của một khối effect: [{kind, amount, duration}].
static func buffs_of(effect: Dictionary) -> Array:
	var out: Array = []
	var raw: Variant = effect.get("buff", null)
	var list: Array = []
	if raw is Dictionary:
		list.append(raw)
	elif raw is Array:
		list = raw
	for b in list:
		if b is Dictionary:
			var bd: Dictionary = b
			var kind := str(bd.get("kind", ""))
			if KINDS.has(kind) and float(bd.get("amount", 0.0)) > 0.0 and float(bd.get("duration", 0.0)) > 0.0:
				out.append({"kind": kind, "amount": float(bd.get("amount", 0.0)), "duration": float(bd.get("duration", 0.0))})
	return out


static func is_revive(def: Dictionary) -> bool:
	var r: Variant = effect_of(def).get("revive", null)
	if r is Dictionary:
		return true
	return r is bool and bool(r)


## Tham số hồi sinh: {hp, mp (phần trăm tối đa 0..1), invincible (giây bất tử sau khi hồi sinh)}.
static func revive_params(def: Dictionary) -> Dictionary:
	var cfg := config()
	var hp := float(cfg.get("revive_hp", 0.5))
	var mp := float(cfg.get("revive_mp", 0.5))
	var inv := float(cfg.get("revive_invincible", 3.0))
	var r: Variant = effect_of(def).get("revive", null)
	if r is Dictionary:
		var rd: Dictionary = r
		hp = float(rd.get("hp", hp))
		mp = float(rd.get("mp", mp))
		inv = float(rd.get("invincible", inv))
	return {"hp": clampf(hp, 0.01, 1.0), "mp": clampf(mp, 0.0, 1.0), "invincible": maxf(0.0, inv)}


## Phẩm chất tối thiểu được coi là "đồ xịn" cho buff may mắn (config item_effects.luck_min_rank, mặc định 2 = Vàng).
static func luck_min_rank() -> int:
	return int(config().get("luck_min_rank", 2))


static func luck_rank_name() -> String:
	var want := luck_min_rank()
	for q in DB.qualities.keys():
		var qd: Dictionary = DB.qualities[q]
		if int(qd.get("rank", -1)) == want:
			return str(qd.get("name", q))
	return "hạng %d" % want


static func color_of(kind: String) -> Color:
	return Color.from_string(str(KINDS.get(kind, {}).get("color", "#ffffff")), Color.WHITE)


static func kind_name(kind: String) -> String:
	return str(KINDS.get(kind, {}).get("name", kind))


static func _num(v: float) -> String:
	if absf(v - roundf(v)) < 0.001:
		return str(int(roundf(v)))
	return str(snappedf(v, 0.01))


## "30 phút", "45 giây", "1 giờ 30 phút".
static func duration_text(sec: float) -> String:
	var s := maxi(1, int(roundf(sec)))
	if s < 60:
		return "%d giây" % s
	if s < 3600:
		var m := floori(float(s) / 60.0)
		var r := s - m * 60
		return "%d phút" % m if r == 0 else "%d phút %d giây" % [m, r]
	var h := floori(float(s) / 3600.0)
	var mm := floori(float(s - h * 3600) / 60.0)
	return "%d giờ" % h if mm == 0 else "%d giờ %d phút" % [h, mm]


## Thời gian còn lại dạng đồng hồ: "28:10" hoặc "1:05:00".
static func clock_text(sec: float) -> String:
	var s := maxi(0, int(ceilf(sec)))
	if s >= 3600:
		var h := floori(float(s) / 3600.0)
		var m := floori(float(s - h * 3600) / 60.0)
		return "%d:%02d:%02d" % [h, m, s - h * 3600 - m * 60]
	var mi := floori(float(s) / 60.0)
	return "%d:%02d" % [mi, s - mi * 60]


## Mô tả ngắn của một buff, không kèm thời gian: "Kinh nghiệm x2", "Sát thương gây ra +30%"...
static func buff_text(kind: String, amount: float) -> String:
	match kind:
		"exp":
			return "Kinh nghiệm hạ quái x%s" % _num(1.0 + amount)
		"damage":
			return "Sát thương gây ra +%s%%" % _num(amount * 100.0)
		"guard":
			return "Sát thương nhận vào -%s%%" % _num(minf(amount, 0.9) * 100.0)
		"luck":
			return "May mắn: tỉ lệ rơi đồ phẩm %s trở lên +%s%%" % [luck_rank_name(), _num(amount * 100.0)]
	return kind


## Nhãn cực ngắn trên icon buff ở HUD: "x2", "+30%", "-30%", "+50%".
static func tag_text(kind: String, amount: float) -> String:
	match kind:
		"exp":
			return "x%s" % _num(1.0 + amount)
		"damage", "luck":
			return "+%s%%" % _num(amount * 100.0)
		"guard":
			return "-%s%%" % _num(minf(amount, 0.9) * 100.0)
	return ""


## Chữ rất ngắn cho HUD: "EXP x2", "Sát thương +30%", "Nhận sát thương -30%", "May mắn +50%".
static func short_text(kind: String, amount: float) -> String:
	match kind:
		"exp":
			return "EXP x%s" % _num(1.0 + amount)
		"damage":
			return "Sát thương +%s%%" % _num(amount * 100.0)
		"guard":
			return "Nhận sát thương -%s%%" % _num(minf(amount, 0.9) * 100.0)
		"luck":
			return "May mắn +%s%%" % _num(amount * 100.0)
	return kind


## Các dòng mô tả hiệu ứng (ngoài hồi máu / mana đã có trong desc): [{text, color}]. Dùng cho tooltip và bảng cửa hàng.
static func lines(def: Dictionary) -> Array:
	var out: Array = []
	var eff := effect_of(def)
	for b in buffs_of(eff):
		var bd: Dictionary = b
		out.append({"text": "%s trong %s" % [buff_text(str(bd["kind"]), float(bd["amount"])), duration_text(float(bd["duration"]))],
				"color": color_of(str(bd["kind"]))})
	var hunger := float(eff.get("hunger", 0.0))
	if hunger > 0.0:
		out.append({"text": "Hồi %s điểm đói" % _num(hunger), "color": Color(1.0, 0.8, 0.5)})
	var cd := 0.0
	for g in cooldown_groups(def):
		cd = maxf(cd, cooldown_of(def, str(g)))
	if cd > 0.0:
		out.append({"text": "Hồi chiêu: %s giây" % _num(cd), "color": Color(0.75, 0.85, 1.0)})
	if is_revive(def):
		var rp := revive_params(def)
		out.append({"text": "Tự động hồi sinh ngay tại chỗ khi gục ngã (hồi %d%% máu)" % int(round(float(rp["hp"]) * 100.0)), "color": Color(1.0, 0.9, 0.5)})
	return out


## Có hiệu ứng nào mà hàm này quản lý (buff / đói / hồi sinh) không?
static func has_special(def: Dictionary) -> bool:
	var eff := effect_of(def)
	return not buffs_of(eff).is_empty() or float(eff.get("hunger", 0.0)) > 0.0 or is_revive(def)
