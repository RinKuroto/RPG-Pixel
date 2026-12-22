class_name IconRect
extends Control
## Ô vuông hiển thị icon (vật phẩm / kỹ năng). Nếu chưa có hình trong assets/icons thì vẽ hình tạm.
## Bấm vào ô sẽ phát tín hiệu clicked. Đưa trỏ chuột vào ô có vật phẩm sẽ hiện bảng thông tin (ItemInfo).

signal clicked

var icon_path: String = ""
var fallback_color: Color = Color(0.5, 0.5, 0.5)
var letter: String = ""
var count: int = 0
var selected: bool = false
var dim: bool = false  ## làm mờ (ví dụ chưa đủ cấp)
var clickable: bool = true
var has_quality: bool = false  ## vật phẩm có phẩm chất -> vẽ viền màu
var quality_col: Color = Color.WHITE
var quality_rank: int = -1
var item_id: String = ""
var inst: Dictionary = {}  ## instance đang hiển thị ({"id", "count", "lines"?, "plus"?, "sockets"?}), dùng cho tooltip và huy hiệu
var tip_opts: Dictionary = {}  ## tuỳ chọn cho ItemInfo (ví dụ {"equipped": true})
var worn_mark: bool = false  ## đánh dấu góc trên phải (tam giác xanh): trang bị đang mặc (bảng rèn)
var price_text: String = ""  ## chữ giá nhỏ ở góc dưới phải (cửa hàng); có chữ thì thay cho số lượng
var price_col: Color = Color(1.0, 0.88, 0.3)


func _init(slot_size: float = 44.0) -> void:
	custom_minimum_size = Vector2(slot_size, slot_size)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Hiển thị một vật phẩm theo id (chưa có chỉ số roll: tooltip hiện khoảng chỉ số có thể nhận).
## quality: phẩm chất của món (trang bị quái rơi ra được roll phẩm chất); "" = phẩm chất mặc định của vật phẩm.
func set_item(p_item_id: String, p_count: int = 0, quality: String = "") -> void:
	_show(p_item_id, p_count, quality)
	inst = {"id": p_item_id, "count": maxi(1, p_count)} if p_item_id != "" else {}
	if p_item_id != "" and quality != "":
		inst["q"] = quality


## Hiển thị một instance đã roll chỉ số (ô túi đồ, ô trang bị đang mang). Dict rỗng = ô trống.
func set_instance(p_inst: Variant) -> void:
	if typeof(p_inst) != TYPE_DICTIONARY or (p_inst as Dictionary).is_empty():
		_show("", 0)
		inst = {}
		return
	var d: Dictionary = p_inst
	_show(str(d.get("id", "")), int(d.get("count", 1)), str(d.get("q", "")))
	inst = d


func _show(p_item_id: String, p_count: int, p_quality: String = "") -> void:
	item_id = p_item_id
	if p_item_id == "":
		icon_path = ""
		letter = ""
		count = 0
		has_quality = false
		quality_rank = -1
		tooltip_text = ""
	else:
		quality_rank = DB.quality_rank(p_item_id, p_quality)
		has_quality = quality_rank >= 0
		quality_col = DB.quality_color(p_item_id, p_quality)
		var d: Dictionary = DB.item(p_item_id)
		icon_path = str(d.get("icon", ""))
		fallback_color = UIKit.item_color(p_item_id)
		letter = str(d.get("name", "?")).substr(0, 1).to_upper()
		count = p_count
		tooltip_text = "i"  # cần chuỗi không rỗng thì Godot mới gọi _make_custom_tooltip
	queue_redraw()


func _make_custom_tooltip(_for_text: String) -> Object:
	if item_id == "":
		return null
	return ItemInfo.tooltip(inst, tip_opts)


func _gui_input(event: InputEvent) -> void:
	if clickable and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
		accept_event()


