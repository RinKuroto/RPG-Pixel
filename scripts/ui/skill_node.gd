class_name SkillNode
extends Control
## Một ô kỹ năng trong cây kỹ năng: icon (hoặc hình tạm), viền màu khi đã mở khóa,
## xám kèm "Lv N" khi chưa mở khóa, huy hiệu phím tắt ở góc (kỹ năng bị động: huy hiệu "BĐ"),
## cấp kỹ năng "Cấp N" ở dưới khi trang bị cộng thêm cấp.

signal pressed(skill_id: String)

const NODE_SIZE := 58.0

var skill_id: String = ""
var unlocked: bool = false
var selected: bool = false
var key_hint: String = ""  ## số phím tắt (1-5) hiện ở góc trên trái
var skill_lv: int = 1  ## cấp kỹ năng hiện tại (gốc 1 + cấp cộng từ trang bị)

var _hover: bool = false


func _init(p_skill_id: String = "") -> void:
	skill_id = p_skill_id
	custom_minimum_size = Vector2(NODE_SIZE, NODE_SIZE)
	size = Vector2(NODE_SIZE, NODE_SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))


func _set_hover(v: bool) -> void:
	_hover = v
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(skill_id)
		accept_event()


func _draw() -> void:
	var d: Dictionary = DB.skills.get(skill_id, {})
	var col := Color.from_string(str(d.get("color", "#ffffff")), Color.WHITE)
	var rect := Rect2(Vector2.ZERO, size)
	var font := Assets.font()

	var border := col if unlocked else Color(0.35, 0.38, 0.45)
	draw_style_box(UIKit.box(Color(0.07, 0.09, 0.15), border, 8, 2, 0), rect)
	if unlocked:
		draw_rect(rect.grow(-3.0), Color(col, 0.12))

	var icon := Assets.tex(str(d.get("icon", "")))
	if icon != null:
		draw_texture_rect(icon, rect.grow(-9.0), false, Color.WHITE if unlocked else Color(0.45, 0.45, 0.5))
	else:
		# chưa có icon: vòng tròn màu + chữ cái đầu tên kỹ năng
		draw_circle(rect.get_center(), 17.0, Color(col, 0.9 if unlocked else 0.25))
		var letter := str(d.get("name", "?")).substr(0, 1).to_upper()
		var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5 + 7.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
				Color.WHITE if unlocked else Color(0.6, 0.6, 0.65))

	if not unlocked:
		var strip := Rect2(2.0, size.y - 17.0, size.x - 4.0, 15.0)
		draw_rect(strip, Color(0, 0, 0, 0.7))
		var txt := "Lv%d" % int(d.get("unlock_level", 1))
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, Vector2((size.x - tw) * 0.5, size.y - 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.75, 0.5))

	if unlocked and skill_lv > 1:
		var lv_strip := Rect2(2.0, size.y - 17.0, size.x - 4.0, 15.0)
		draw_rect(lv_strip, Color(0, 0, 0, 0.7))
		var lv_txt := "Cấp %d" % skill_lv
		var lw := font.get_string_size(lv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, Vector2((size.x - lw) * 0.5, size.y - 5.0), lv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 1.0, 0.7))

	if key_hint != "":
		draw_rect(Rect2(3.0, 3.0, 15.0, 15.0), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(6.5, 15.0), key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.9, 0.95, 1.0))
	elif str(d.get("kind", "")) == "passive":
		draw_rect(Rect2(3.0, 3.0, 22.0, 15.0), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(5.5, 14.5), "BĐ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.7, 1.0, 0.8))

	if selected:
		draw_rect(rect.grow(2.0), UIKit.COL_GOLD, false, 2.0)
	elif _hover:
		draw_rect(rect.grow(1.0), Color(1, 1, 1, 0.5), false, 1.0)
