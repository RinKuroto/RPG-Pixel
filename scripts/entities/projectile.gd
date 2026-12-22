class_name Projectile
extends Node2D
## Đạn (mũi tên, cầu lửa...). Bay thẳng, trúng quái thì gây sát thương, có thể xuyên nhiều mục tiêu.
## Muốn dùng hình của bạn: đặt assets/effects/projectile.png (hướng sang phải) cho mọi đạn,
## hoặc hoạt ảnh riêng từng kỹ năng: assets/effects/skills/<id kỹ năng>/projectile.png (xem SkillFx).

var velocity: Vector2 = Vector2.ZERO
var damage_mult: float = 1.0
var max_dist: float = 200.0
var pierce: int = 0
var color: Color = Color.WHITE
var ctx: Dictionary = {}  ## ngữ cảnh kỹ năng (SkillExec.make_ctx) để áp hiệu ứng đặc biệt khi trúng; rỗng = đòn thường
var fx: Dictionary = {}  ## hoạt ảnh của kỹ năng (SkillFx.stage(id, "projectile")); rỗng = dùng hình mặc định
var on_hit: Callable = Callable()  ## gọi (quái) sau khi đạn gây sát thương, dùng cho trạng thái kèm theo (độc, choáng...)
var _travelled: float = 0.0
var _hit: Array = []
var _age: float = 0.0


## Gắn hoạt ảnh sprite sheet cho đạn này (SkillExec gọi).
func set_fx(d: Dictionary) -> void:
	fx = d
	if not d.is_empty() and bool(d["add"]):
		material = SkillFx.add_material()


func setup(from: Vector2, dir: Vector2, speed: float, p_range: float, mult: float, p_pierce: int, p_color: Color) -> void:
	global_position = from
	velocity = dir.normalized() * speed
	max_dist = p_range
	damage_mult = mult
	pierce = p_pierce
	color = p_color
	z_index = 80


func _process(delta: float) -> void:
	_age += delta
	var step := velocity * delta
	global_position += step
	_travelled += step.length()
	if _travelled >= max_dist:
		queue_free()
		return
	var world := Game.world
	if world != null and world.is_solid_at(global_position):
		queue_free()
		return
	for m in get_tree().get_nodes_in_group("monsters"):
		if m.dead or _hit.has(m):
			continue
		if m.center_pos().distance_to(global_position) <= m.body_size + 6.0:
			_hit.append(m)
			if Game.player != null and is_instance_valid(Game.player):
				if ctx.is_empty():
					Game.player.deal_damage_to(m, damage_mult)
				else:
					SkillExec.hit(Game.player, m, damage_mult, ctx)
			if on_hit.is_valid() and is_instance_valid(m) and not m.dead:
				on_hit.call(m)
			if world != null and not SkillFx.has(str(ctx.get("sid", "")), "hit"):  # có hoạt ảnh "hit" của kỹ năng thì SkillExec.hit đã phát
				world.spawn_effect("hit", m.center_pos(), 16.0, color, 0.25)
			if _hit.size() > pierce:
				queue_free()
				return
	queue_redraw()


func _draw() -> void:
	if not fx.is_empty():
		var tint := Color(fx["color"]) if bool(fx["tint"]) else Color.WHITE
		SkillFx.draw_frame(self, fx, _age, velocity.angle() if bool(fx["rotate"]) else 0.0, false, 0.0, 0.0, tint)
		return
	var t := Assets.tex("effects/projectile")
	if t != null:
		draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
		draw_texture(t, -t.get_size() * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var d := velocity.normalized()
	draw_line(-d * 9.0, d * 3.0, color, 3.0)
	draw_circle(d * 3.0, 3.5, color.lightened(0.5))