## Huy hiệu "+N" (cấp cường hóa) góc trên trái và các chấm lỗ khảm góc dưới trái (đặc = có đá, rỗng = lỗ trống).
func _draw_forge_marks() -> void:
	if inst.is_empty():
		return
	var plus := ItemGen.plus_of(inst)
	if Wings.is_wing(str(inst.get("id", ""))):
		plus = Wings.level_of(inst)  # Cánh: huy hiệu hiện cấp cánh
	if plus > 0:
		var font := Assets.font()
		var t := "+%d" % plus
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_rect(Rect2(1.0, 1.0, tw + 5.0, 14.0), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(3.5, 12.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.85, 0.3))
	var holes := ItemGen.sockets_of(inst)
	for i in holes.size():
		var c := Vector2(6.0 + float(i) * 7.0, size.y - 6.0)
		var sid := str(holes[i])
		if sid == "":
			draw_arc(c, 2.6, 0.0, TAU, 12, Color(0.8, 0.85, 1.0, 0.9), 1.0)
		else:
			draw_circle(c, 3.0, Forge.stone_color(sid))
			draw_arc(c, 3.0, 0.0, TAU, 12, Color(0, 0, 0, 0.8), 1.0)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var skin := UISkin.stylebox("slot")  # ảnh khung ô (assets/ui/slot.png); chưa có thì vẽ bằng code như cũ
	if skin != null:
		draw_style_box(skin, r)
	else:
		draw_rect(r, Color(0.04, 0.05, 0.09, 0.9))
	if has_quality:
		draw_rect(r.grow(-2.0) if skin != null else r, Color(quality_col, 0.14))  # nền ám màu phẩm chất
	var tint := Color(1, 1, 1, 0.45 if dim else 1.0)
	if icon_path != "" or letter != "":
		var tex := Assets.tex(icon_path)
		if tex != null:
			draw_texture_rect(tex, r.grow(-4), false, tint)
		else:
			var c := r.get_center()
			var rad := size.x * 0.28
			var col := Color(fallback_color, tint.a)
			var pts := PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad, 0), c + Vector2(0, rad), c + Vector2(-rad, 0)])
			draw_colored_polygon(pts, col)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), col.darkened(0.5), 1.5)
			var font := Assets.font()
			var fs := int(size.x * 0.3)
			var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.85))
	if price_text != "":
		var font3 := Assets.font()
		var pw := font3.get_string_size(price_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var pp := Vector2(size.x - pw - 3.0, size.y - 3.0)
		draw_string(font3, pp + Vector2(1, 1), price_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, 0.9))
		draw_string(font3, pp, price_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, price_col)
	elif count > 1:
		var font2 := Assets.font()
		var t := str(count)
		var tw := font2.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var tp := Vector2(size.x - tw - 3.0, size.y - 3.0)
		draw_string(font2, tp + Vector2(1, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.9))
		draw_string(font2, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	_draw_forge_marks()
	if worn_mark:
		draw_colored_polygon(PackedVector2Array([Vector2(size.x - 13.0, 0.0), Vector2(size.x, 0.0), Vector2(size.x, 13.0)]), Color(0.4, 0.78, 1.0))
	# viền phẩm chất vẽ đè lên khung ô; ui_skin.json -> slot.quality_border = false thì chỉ còn nền ám màu (khung ảnh tự lo viền)
	if has_quality and (skin == null or bool(UISkin.opt("slot", "quality_border", true))):
		draw_rect(r, quality_col, false, 2.0)
		if quality_rank >= 3:  # tím trở lên: thêm viền trong cho nổi bật
			draw_rect(r.grow(-2.0), Color(quality_col, 0.55), false, 1.0)
		if quality_rank >= 5:  # đỏ: thêm một viền nữa và ánh nền đậm hơn
			draw_rect(r.grow(-3.5), Color(quality_col, 0.3), false, 1.0)
	if selected:
		var sel_skin := UISkin.stylebox("slot_selected")
		if sel_skin != null:
			draw_style_box(sel_skin, r)
		elif has_quality:
			draw_rect(r.grow(-4.0), Color(1.0, 0.85, 0.3), false, 1.5)
		else:
			draw_rect(r, Color(1.0, 0.85, 0.3), false, 2.0)
	elif not has_quality and skin == null:
		draw_rect(r, Color(0.4, 0.45, 0.6), false, 1.0)
