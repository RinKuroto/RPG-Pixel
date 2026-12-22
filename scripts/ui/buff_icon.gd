class_name BuffIcon
extends Control
## Một ô buff dưới khung trạng thái: icon của vật phẩm đã dùng, viền màu theo loại buff, nhãn nhỏ (x2, +30%...),
## thanh và chữ thời gian còn lại. Đưa trỏ chuột vào ô để xem mô tả. Sắp hết hạn (10 giây cuối) thì nhấp nháy.

const CELL_W := 42.0
const ICON := 38.0
const H := 54.0
const BLINK_SECONDS := 10.0

var kind: String = ""
var amount: float = 0.0
var time_left: float = 0.0
var total: float = 1.0
var item_id: String = ""
var _icon: IconRect = null


func _init(p_kind: String = "") -> void:
	kind = p_kind
	custom_minimum_size = Vector2(CELL_W, H)
	size = Vector2(CELL_W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "i"  # cần chuỗi không rỗng thì Godot mới gọi _make_custom_tooltip
	_icon = IconRect.new(ICON)
	_icon.clickable = false
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.position = Vector2((CELL_W - ICON) * 0.5, 0.0)
	_icon.size = Vector2(ICON, ICON)
	add_child(_icon)


## Gọi mỗi khung hình từ HUD: cập nhật độ mạnh, thời gian còn lại và vật phẩm nguồn.
func set_data(p_amount: float, p_time: float, p_total: float, p_item: String) -> void:
	amount = p_amount
	time_left = p_time
	total = maxf(p_total, 0.001)
	if p_item != item_id:
		item_id = p_item
		_icon.set_item(p_item)
	if time_left <= BLINK_SECONDS:
		modulate.a = 0.55 + 0.45 * absf(sin(float(Time.get_ticks_msec()) * 0.006))
	else:
		modulate.a = 1.0
	queue_redraw()


func _time_text() -> String:
	return ItemEffects.clock_text(time_left)


func _draw() -> void:
	var col := ItemEffects.color_of(kind)
	var ir := Rect2(_icon.position, _icon.size)
	if item_id == "":
		# buff không do vật phẩm tạo ra (ví dụ bảng GM): vẽ ô tạm có hình thoi màu theo loại buff
		draw_rect(ir, Color(0.04, 0.05, 0.09, 0.9))
		var c := ir.get_center()
		var rad := ICON * 0.28
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad, 0), c + Vector2(0, rad), c + Vector2(-rad, 0)]), col)
	draw_rect(ir, col, false, 2.0)  # viền màu theo loại buff, đè lên ô icon
	var font := Assets.font()
	# nhãn góc trên trái: x2, +30%, -30%, +50%
	var tag := ItemEffects.tag_text(kind, amount)
	if tag != "":
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_rect(Rect2(ir.position + Vector2(2.0, 2.0), Vector2(tw + 5.0, 14.0)), Color(0, 0, 0, 0.72))
		draw_string(font, ir.position + Vector2(4.5, 13.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col.lightened(0.25))
	# thanh thời gian còn lại
	var frac := clampf(time_left / total, 0.0, 1.0)
	var bar := Rect2(ir.position.x, ir.end.y + 2.0, ir.size.x, 3.0)
	draw_rect(bar, Color(0, 0, 0, 0.65))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), col)
	# chữ thời gian còn lại, thu nhỏ nếu dài (ví dụ 1:05:00)
	var txt := _time_text()
	var fs := 11
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > CELL_W:
		fs = 9
		w = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := Vector2((CELL_W - w) * 0.5, bar.end.y + float(fs) + 1.0)
	draw_string(font, tp + Vector2(1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.9))
	draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.92, 0.96, 1.0))


func _make_custom_tooltip(_for_text: String) -> Object:
	var col := ItemEffects.color_of(kind)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.box(Color(0.05, 0.07, 0.12, 0.97), col, 6, 2, 10))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(220, 0)
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := ItemEffects.kind_name(kind)
	if item_id != "":
		title = DB.item_name(item_id)
	box.add_child(UIKit.label(title, 15, col))
	box.add_child(UIKit.label(ItemEffects.buff_text(kind, amount), 12, Color(0.92, 0.96, 1.0), true))
	box.add_child(UIKit.label("Còn lại: %s (tổng %s)" % [_time_text(), ItemEffects.duration_text(total)], 12, Color(0.75, 0.82, 0.95)))
	panel.add_child(box)
	return panel
