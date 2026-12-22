class_name NPC
extends Node2D
## NPC đứng yên: nói chuyện, giao / trả nhiệm vụ, mở cửa hàng, tặng quà / cảnh riêng / mời đi cùng (khối "bond").
## Dữ liệu trong data/npcs.json. Dấu "!" = có nhiệm vụ mới, "?" = có thể trả nhiệm vụ, trái tim hồng = có cảnh riêng mới.

var npc_id: String = ""
var def: Dictionary = {}
var sprite_spec: Dictionary = {}
var color: Color = Color.WHITE
var is_stone: bool = false  ## đá dịch chuyển (NPC có khối "teleport"), xem Teleports
var is_chest: bool = false  ## rương đồ (NPC có khối "storage"), xem Storage
var transformed: bool = false  ## đang hóa thành Boss (NPC ẩn đi, không tương tác được), xem NpcForm / World.npc_transform
var targeted: bool = false  ## đang được người chơi chọn (click một lần): vẽ vòng chọn dưới chân, Player.select_npc đặt
var _t: float = 0.0
var _open_t: float = 0.0  ## rương đồ: giây từ lúc bảng Kho đồ mở (để phát hoạt ảnh "open"), 0 = đang đóng


func setup(p_id: String, pos: Vector2) -> void:
	npc_id = p_id
	def = DB.npcs.get(p_id, {})
	sprite_spec = def.get("sprite", {})
	color = Color.from_string(str(def.get("color", "#ffffff")), Color.WHITE)
	is_stone = Teleports.is_stone(def)
	is_chest = Storage.is_chest(def)
	position = pos


func _ready() -> void:
	add_to_group("npcs")


func _process(delta: float) -> void:
	_t += delta
	if is_chest:
		_open_t = _open_t + delta if _panel_open() else 0.0
	queue_redraw()


## NPC đang nói chuyện với người chơi không (bảng hội thoại mở với chính NPC này): để phát hoạt ảnh "talk".
func _is_talking() -> bool:
	var hud: Variant = Game.hud
	if hud == null:
		return false
	var dp: Variant = hud.get("dialogue_panel")
	return dp != null and bool(dp.visible) and dp.npc == self


## Trạng thái hoạt ảnh của sprite lúc này: talk (đang nói chuyện), open (rương đồ đang mở), active (đá dịch chuyển đã chạm), "" = idle.
func _anim_state() -> String:
	if is_chest and _open_t > 0.0:
		return "open"
	if is_stone and Game.world != null and Teleports.is_known(Game.world.get_map_id()):
		return "active"
	if _is_talking():
		return "talk"
	return ""


## Hướng nhìn: mặc định luôn nhìn xuống; khối sprite có "face_player": true thì quay về phía người chơi khi họ đứng trong "face_range" (mặc định 160 px).
func _facing_dir() -> int:
	if not bool(sprite_spec.get("face_player", false)):
		return 0
	var p := Game.player
	if p == null or not is_instance_valid(p):
		return 0
	var v := p.global_position - global_position
	if v.length() > float(sprite_spec.get("face_range", 160.0)):
		return 0
	return Assets.dir_from_vector(v, 0)


## Hóa thành Boss (on = true): ẩn NPC, bỏ khỏi nhóm tương tác và bỏ chọn. on = false: NPC hiện lại.
func set_transformed(on: bool) -> void:
	transformed = on
	visible = not on
	if on:
		targeted = false
		if is_in_group("npcs"):
			remove_from_group("npcs")
		var p := Game.player as Player
		if p != null and p.selected_npc == self:
			p.selected_npc = null
		if p != null and p.pending_npc == self:
			p.pending_npc = null
	elif not is_in_group("npcs"):
		add_to_group("npcs")


func display_name() -> String:
	return str(def.get("name", npc_id))


func center_pos() -> Vector2:
	return global_position + Vector2(0, -16)


func head_height() -> float:
	if sprite_spec.has("frame_h"):
		return float(sprite_spec["frame_h"]) * float(sprite_spec.get("scale", 1.0))
	return 44.0 if is_stone else (34.0 if is_chest else 30.0)


