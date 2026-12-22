class_name MeteorCore
extends Node2D
## Thiên thạch ở trung tâm map phó bản phòng thủ: quái đi theo tuyến đường đến đây rồi đập phá, hết máu là nổ -> thất bại.
## Chỉ số lấy từ khối "core" của phó bản trong data/dungeons.json (name, hp, radius, color, heal_between_waves).
## Muốn dùng hình của bạn: đặt assets/dungeon/meteor_core.png (tự co theo "radius"), không có thì vẽ hình tạm.

signal exploded

var core_name: String = "Thiên Thạch"
var max_hp: int = 1000
var hp: int = 1000
var radius: float = 26.0
var color: Color = Color(0.62, 0.71, 1.0)
var dead: bool = false

var _t: float = 0.0
var _flash: float = 0.0
var _acc_dmg: int = 0  ## sát thương dồn lại để hiện chữ nổi gọn gàng (không hiện mỗi nhát)
var _acc_t: float = 0.0
var _boom_t: float = -1.0  ## >= 0: đang nổ
var _shape: PackedVector2Array = PackedVector2Array()
var _crack_angles: Array = []
var _tex: Texture2D = null


func setup(cfg: Dictionary, pos: Vector2) -> void:
	core_name = str(cfg.get("name", "Thiên Thạch"))
	max_hp = maxi(1, int(cfg.get("hp", 1000)))
	hp = max_hp
	radius = maxf(8.0, float(cfg.get("radius", 26)))
	color = Color.from_string(str(cfg.get("color", "#9fb4ff")), Color(0.62, 0.71, 1.0))
	position = pos
	add_to_group("meteor_core")
	_tex = Assets.tex("dungeon/meteor_core")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261203
	var n := 11
	for i in n:
		var ang := TAU * float(i) / float(n)
		_shape.append(Vector2.from_angle(ang) * radius * rng.randf_range(0.8, 1.05))
	for i in 7:
		_crack_angles.append(rng.randf() * TAU)
	# va chạm: người chơi và quái không đi xuyên qua được
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shp := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius * 0.8
	shp.shape = circle
	body.add_child(shp)
	add_child(body)


func hp_ratio() -> float:
	return float(hp) / float(max_hp)


func is_alive() -> bool:
	return not dead


## source: quái gây sát thương (chỉ để mở rộng sau này). Cờ GM "core_god" làm thiên thạch bất tử.
func take_damage(amount: int, _source: Node = null) -> void:
	if dead or amount <= 0:
		return
	if Game.cheat("core_god"):
		return
	hp = maxi(0, hp - amount)
	_flash = 0.12
	_acc_dmg += amount
	if hp <= 0:
		_explode()


func heal(amount: int) -> void:
	if dead or amount <= 0:
		return
	hp = mini(max_hp, hp + amount)
	if Game.world != null:
		Game.world.spawn_text(global_position + Vector2(0, -radius - 30.0), "+%d" % amount, Color(0.5, 1.0, 0.6), 15)


func heal_ratio(ratio: float) -> void:
	heal(int(round(float(max_hp) * ratio)))


func _explode() -> void:
	dead = true
	_boom_t = 0.0
	if Game.world != null:
		Game.world.spawn_effect("ring", global_position, 140.0, Color(1.0, 0.6, 0.25), 1.2)
		Game.world.spawn_effect("ring", global_position, 90.0, Color(1.0, 0.9, 0.5), 0.8)
	exploded.emit()


func _process(delta: float) -> void:
	_t += delta
	if _flash > 0.0:
		_flash -= delta
	if _acc_dmg > 0:
		_acc_t += delta
		if _acc_t >= 0.7 and Game.world != null:
			Game.world.spawn_text(global_position + Vector2(randf_range(-10.0, 10.0), -radius - 24.0), "-%d" % _acc_dmg, Color(1.0, 0.45, 0.3), 16)
			_acc_dmg = 0
			_acc_t = 0.0
	if _boom_t >= 0.0:
		_boom_t += delta
	queue_redraw()


