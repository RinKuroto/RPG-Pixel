class_name LootDrop
extends Node2D
## Vật phẩm / vàng rơi trên đất. Tự động hút về người chơi khi lại gần.

var item_id: String = ""  ## để trống nếu là vàng
var count: int = 1
var gold: int = 0
var gems: int = 0  ## > 0 nếu là Gem (tiền tệ hiếm)
var quality: String = ""  ## phẩm chất của món rơi (trang bị quái rơi ra được roll phẩm chất); "" = phẩm chất mặc định của vật phẩm
var auto_skip: bool = false  ## Player đã đi tới mà không nhặt được (kẹt tường...): auto nhặt bỏ qua món này
var _t: float = 0.0
var _life: float = 60.0
var _vel: Vector2 = Vector2.ZERO
var _full_warned: bool = false


func setup(p_item: String, p_count: int, p_gold: int, pos: Vector2, p_gems: int = 0, p_quality: String = "") -> void:
	item_id = p_item
	count = p_count
	gold = p_gold
	gems = p_gems
	quality = p_quality
	position = pos
	_vel = Vector2.from_angle(randf() * TAU) * randf_range(30.0, 70.0)
	z_index = 5
	add_to_group("loot")


## Món này có được nhặt không? Vàng và Gem luôn nhặt; vật phẩm theo bộ lọc phẩm chất của Auto (AutoPlay.wants_item).
func wanted() -> bool:
	return gold > 0 or gems > 0 or AutoPlay.wants_item(item_id, quality)


## Đủ điều kiện để Player tự đi tới nhặt: đã nằm yên (fresh = true bỏ qua điều kiện này, để biết "sắp có đồ để nhặt"), qua bộ lọc,
## chưa bị đánh dấu kẹt, và túi còn chỗ (vàng / Gem luôn còn chỗ).
func auto_ready(fresh: bool = false) -> bool:
	if (_t < 0.5 and not fresh) or auto_skip or not wanted():
		return false
	if gold > 0 or gems > 0:
		return true
	return Game.pd.has_room_for(item_id, count)


func _process(delta: float) -> void:
	_t += delta
	if _t > _life:
		queue_free()
		return
	if _vel.length() > 2.0:
		var np := global_position + _vel * delta
		if Game.world == null or not Game.world.is_solid_at(np):
			global_position = np
		_vel *= 0.88
	queue_redraw()
	if _t < 0.4 or not wanted():
		return  # đồ bị bộ lọc phẩm chất của Auto loại thì nằm lại trên đất (tự biến mất sau _life giây)
	var p := Game.player
	if p == null or not is_instance_valid(p):
		return
	var d := p.global_position.distance_to(global_position)
	var pick := float(DB.cfg("pickup_range", 40))
	if d <= pick:
		_collect()
	elif d <= pick * 2.5:
		global_position = global_position.move_toward(p.global_position, 170.0 * delta)


func _collect() -> void:
	if gems > 0:
		Game.pd.add_gems(gems)
		Game.msg("+%d Gem" % gems, Forge.GEM_COLOR)
		Game.world.spawn_text(Game.player.global_position + Vector2(0, -30), "+%d Gem" % gems, Forge.GEM_COLOR, 13)
		queue_free()
		return
	if gold > 0:
		Game.pd.add_gold(gold)
		Game.msg("+%d vàng" % gold, Color(1.0, 0.9, 0.3))
		Game.world.spawn_text(Game.player.global_position + Vector2(0, -30), "+%d" % gold, Color(1.0, 0.9, 0.3), 13)
		queue_free()
		return
	var left := Game.pd.add_item(item_id, count, quality)
	if left < count:
		var got := count - left
		var col := DB.quality_color(item_id, quality) if DB.quality_rank(item_id, quality) >= 0 else Color(0.8, 1.0, 0.8)
		var qn := DB.quality_name(item_id, quality)
		var label := DB.item_name(item_id) if qn == "" else "[%s] %s" % [qn, DB.item_name(item_id)]
		Game.msg("Nhặt được %s x%d" % [label, got], col)
		Game.world.spawn_text(Game.player.global_position + Vector2(0, -30), label, col, 12)
	if left <= 0:
		queue_free()
	else:
		count = left
		if not _full_warned:
			_full_warned = true
			Game.msg("Túi đồ đã đầy!", Color(1.0, 0.6, 0.5))


## Vòng sáng dưới chân theo màu phẩm chất; tím trở lên có thêm cột sáng để dễ thấy từ xa; đỏ (hạng 5+) còn thêm vòng ngoài và cột rộng hơn.
func _draw_quality_marker() -> void:
	var rank := DB.quality_rank(item_id, quality)
	if rank < 0:
		return
	var qc := DB.quality_color(item_id, quality)
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_arc(Vector2.ZERO, 9.0 + pulse, 0.0, TAU, 24, Color(qc, 0.9), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if rank >= 3:
		draw_rect(Rect2(-3.0, -48.0, 6.0, 48.0), Color(qc, 0.18 + 0.12 * pulse))
		draw_rect(Rect2(-1.0, -48.0, 2.0, 48.0), Color(qc, 0.55 + 0.25 * pulse))
	if rank >= 5:
		draw_rect(Rect2(-6.0, -64.0, 12.0, 64.0), Color(qc, 0.08 + 0.08 * pulse))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 15.0 + pulse * 2.0, 0.0, TAU, 28, Color(qc, 0.5), 1.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	var bob := -8.0 + sin(_t * 4.0) * 2.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 6.0, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if gold <= 0 and gems <= 0:
		_draw_quality_marker()
	if gems > 0:
		var pulse := 0.5 + 0.5 * sin(_t * 5.0)
		var gc := Forge.GEM_COLOR
		var pts_g := PackedVector2Array([Vector2(0, bob - 8), Vector2(6, bob - 2), Vector2(0, bob + 7), Vector2(-6, bob - 2)])
		draw_colored_polygon(pts_g, gc.darkened(0.2))
		draw_colored_polygon(PackedVector2Array([Vector2(0, bob - 8), Vector2(6, bob - 2), Vector2(0, bob - 2)]), gc.lightened(0.35))
		draw_polyline(PackedVector2Array([pts_g[0], pts_g[1], pts_g[2], pts_g[3], pts_g[0]]), Color(1, 1, 1, 0.5 + 0.4 * pulse), 1.5)
		draw_arc(Vector2.ZERO, 8.0 + pulse * 2.0, 0.0, TAU, 20, Color(gc, 0.55), 1.5)
		return
	if gold > 0:
		draw_circle(Vector2(0, bob), 5.0, Color(0.7, 0.55, 0.1))
		draw_circle(Vector2(0, bob), 3.8, Color(1.0, 0.88, 0.25))
		return
	var def: Dictionary = DB.item(item_id)
	var icon := Assets.tex(str(def.get("icon", "")))
	if icon != null:
		draw_texture_rect(icon, Rect2(-10, bob - 10, 20, 20), false)
		return
	var c := Color.from_string(str(def.get("color", "#ffffff")), Color.WHITE)
	var pts := PackedVector2Array([Vector2(0, bob - 7), Vector2(6, bob), Vector2(0, bob + 7), Vector2(-6, bob)])
	draw_colored_polygon(pts, c)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), c.darkened(0.5), 1.5)
