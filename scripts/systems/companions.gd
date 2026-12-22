class_name Companions
extends RefCounted
## Luật chung của thú cưng (data/pets.json) và thú cưỡi (data/mounts.json); thông số chung ở config.json -> "pets".
## Thú cưng: đi theo người chơi, tự đánh quái và hỗ trợ bằng chiêu thức riêng (xem Pet). Có hai kiểu di chuyển:
## "ground" (đi bộ, bị tường chặn) và "fly" (bay lượn, bay qua mọi vật cản). Thú cưng lên cấp bằng EXP chia từ quái bị hạ.
## Thú cưỡi: cưỡi lên để chạy nhanh hơn (đánh thường / dùng kỹ năng sẽ tự xuống thú).

const KIND_NAMES := {"ground": "Mặt đất", "fly": "Bay"}
const ATTACK_KINDS := ["strike", "bolt", "nova"]  ## chiêu tấn công của thú cưng
const SUPPORT_KINDS := ["heal", "mana", "buff"]  ## chiêu hỗ trợ chủ nhân
const BUFF_STATS := ["atk", "def", "speed"]
const STAT_NAMES := {"atk": "tấn công", "def": "phòng thủ", "speed": "tốc độ chạy"}


static func cfg() -> Dictionary:
	var c: Variant = DB.cfg("pets", {})
	return c if typeof(c) == TYPE_DICTIONARY else {}


static func pet_def(pet_id: String) -> Dictionary:
	return DB.pets.get(pet_id, {})


static func mount_def(mount_id: String) -> Dictionary:
	return DB.mounts.get(mount_id, {})


static func is_flying(pet_id: String) -> bool:
	return str(pet_def(pet_id).get("move", "ground")) == "fly"


static func move_name(pet_id: String) -> String:
	return str(KIND_NAMES.get(str(pet_def(pet_id).get("move", "ground")), "Mặt đất"))


static func max_level() -> int:
	return int(cfg().get("max_level", 30))


## EXP cần để thú cưng từ cấp level lên cấp kế tiếp (0 nếu đã tối đa).
static func exp_to_next(level: int) -> int:
	if level >= max_level():
		return 0
	return int(float(cfg().get("exp_base", 60)) * pow(float(level), float(cfg().get("exp_power", 1.5))))


## Hệ số sức mạnh theo cấp thú cưng: nhân vào sát thương.
static func power_mult(level: int) -> float:
	return 1.0 + float(cfg().get("power_per_level", 0.06)) * float(maxi(0, level - 1))


## Hệ số của chiêu hỗ trợ (hồi máu, buff...) theo cấp thú cưng, tăng chậm hơn sát thương.
static func support_mult(level: int) -> float:
	return 1.0 + float(cfg().get("support_per_level", 0.02)) * float(maxi(0, level - 1))


static func skills_of(pet_id: String) -> Array:
	var out: Array = []
	for s in pet_def(pet_id).get("skills", []):
		out.append(s)
	return out


static func skill_unlocked(sk: Dictionary, level: int) -> bool:
	return level >= int(sk.get("unlock_level", 1))


static func mount_speed_pct(mount_id: String) -> float:
	return float(mount_def(mount_id).get("speed_pct", 0.0))


## Sát thương một đòn của thú cưng ở hệ số mult, tính từ tấn công hiện tại của chủ.
static func pet_attack(owner_attack: float, pet_id: String, level: int) -> float:
	return owner_attack * float(pet_def(pet_id).get("atk_ratio", 0.4)) * power_mult(level)


## Mô tả ngắn các con số của một chiêu ở cấp thú cưng level (dùng cho giao diện).
static func skill_text(sk: Dictionary, level: int) -> String:
	var parts: PackedStringArray = []
	var sp := support_mult(level)
	match str(sk.get("kind", "")):
		"strike":
			parts.append("Sát thương %d%%" % int(round(float(sk.get("mult", 1.0)) * 100.0)))
		"bolt":
			parts.append("Sát thương %d%%, tầm %d" % [int(round(float(sk.get("mult", 1.0)) * 100.0)), int(sk.get("range", 160))])
		"nova":
			parts.append("Sát thương %d%%, bán kính %d" % [int(round(float(sk.get("mult", 1.0)) * 100.0)), int(sk.get("radius", 70))])
		"heal":
			parts.append("Hồi %d%% HP khi dưới %d%%" % [int(round(float(sk.get("heal_pct", 0.1)) * sp * 100.0)), int(round(float(sk.get("hp_below", 0.6)) * 100.0))])
		"mana":
			parts.append("Hồi %d%% MP khi dưới %d%%" % [int(round(float(sk.get("mana_pct", 0.1)) * sp * 100.0)), int(round(float(sk.get("mp_below", 0.4)) * 100.0))])
		"buff":
			parts.append("+%d%% %s trong %s giây" % [int(round(float(sk.get("amount", 0.1)) * sp * 100.0)),
					str(STAT_NAMES.get(str(sk.get("stat", "atk")), "tấn công")), UIKit.num(float(sk.get("duration", 10.0)))])
	if float(sk.get("slow", 0.0)) > 0.0:
		parts.append("làm chậm %d%%" % int(round(float(sk["slow"]) * 100.0)))
	parts.append("hồi chiêu %s giây" % UIKit.num(float(sk.get("cooldown", 10.0))))
	return ", ".join(parts)