# ------------------------------------------------------------------ vẽ
func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	if dead:
		_draw_wreck()
		return
	# bóng dưới chân
	draw_set_transform(Vector2(0, radius * 0.55), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, radius * 1.15, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# quầng sáng
	draw_circle(Vector2(0, -radius * 0.2), radius * 2.0, Color(color.r, color.g, color.b, 0.07 + 0.05 * pulse))
	draw_circle(Vector2(0, -radius * 0.2), radius * 1.45, Color(color.r, color.g, color.b, 0.10 + 0.06 * pulse))
	if _tex != null:
		var s := radius * 2.4
		draw_texture_rect(_tex, Rect2(-s * 0.5, -s * 0.75, s, s), false, Color.WHITE.lerp(Color(1, 0.6, 0.6), 0.6) if _flash > 0.0 else Color.WHITE)
	else:
		_draw_rock()
	_draw_overhead()


func _draw_rock() -> void:
	var lift := Vector2(0, -radius * 0.45)
	draw_set_transform(lift, 0.0, Vector2.ONE)
	var base := color.darkened(0.55)
	var top := color.darkened(0.1)
	if _flash > 0.0:
		base = base.lerp(Color.WHITE, 0.7)
		top = top.lerp(Color.WHITE, 0.7)
	draw_colored_polygon(_shape, base)
	var inner := PackedVector2Array()
	for p in _shape:
		inner.append(p * 0.62 + Vector2(-radius * 0.12, -radius * 0.12))
	draw_colored_polygon(inner, top)
	var outline: PackedVector2Array = _shape.duplicate()
	outline.append(_shape[0])
	draw_polyline(outline, color.lightened(0.35), 1.6)
	# vết nứt tăng dần theo máu đã mất, càng nứt càng đỏ rực
	var lost := 1.0 - hp_ratio()
	var cracks := int(lost * float(_crack_angles.size()) + 0.99) if lost > 0.0 else 0
	var hot := Color(1.0, 0.55 - 0.3 * lost, 0.2, 0.9)
	for i in mini(cracks, _crack_angles.size()):
		var a: float = float(_crack_angles[i])
		var d := Vector2.from_angle(a)
		draw_line(d * radius * 0.15, d * radius * 0.85, hot, 2.0)
		draw_line(d * radius * 0.45, (d + Vector2(-d.y, d.x) * 0.5).normalized() * radius * 0.8, hot, 1.4)
	# vài đốm sáng quay quanh
	for k in 3:
		var ang := _t * 0.9 + float(k) * TAU / 3.0
		draw_circle(Vector2.from_angle(ang) * radius * 1.25 + Vector2(0, -2), 2.2, Color(color.r, color.g, color.b, 0.5 + 0.4 * sin(_t * 3.0 + float(k))))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_overhead() -> void:
	var top := -radius * 1.55 - 6.0
	var font := Assets.font()
	var nm := "%s  %d / %d" % [core_name, hp, max_hp]
	var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var tp := Vector2(-w * 0.5, top - 5.0)
	draw_string(font, tp + Vector2(1, 1), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0, 0, 0, 0.85))
	draw_string(font, tp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.92, 1.0))
	var bw := 96.0
	draw_rect(Rect2(-bw * 0.5, top, bw, 6.0), Color(0, 0, 0, 0.8))
	var r := clampf(hp_ratio(), 0.0, 1.0)
	var col := Color(0.35, 0.8, 1.0).lerp(Color(1.0, 0.3, 0.25), clampf(1.0 - r * 1.4, 0.0, 1.0))
	draw_rect(Rect2(-bw * 0.5 + 1.0, top + 1.0, (bw - 2.0) * r, 4.0), col)


func _draw_wreck() -> void:
	var k := clampf(_boom_t / 1.4, 0.0, 1.0)
	if _boom_t >= 0.0 and k < 1.0:
		draw_circle(Vector2(0, -radius * 0.4), radius * (1.0 + 4.0 * k), Color(1.0, 0.8, 0.4, 0.55 * (1.0 - k)))
		draw_arc(Vector2(0, -radius * 0.4), radius * (1.0 + 5.0 * k), 0.0, TAU, 40, Color(1.0, 0.55, 0.2, 1.0 - k), 4.0)
		for i in 10:
			var ang := TAU * float(i) / 10.0 + 0.3
			draw_line(Vector2.from_angle(ang) * radius * (0.6 + 3.0 * k), Vector2.from_angle(ang) * radius * (1.0 + 5.0 * k), Color(1.0, 0.9, 0.5, 1.0 - k), 3.0)
	# hố sau vụ nổ
	draw_set_transform(Vector2(0, radius * 0.2), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, radius * 1.1, Color(0.12, 0.1, 0.1, 0.8))
	draw_arc(Vector2.ZERO, radius * 1.1, 0.0, TAU, 32, Color(0.9, 0.35, 0.15, 0.5), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
