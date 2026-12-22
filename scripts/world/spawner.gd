class_name Spawner
extends Node
## Điểm sinh quái: giữ đủ số lượng quái tối đa, quái chết thì hồi sinh sau một thời gian.

var world: World = null
var monster_id: String = ""
var center: Vector2 = Vector2.ZERO
var radius: float = 96.0
var max_count: int = 3
var alive: int = 0
var timers: Array = []


func setup(p_world: World, p_id: String, p_center: Vector2, p_radius: float, p_max: int) -> void:
	world = p_world
	monster_id = p_id
	center = p_center
	radius = p_radius
	max_count = p_max


func start() -> void:
	if not DB.monsters.has(monster_id):
		push_warning("Spawner: quái không tồn tại: " + monster_id)
		return
	# Boss vừa bị hạ chưa lâu (kể cả trước khi thoát / đổi map) thì chưa xuất hiện lại.
	var wait := Game.pd.boss_wait_seconds(monster_id) if _is_boss() else 0.0
	for i in max_count:
		if wait > 0.0:
			timers.append(wait)
		else:
			_spawn_one()


func _is_boss() -> bool:
	return str(DB.monsters.get(monster_id, {}).get("rank", "normal")) == "boss"


func on_monster_died(_m: Node) -> void:
	alive = maxi(0, alive - 1)
	var secs := float(DB.monsters[monster_id].get("respawn", 10))
	timers.append(secs)
	if _is_boss():
		Game.pd.set_boss_killed(monster_id, secs)


func _process(delta: float) -> void:
	for i in range(timers.size() - 1, -1, -1):
		timers[i] = float(timers[i]) - delta
		if float(timers[i]) <= 0.0:
			timers.remove_at(i)
			if alive < max_count:
				_spawn_one()


func _spawn_one() -> void:
	var pos := center
	for attempt in 16:
		var cand := center + Vector2.from_angle(randf() * TAU) * randf() * radius
		if not world.is_solid_at(cand):
			pos = cand
			break
	var m := Monster.new()
	m.setup(monster_id, pos, self)
	world.entities.add_child(m)
	alive += 1
