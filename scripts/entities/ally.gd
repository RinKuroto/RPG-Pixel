class_name Ally
extends Pet
## Đồng hành: NPC đã được chiêu mộ (khối "bond" -> "recruit" trong data/npcs.json) đi cùng người chơi và giúp đánh quái.
## Dùng lại toàn bộ hành vi của Pet (đi theo, chọn mục tiêu, chiêu tấn công / hỗ trợ, bất tử, quái không nhắm tới),
## khác ở chỗ: hình dáng lấy từ sprite của NPC, cấp = cấp hảo hữu + 1 (chiêu mở theo "unlock_level"), sức mạnh
## nhân thêm config bond.ally_power_per_level mỗi cấp, và còn trong map khi NPC nằm trong PlayerData.active_allies.

var npc_id: String = ""
var npc_def: Dictionary = {}


func setup_ally(p_npc: String, p_master: Player, p_slot: int) -> void:
	npc_id = p_npc
	pet_id = p_npc
	npc_def = DB.npcs.get(p_npc, {})
	def = Bonds.recruit_def(p_npc)
	master = p_master
	flying = str(def.get("move", "ground")) == "fly"
	sprite_spec = npc_def.get("sprite", {})
	body_color = Color.from_string(str(npc_def.get("color", "#ffffff")), Color.WHITE)
	body_size = float(def.get("size", 10.0))
	label_color = Color(0.75, 1.0, 0.85)
	show_bars = false
	name_size = 10
	_hover = float(def.get("hover", 22.0)) if flying else 0.0
	_side = -1.0 if p_slot % 2 == 0 else 1.0
	_slot_y = float(p_slot) * 14.0
	position = p_master.global_position + Vector2(-34.0 * _side, 8.0 + _slot_y)
	if Game.pd != null:
		level = Bonds.ally_level(p_npc, Game.pd)


func display_name() -> String:
	return str(npc_def.get("name", npc_id))


func _fx_ns() -> String:
	return "npc_skills"


func _still_active(pd: PlayerData) -> bool:
	return pd.is_ally_active(npc_id)


func _current_level(pd: PlayerData) -> int:
	return Bonds.ally_level(npc_id, pd)


func _skills() -> Array:
	var out: Array = []
	var raw: Variant = def.get("skills", [])
	if typeof(raw) == TYPE_ARRAY:
		for s in raw:
			out.append(s)
	return out


func _attack_value() -> float:
	return master.get_attack() * float(def.get("atk_ratio", 0.5)) * Bonds.ally_power(level)


## Hình tạm khi NPC chưa có sprite: thân + đầu người giống NPC đứng yên.
func _draw_placeholder() -> void:
	var c := body_color
	if flash_timer > 0.0:
		c = c.lerp(Color.WHITE, 0.7)
	var step := sin(anim_time * 10.0) * 1.5 if moving else 0.0
	draw_rect(Rect2(-8, -19 + step * 0.3, 16, 19), c.darkened(0.4))
	draw_rect(Rect2(-7, -18 + step * 0.3, 14, 17), c)
	draw_circle(Vector2(0, -24), 7.0, Color(0.95, 0.8, 0.65))
	if facing != 3:
		var perp := Vector2(-face_vec.y, face_vec.x)
		for s in [-1.0, 1.0]:
			var p: Vector2 = Vector2(0, -25) + face_vec * 2.5 + perp * (2.6 * s)
			draw_circle(p, 1.2, Color.BLACK)