## "?" nếu có nhiệm vụ làm xong chờ trả, "!" nếu có nhiệm vụ mới, "" nếu không có gì.
func quest_marker() -> String:
	var pd := Game.pd
	if pd == null:
		return ""
	var marker := ""
	for qid in def.get("quests", []):
		if pd.quest_complete(qid):
			return "?"
		if pd.quest_available(qid):
			marker = "!"
	return marker


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.28))
	if targeted:
		# vòng chọn NPC (xanh lá, nhấp nháy nhẹ) để phân biệt với vòng đỏ của quái
		var pulse := 0.8 + 0.2 * sin(_t * 6.0)
		var ring_tex := Assets.tex("misc/ring_target_npc")  # ảnh vòng chọn do bạn vẽ (vòng tròn nhìn từ trên xuống)
		if ring_tex != null:
			draw_texture_rect(ring_tex, Rect2(-20.0, -20.0, 40.0, 40.0), false, Color(1, 1, 1, 0.95 * pulse))
		else:
			draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 28, Color(0.5, 1.0, 0.6, 0.95 * pulse), 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var st := _anim_state()
	var drawn := Assets.draw_entity(self, sprite_spec, _facing_dir(), _t, false, st, _open_t if st == "open" else _t)
	if is_stone:
		_draw_stone(drawn)
	elif is_chest:
		_draw_chest(drawn)
	elif not drawn:
		# hình tạm: thân hình thang + đầu tròn
		draw_rect(Rect2(-9, -20, 18, 20), color.darkened(0.4))
		draw_rect(Rect2(-8, -19, 16, 18), color)
		draw_circle(Vector2(0, -26), 8.0, Color(0.95, 0.8, 0.65))
		draw_circle(Vector2(-3, -27), 1.3, Color.BLACK)
		draw_circle(Vector2(3, -27), 1.3, Color.BLACK)

	var font := Assets.font()
	var top := -head_height() - 6.0
	var nm := display_name()
	var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var tp := Vector2(-w * 0.5, top - 2.0)
	draw_string(font, tp + Vector2(1, 1), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.8))
	draw_string(font, tp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.9, 1.0) if is_stone else (Color(1.0, 0.85, 0.45) if is_chest else Color(0.75, 1.0, 0.75)))

	if Game.pd != null and Bonds.has_bond(npc_id) and Bonds.has_new_scene(npc_id, Game.pd):
		# trái tim hồng: có cảnh riêng mới mở, bấm vào NPC để xem
		_draw_heart(Vector2(-14.0 if quest_marker() != "" else 0.0, top - 6.0 + sin(_t * 4.0) * 2.0))
	var marker := quest_marker()
	if marker != "":
		var bob := sin(_t * 5.0) * 2.5
		var marker_tex := Assets.tex("misc/marker_quest_new" if marker == "!" else "misc/marker_quest_done")  # ảnh dấu do bạn vẽ
		if marker_tex != null:
			draw_texture_rect(marker_tex, Rect2(-12.0, top - 38.0 + bob, 24.0, 24.0), false)
		else:
			var mc := Color(1.0, 0.9, 0.2) if marker == "!" else Color(0.5, 1.0, 0.5)
			var mp := Vector2(-4, top - 12.0 + bob)
			draw_string(font, mp + Vector2(1, 1), marker, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0, 0, 0, 0.8))
			draw_string(font, mp, marker, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, mc)


