class_name DefenseHUD
extends Control
## Giao diện phó bản phòng thủ (HUD tạo khi World có DefenseMode). Không có bảng trạng thái cố định; thông tin hiện bằng:
##   - chữ lớn báo đợt / hướng tấn công giữa màn hình (tự hiện rồi mất, do DefenseMode phát ra),
##   - mũi tên chỉ hướng cổng sắp / đang tấn công ở mép màn hình khi cổng nằm ngoài tầm nhìn,
##   - đếm ngược hồi sinh và bảng kết quả khi thông quan / thất bại.
## Máu thiên thạch nằm ngay trên đầu thiên thạch (meteor_core.gd), thông báo chi tiết nằm trong khung nhật ký.

var mode: DefenseMode = null

var _banner: Label = null
var _banner2: Label = null
var _revive: Label = null
var _result: PanelContainer = null
var _res_title: Label = null
var _res_text: Label = null
var _result_shown: bool = false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	_banner = UIKit.label("", 30, Color(1.0, 0.92, 0.55))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.anchor_left = 0.0
	_banner.anchor_right = 1.0
	_banner.anchor_top = 0.26
	_banner.anchor_bottom = 0.26
	_banner.offset_top = 0
	_banner.offset_bottom = 48
	add_child(_banner)

	_banner2 = UIKit.label("", 20, Color(1.0, 0.8, 0.45))
	_banner2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner2.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner2.add_theme_constant_override("outline_size", 5)
	_banner2.anchor_left = 0.0
	_banner2.anchor_right = 1.0
	_banner2.anchor_top = 0.26
	_banner2.anchor_bottom = 0.26
	_banner2.offset_top = 46
	_banner2.offset_bottom = 82
	add_child(_banner2)

	_revive = UIKit.label("", 22, Color(1.0, 0.6, 0.55))
	_revive.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_revive.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_revive.add_theme_constant_override("outline_size", 5)
	_revive.anchor_left = 0.0
	_revive.anchor_right = 1.0
	_revive.anchor_top = 0.45
	_revive.anchor_bottom = 0.45
	_revive.offset_bottom = 36
	add_child(_revive)

	_result = PanelContainer.new()
	_result.anchor_left = 0.5
	_result.anchor_right = 0.5
	_result.anchor_top = 0.5
	_result.anchor_bottom = 0.5
	_result.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result.grow_vertical = Control.GROW_DIRECTION_BOTH
	var rb := VBoxContainer.new()
	rb.add_theme_constant_override("separation", 8)
	rb.custom_minimum_size = Vector2(320, 0)
	_res_title = UIKit.label("", 22, UIKit.COL_GOLD)
	_res_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rb.add_child(_res_title)
	_res_text = UIKit.label("", 13, Color(0.9, 0.95, 1.0), true)
	_res_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rb.add_child(_res_text)
	var b_out := UIKit.button("Rời phó bản", Vector2(0, 40))
	b_out.pressed.connect(func() -> void:
		if mode != null:
			mode.leave())
	rb.add_child(b_out)
	var b_look := UIKit.button("Ở lại xem", Vector2(0, 34))
	b_look.pressed.connect(func() -> void: _result.hide())
	rb.add_child(b_look)
	_result.add_child(rb)
	_result.hide()
	add_child(_result)


func set_mode(m: DefenseMode) -> void:
	mode = m


func _process(_delta: float) -> void:
	if mode == null or not is_instance_valid(mode):
		visible = false
		return
	visible = true
	var st := mode.status()
	_banner.text = str(st["banner"])
	_banner2.text = str(st["banner_sub"])
	queue_redraw()
	var rv := float(st["revive_left"])
	_revive.text = "Hồi sinh sau %d giây..." % int(ceil(rv)) if rv > 0.0 else ""
	if mode.is_over():
		if not _result_shown:
			_result_shown = true
			_show_result(st["result"])
	else:
		_result_shown = false
		_result.hide()


## Mũi tên ở mép màn hình chỉ về cổng sắp / đang tấn công khi cổng nằm ngoài tầm nhìn.
func _draw() -> void:
	if mode == null or not is_instance_valid(mode):
		return
	var al: Dictionary = mode.lane_alert()
	var kind := int(al["kind"])
	if kind == 0:
		return
	var gates: Array = al["gates"]
	var lst: Array = al["lanes"]
	var xf: Transform2D = get_viewport().get_canvas_transform()
	var center := size * 0.5
	var margin := 48.0
	var half := center - Vector2(margin, margin)
	var font := Assets.font()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	for k in gates.size():
		var sp: Vector2 = xf * (gates[k] as Vector2)
		if sp.x > margin and sp.x < size.x - margin and sp.y > margin and sp.y < size.y - margin:
			continue  # cổng đang trong màn hình: đã có vòng sáng ở cổng
		var dir := sp - center
		if dir.length() < 1.0:
			continue
		dir = dir.normalized()
		var sx := half.x / absf(dir.x) if absf(dir.x) > 0.0001 else INF
		var sy := half.y / absf(dir.y) if absf(dir.y) > 0.0001 else INF
		var pos := center + dir * minf(sx, sy)
		var side := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([pos + dir * 18.0, pos - dir * 10.0 + side * 14.0, pos - dir * 10.0 - side * 14.0])
		var lane_col: Color = mode.lanes[int(lst[k])]["color"]
		draw_colored_polygon(tri, Color(1.0, 0.8, 0.3, 0.7 + 0.3 * pulse))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(lane_col.r, lane_col.g, lane_col.b, 0.95), 2.0)
		var nm := mode.lane_label(int(lst[k]))
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var lp := pos - dir * 36.0 - Vector2(w * 0.5, -5.0)
		lp.x = clampf(lp.x, 8.0, size.x - w - 8.0)
		lp.y = clampf(lp.y, 18.0, size.y - 8.0)
		draw_string(font, lp + Vector2(1, 1), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.85))
		draw_string(font, lp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.9, 0.55, 0.95))


func _show_result(res: Variant) -> void:
	var r: Dictionary = res if typeof(res) == TYPE_DICTIONARY else {}
	var won := bool(r.get("won", false))
	_res_title.text = "THÔNG QUAN!" if won else "THẤT BẠI"
	_res_title.add_theme_color_override("font_color", UIKit.COL_GOLD if won else Color(1.0, 0.45, 0.4))
	var floors := int(r.get("floors", 0))
	var txt := ""
	if won:
		txt = "Bạn đã bảo vệ thiên thạch qua cả %d tầng.\nPhần thưởng: %s" % [floors, str(r.get("text", ""))]
	else:
		txt = "Thiên thạch đã bị phá hủy.\nBạn đã vượt qua %d tầng." % floors
		var best := int(Game.pd.dungeon_best.get(mode.dungeon_id, 0))
		txt += "\nKỷ lục: tầng %d." % best
	_res_text.text = txt
	_result.show()
