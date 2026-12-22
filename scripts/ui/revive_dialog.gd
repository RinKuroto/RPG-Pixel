class_name ReviveDialog
extends PanelContainer
## Hộp thoại khi người chơi gục mà trong túi có vật phẩm hồi sinh (effect.revive trong items.json, xem ItemEffects).
## Phát tín hiệu chosen(true) nếu chọn hồi sinh ngay tại chỗ, chosen(false) nếu từ chối hoặc hết giờ đếm ngược.

signal chosen(use_item: bool)

var _left: float = 12.0
var _timer_label: Label = null
var _done: bool = false
var _grace: float = 0.6  ## giây đầu khóa nút và phím Enter: người chơi vừa gục thường còn đang bấm Space / E để đánh
var _yes: Button = null
var _no: Button = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 110  # trên cả cảnh gục (z_index 100)
	add_theme_stylebox_override("panel", UIKit.box(Color(0.05, 0.07, 0.12, 0.97), Color(1.0, 0.45, 0.4), 8, 2, 16))


## Đặt giữa khung nhìn theo kích thước thật của hộp (không dựa vào neo của node cha).
func _center() -> void:
	if not is_inside_tree():
		return
	reset_size()
	position = ((get_viewport_rect().size - size) * 0.5).floor()


func setup(item_name: String, count: int, seconds: float) -> void:
	_left = maxf(2.0, seconds)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(380, 0)
	add_child(box)
	var title := UIKit.label("Bạn đã gục ngã!", 20, Color(1.0, 0.4, 0.4))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var msg := UIKit.label("Dùng %s (còn %d) để hồi sinh ngay tại đây?\nKhông dùng thì bạn mất vàng và về điểm hồi sinh như thường." % [item_name, count], 13, Color(0.9, 0.93, 1.0), true)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(msg)
	_timer_label = UIKit.label("", 12, UIKit.COL_GOLD)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_timer_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var yes := UIKit.button("Hồi sinh tại chỗ  (Enter)", Vector2(190, 36))
	yes.pressed.connect(func() -> void: _finish(true))
	yes.disabled = true
	_yes = yes
	row.add_child(yes)
	var no := UIKit.button("Không dùng", Vector2(130, 36))
	no.pressed.connect(func() -> void: _finish(false))
	no.disabled = true
	_no = no
	row.add_child(no)
	_refresh_label()
	_center.call_deferred()


func _process(delta: float) -> void:
	if _done:
		return
	if _grace > 0.0:
		_grace -= delta
		if _grace <= 0.0 and _yes != null and _no != null:
			_yes.disabled = false
			_no.disabled = false
			_yes.grab_focus()
	_left -= delta
	if _left <= 0.0:
		_finish(false)
		return
	_refresh_label()


func _refresh_label() -> void:
	if _timer_label != null:
		_timer_label.text = "Tự chọn \"Không dùng\" sau %d giây" % int(ceilf(_left))


func _unhandled_input(event: InputEvent) -> void:
	if _done or _grace > 0.0 or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		_finish(true)


func _finish(use_item: bool) -> void:
	if _done:
		return
	_done = true
	chosen.emit(use_item)