## Đá dịch chuyển: vòng sáng dưới đất + (nếu chưa có sprite) cột đá khắc ký tự. Chưa chạm vào thì ký tự tối, chạm rồi thì sáng và có đốm sáng bay lên.
func _draw_stone(has_sprite: bool) -> void:
	var known := Teleports.is_known(Game.world.get_map_id()) if Game.world != null else false
	var glow := color if known else Color(0.45, 0.5, 0.6)
	var pulse := 0.65 + 0.35 * sin(_t * 2.4)
	# vòng sáng dưới chân (ép dẹt cho ra góc nhìn từ trên)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_arc(Vector2.ZERO, 17.0 + (1.5 * pulse if known else 0.0), 0.0, TAU, 32, Color(glow.r, glow.g, glow.b, 0.35 + 0.35 * pulse if known else 0.25), 2.0)
	if known:
		draw_arc(Vector2.ZERO, 11.0, _t * 1.5, _t * 1.5 + TAU * 0.6, 20, Color(glow.r, glow.g, glow.b, 0.55), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not has_sprite:
		var dark := PackedVector2Array([Vector2(-11, 0), Vector2(-9, -28), Vector2(0, -40), Vector2(9, -28), Vector2(11, 0)])
		draw_colored_polygon(dark, Color(0.30, 0.32, 0.40))
		draw_colored_polygon(PackedVector2Array([Vector2(-11, 0), Vector2(-9, -28), Vector2(0, -40), Vector2(0, 0)]), Color(0.40, 0.42, 0.52))
		draw_polyline(PackedVector2Array([Vector2(-11, 0), Vector2(-9, -28), Vector2(0, -40), Vector2(9, -28), Vector2(11, 0), Vector2(-11, 0)]), Color(0.14, 0.15, 0.2), 1.5)
		# ký tự khắc: mũi nhọn + thanh dọc + gạch ngang
		var rc := Color(glow.r, glow.g, glow.b, (0.55 + 0.45 * pulse) if known else 0.45)
		draw_polyline(PackedVector2Array([Vector2(-5, -17), Vector2(0, -29), Vector2(5, -17)]), rc, 2.0)
		draw_line(Vector2(0, -29), Vector2(0, -8), rc, 2.0)
		draw_line(Vector2(-4, -13), Vector2(4, -13), rc, 2.0)
	if known:
		# đốm sáng bay lên quanh đá
		for i in 4:
			var ph := fmod(_t * 0.6 + float(i) * 0.25, 1.0)
			var a := _t * 1.3 + float(i) * TAU / 4.0
			var p := Vector2(cos(a) * 13.0, -6.0 - ph * 38.0)
			draw_circle(p, 1.6, Color(glow.r, glow.g, glow.b, 1.0 - ph))


## Rương đồ: nếu chưa có sprite thì vẽ rương gỗ có đai và khóa (màu đai lấy từ "color" của NPC).
## Khi bảng Kho đồ đang mở với chính rương này thì nắp dựng lên và ánh sáng lọt ra.
func _draw_chest(has_sprite: bool) -> void:
	if has_sprite:
		return
	var open := _panel_open()
	var wood := Color(0.52, 0.33, 0.16)
	var dark := Color(0.2, 0.12, 0.06)
	var band := color
	if open:
		# nắp dựng lên phía sau thân rương
		draw_colored_polygon(PackedVector2Array([Vector2(-14, -14), Vector2(-12, -30), Vector2(12, -30), Vector2(14, -14)]), dark)
		draw_colored_polygon(PackedVector2Array([Vector2(-12, -15), Vector2(-10.5, -28.5), Vector2(10.5, -28.5), Vector2(12, -15)]), wood.darkened(0.15))
	draw_rect(Rect2(-14, -14, 28, 14), dark)
	draw_rect(Rect2(-13, -13, 26, 12), wood)
	draw_rect(Rect2(-13, -8, 26, 2), band.darkened(0.2))
	draw_rect(Rect2(-13, -13, 3, 12), band.darkened(0.3))
	draw_rect(Rect2(10, -13, 3, 12), band.darkened(0.3))
	if open:
		var glow := 0.55 + 0.25 * sin(_t * 5.0)
		draw_rect(Rect2(-12, -15, 24, 3), Color(band.r, band.g, band.b, 0.9))
		draw_circle(Vector2(0, -19), 11.0, Color(band.r, band.g, band.b, 0.2 * glow))
	else:
		draw_rect(Rect2(-14, -24, 28, 11), dark)
		draw_rect(Rect2(-13, -23, 26, 9), wood.lightened(0.1))
		draw_rect(Rect2(-13, -19, 26, 2), band.darkened(0.2))
		draw_rect(Rect2(-3, -17, 6, 6), dark)
		draw_rect(Rect2(-2, -16, 4, 4), band)


## Bảng Kho đồ đang mở với chính NPC này không (để vẽ nắp rương mở).
func _panel_open() -> bool:
	var hud: Variant = Game.hud
	if hud == null:
		return false
	var sp: Variant = hud.get("storage_panel")
	return sp != null and bool(sp.visible) and sp.npc == self


func _draw_heart(c: Vector2) -> void:
	var heart_tex := Assets.tex("misc/marker_bond")  # ảnh trái tim do bạn vẽ
	if heart_tex != null:
		draw_texture_rect(heart_tex, Rect2(c.x - 10.0, c.y - 12.0, 20.0, 20.0), false)
		return
	var col := Color(1.0, 0.45, 0.62)
	draw_circle(c + Vector2(-3.0, -2.0), 3.6, Color(0, 0, 0, 0.75))
	draw_circle(c + Vector2(3.0, -2.0), 3.6, Color(0, 0, 0, 0.75))
	draw_circle(c + Vector2(-3.0, -2.5), 3.0, col)
	draw_circle(c + Vector2(3.0, -2.5), 3.0, col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-6.2, -1.2), c + Vector2(6.2, -1.2), c + Vector2(0.0, 6.0)]), col)
