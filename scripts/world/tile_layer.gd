class_name TileLayer
extends Node2D
## Vẽ nền bản đồ từ lưới ký tự trong data/maps/*.json.
## Nếu có assets/tiles/<tên_tile>.png (32x32) thì dùng hình đó, không thì vẽ hình tạm.
## Với map lớn / nhiều lớp, bạn có thể thay lớp này bằng TileMapLayer của Godot hoặc map vẽ từ Tiled
## mà không phải sửa phần còn lại (chỉ cần giữ nguyên hàm is_solid_at trong world.gd).

const DECOR_NAMES := ["flowers", "mushroom", "bones_decor"]

var world: World = null
var draw_ground: bool = true
var draw_objects: bool = true


## World dựng hai lớp: nền (z -10) và vật thể + cổng (z -8); ShadowLayer (z -9) nằm giữa nên bóng luôn ở dưới nhà / cây.
func setup(w: World, p_ground: bool = true, p_objects: bool = true, z: int = -10) -> void:
	world = w
	draw_ground = p_ground
	draw_objects = p_objects
	z_index = z
	queue_redraw()


func _draw() -> void:
	if world == null:
		return
	var ts := world.tile_size
	var tiles: Dictionary = world.map_def.get("tiles", {})
	var ground_def: Dictionary = tiles.get(".", {})
	var ground_col := Color.from_string(str(ground_def.get("color", "#4f8a3c")), Color(0.3, 0.55, 0.25))
	var ground_tex := Assets.tex("tiles/" + str(ground_def.get("name", "")))

	# lớp nền
	if draw_ground:
		for y in world.rows:
			for x in world.cols:
				var rect := Rect2(x * ts, y * ts, ts, ts)
				if ground_tex != null:
					draw_texture_rect(ground_tex, rect, false)
				else:
					draw_rect(rect, ground_col.darkened(0.05 * float((x + y) % 2)))
	if not draw_objects:
		return

	# lớp ô vật thể (bóng đổ do ShadowLayer vẽ ở giữa hai lớp)
	for y in world.rows:
		var row: String = world.grid[y]
		for x in world.cols:
			var ch := row[x]
			if ch == ".":
				continue
			var rect := Rect2(x * ts, y * ts, ts, ts)
			var h := absi((x * 73856093) ^ (y * 19349663))
			var def: Dictionary = tiles.get(ch, {})
			var tname := str(def.get("name", ""))
			var tex := Assets.tex("tiles/" + tname)
			if tex != null:
				draw_texture_rect(tex, rect, false)
				continue
			var col := Color.from_string(str(def.get("color", "#ff00ff")), Color.MAGENTA)
			_draw_placeholder_tile(rect, tname, col, bool(def.get("solid", false)), h)

	_draw_portals()


func _draw_placeholder_tile(rect: Rect2, tname: String, col: Color, solid: bool, h: int) -> void:
	var c := rect.get_center()
	var ts := rect.size.x
	if "tree" in tname:
		draw_rect(Rect2(c.x - 3, c.y + 2, 6, ts * 0.4), Color(0.35, 0.22, 0.12))
		draw_circle(c + Vector2(0, -3), ts * 0.46, col.darkened(0.35))
		draw_circle(c + Vector2(0, -3), ts * 0.40, col)
		draw_circle(c + Vector2(-4, -8), ts * 0.14, col.lightened(0.2))
	elif "water" in tname or "swamp" in tname:
		draw_rect(rect, col)
		draw_line(rect.position + Vector2(4, 10), rect.position + Vector2(14, 10), col.lightened(0.25), 2.0)
		draw_line(rect.position + Vector2(16, 22), rect.position + Vector2(27, 22), col.lightened(0.25), 2.0)
	elif "house" in tname or "wall" in tname:
		draw_rect(rect, col)
		draw_rect(rect, col.darkened(0.4), false, 1.0)
		draw_line(rect.position + Vector2(0, ts * 0.5), rect.position + Vector2(ts, ts * 0.5), col.darkened(0.3), 1.0)
	elif "tomb" in tname:
		draw_rect(Rect2(c.x - 8, c.y - 12, 16, 22), col.darkened(0.4))
		draw_rect(Rect2(c.x - 7, c.y - 11, 14, 20), col)
		draw_line(Vector2(c.x, c.y - 7), Vector2(c.x, c.y + 3), col.darkened(0.5), 2.0)
		draw_line(Vector2(c.x - 3, c.y - 3), Vector2(c.x + 3, c.y - 3), col.darkened(0.5), 2.0)
	elif solid:
		draw_rect(rect, col)
		draw_rect(rect, col.darkened(0.4), false, 1.0)
	elif tname in DECOR_NAMES:
		for i in 3:
			var ox := float((h >> (i * 4)) % 20) + 5.0
			var oy := float((h >> (i * 4 + 2)) % 20) + 5.0
			draw_circle(rect.position + Vector2(ox, oy), 2.0, col.lightened(0.3))
	else:
		draw_rect(rect, col.darkened(0.04 * float(h % 3)))


func _draw_portals() -> void:
	var font := Assets.font()
	var portal_tex := Assets.tex("misc/portal")  # ảnh cổng do bạn vẽ (kéo giãn vừa ô cổng); chưa có thì vẽ khung xanh bằng code
	for p in world.portals:
		var r: Rect2 = p["rect"]
		if portal_tex != null:
			draw_texture_rect(portal_tex, r, false)
		else:
			draw_rect(r, Color(0.45, 0.8, 1.0, 0.28))
			draw_rect(r, Color(0.6, 0.9, 1.0, 0.8), false, 2.0)
		var label := str(p.get("label", ""))
		if label != "":
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var pos := r.get_center() + Vector2(-w * 0.5, 4)
			draw_string(font, pos + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0, 0, 0, 0.8))
			draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 1.0, 1.0))
