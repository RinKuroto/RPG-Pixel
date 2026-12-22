class_name ForgeStage
extends Control
## Nền của "bàn rèn": ảnh nền tự vẽ (nếu có), hoặc khung tối với vòng phép (kiểu "altar") / sao và chòm sao (kiểu "stars").
## Các ô (ForgeSlot) và lớp hiệu ứng (ForgeFx) là con của node này. Bảng rèn đặt `ring` (tâm các ô vệ tinh), `segments`
## (các đường nối) và các thuộc tính hiển thị rồi gọi queue_redraw. Bố cục lấy từ data/forge_ui.json (xem ForgeUi).

var accent: Color = Color(1.0, 0.8, 0.3)
var center: Vector2 = Vector2(240.0, 120.0)
var ring: Array = []  ## các Vector2: tâm ô vuông của từng ô vệ tinh
var segments: Array = []  ## các cặp [Vector2, Vector2]: đường nối giữa hai ô
var rx: float = 186.0
var ry: float = 88.0
var center_r: float = 52.0  ## bán kính vầng sáng quanh ô giữa
var node_r: float = 31.0  ## bán kính vầng sáng quanh ô vệ tinh (kiểu "stars")
var background: Texture2D = null:
	set(v):
		background = v
		queue_redraw()
var decor: bool = true  ## vẽ vầng sáng và vòng phép của kiểu "altar" (tắt khi đã có ảnh nền tự vẽ)
var style: String = "altar":
	set(v):
		style = v
		queue_redraw()
var glow: float = 0.0:  ## 0..1: sáng thêm (hoạt ảnh chế tạo cánh)
	set(v):
		glow = v
		queue_redraw()
var _t: float = 0.0


func _init() -> void:
	clip_contents = true  # phần nền (vầng sáng, sao) không tràn ra ngoài bàn rèn; lớp hiệu ứng ForgeFx là top_level nên vẫn tràn ra màn hình


func _process(delta: float) -> void:
	if style != "stars" or not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if background != null:
		draw_texture_rect(background, rect, false)
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(accent, 0.45), 0, 1, 0), rect)
	else:
		draw_style_box(UIKit.box(Color(0.04, 0.05, 0.09, 0.92), Color(accent, 0.45), 8, 1, 0), rect)
	if style == "stars":
		_draw_stars()
	else:
		_draw_altar()


func _draw_altar() -> void:
	if decor:
		for i in 6:
			draw_circle(center, 124.0 - float(i) * 19.0, Color(accent, 0.022 + 0.010 * float(i)))
		var pts := PackedVector2Array()
		for i in 41:
			var a := TAU * float(i) / 40.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, Color(accent, 0.16), 1.0)
	var la := 0.2 + 0.5 * glow
	for s in segments:
		var seg: Array = s
		var p0: Vector2 = seg[0]
		var p1: Vector2 = seg[1]
		draw_line(p0, p1, Color(accent, la), 1.0)
	if decor:
		draw_arc(center, 60.0, 0.0, TAU, 56, Color(accent, 0.38 + 0.4 * glow), 1.5)
		draw_arc(center, 68.0, 0.0, TAU, 56, Color(accent, 0.18 + 0.3 * glow), 1.0)
		for i in 12:
			var ang := TAU * float(i) / 12.0
			var d := Vector2(cos(ang), sin(ang))
			draw_line(center + d * 68.0, center + d * 74.0, Color(accent, 0.3 + 0.4 * glow), 1.5)


func _draw_stars() -> void:
	if background == null:
		# nền trời đêm tối giản: sao nhỏ lấp lánh cố định
		var seed_v: int = 1234567
		for i in 46:
			seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
			var px := float(seed_v % 4800) / 10.0
			seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
			var py := float(seed_v % 2560) / 10.0
			var tw := 0.5 + 0.5 * sin(_t * 1.6 + float(i) * 1.7)
			draw_circle(Vector2(px, py), 0.8 + float(i % 3) * 0.4, Color(1, 1, 1, 0.12 + 0.30 * tw))
	# đường nối chòm sao
	var la := 0.5 + 0.4 * glow
	for s in segments:
		var seg: Array = s
		var p0: Vector2 = seg[0]
		var p1: Vector2 = seg[1]
		draw_line(p0, p1, Color(accent, 0.10 + 0.14 * glow), 5.0)
		draw_line(p0, p1, Color(accent.lerp(Color.WHITE, 0.35), la), 1.5)
	# sao tại mỗi ô
	var nodes: Array = [center]
	nodes.append_array(ring)
	for i in nodes.size():
		var p: Vector2 = nodes[i]
		var r := center_r if i == 0 else node_r
		var tw := 0.5 + 0.5 * sin(_t * 2.2 + float(i) * 1.3)
		var a := 0.10 + 0.08 * tw + 0.30 * glow
		draw_circle(p, r * 1.15, Color(accent, a * 0.5))
		draw_circle(p, r * 0.85, Color(accent, a))
		var ln := r * (1.25 + 0.25 * tw + 0.45 * glow)
		var cross := Color(1, 1, 1, 0.22 + 0.30 * tw + 0.3 * glow)
		draw_line(p + Vector2(-ln, 0.0), p + Vector2(ln, 0.0), cross, 1.0)
		draw_line(p + Vector2(0.0, -ln), p + Vector2(0.0, ln), cross, 1.0)
