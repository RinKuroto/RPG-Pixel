class_name EnemyProjectile
extends Node2D
## Đạn do Boss / quái bắn ra: bay thẳng, trúng người chơi thì gây sát thương, đụng tường thì biến mất.
## Muốn dùng hình của bạn: đặt assets/effects/enemy_projectile.png (vẽ hướng sang phải) cho mọi đạn,
## hoặc hoạt ảnh riêng từng chiêu: assets/effects/monster_skills/<id chiêu>/projectile.png (xem SkillFx).

var velocity: Vector2 = Vector2.ZERO
var atk: float = 1.0  ## sức tấn công của quái lúc bắn
var mult: float = 1.0
var max_dist: float = 240.0
var color: Color = Color(1.0, 0.4, 0.3)
var hit_radius: float = 7.0
var slow: float = 0.0
var slow_duration: float = 0.0
var source: Node = null  ## quái bắn ra viên đạn (để cảnh gục biết ai hạ gục người chơi)
var fx: Dictionary = {}  ## hoạt ảnh sprite sheet của đạn (SkillFx.stage(id, "projectile", "monster_skills")); rỗng = hình mặc định
var fx_id: String = ""  ## id chiêu (để phát hoạt ảnh "hit" khi trúng)
var fx_ns: String = "monster_skills"
var _travelled: float = 0.0
var _age: float = 0.0


func setup(from: Vector2, dir: Vector2, speed: float, p_range: float, p_atk: float, p_mult: float,
		p_color: Color, p_radius: float = 7.0, p_slow: float = 0.0, p_slow_duration: float = 0.0) -> void:
	global_position = from
	velocity = dir.normalized() * speed
	max_dist = p_range
	atk = p_atk
	mult = p_mult
	color = p_color
	hit_radius = p_radius
	slow = p_slow
	slow_duration = p_slow_duration
	z_index = 80


## Gắn hoạt ảnh sprite sheet cho đạn (MonsterSkills gọi). id / ns: để phát giai đoạn "hit" khi trúng người chơi.
func set_fx(d: Dictionary, id: String = "", ns: String = "monster_skills") -> void:
	fx = d
	fx_id = id
	fx_ns = ns
	if not d.is_empty() and bool(d["add"]):
		material = SkillFx.add_material()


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
	var p := Game.player
	if p != null and is_instance_valid(p) and not p.dead:
		if p.center_pos().distance_to(global_position) <= hit_radius + 8.0:
			var res := Game.calc_damage(atk, p.get_defense(), mult, false)
			p.take_damage(int(res["amount"]), false, source if source != null and is_instance_valid(source) else null)
			if slow > 0.0:
				p.apply_slow(slow, slow_duration)
			if world != null and not SkillFx.play(fx_id, "hit", p.center_pos(), velocity, 0.0, null, 0.0, fx_ns):
				world.spawn_effect("hit", global_position, 14.0, color, 0.25)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	if not fx.is_empty():
		var tint := Color(fx["color"]) if bool(fx["tint"]) else Color.WHITE
		SkillFx.draw_frame(self, fx, _age, velocity.angle() if bool(fx["rotate"]) else 0.0, false, 0.0, 0.0, tint)
		return
	var t := Assets.tex("effects/enemy_projectile")
	if t != null:
		draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
		draw_texture(t, -t.get_size() * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_circle(Vector2.ZERO, hit_radius + 2.0, Color(color.r, color.g, color.b, 0.3))
	draw_circle(Vector2.ZERO, hit_radius, color.darkened(0.25))
	draw_circle(Vector2.ZERO, maxf(1.0, hit_radius - 2.5), color.lightened(0.4))
