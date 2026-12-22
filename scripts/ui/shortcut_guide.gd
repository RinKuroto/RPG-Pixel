class_name ShortcutGuide
extends VBoxContainer
## Bảng hướng dẫn phím tắt. Tên phím lấy trực tiếp từ InputMap (đăng ký trong game.gd),
## nên đổi phím ở game.gd là bảng này tự cập nhật theo.

## Nhóm hiển thị: [tiêu đề, [[action, mô tả], ...]]. Dòng "skill_N" được ghép thêm tên kỹ năng của lớp.
const GROUPS := [
	["Chiến đấu", [
		["attack", "Đánh thường"],
		["skill_1", "Kỹ năng 1"], ["skill_2", "Kỹ năng 2"], ["skill_3", "Kỹ năng 3"], ["skill_4", "Kỹ năng 4"],
		["skill_5", "Kỹ năng 5"],
		["potion_hp", "Dùng bình máu"], ["potion_mp", "Dùng bình mana"],
		["dash", "Kỹ năng di chuyển"],
		["target_next", "Chọn mục tiêu kế tiếp"],
		["auto_toggle", "Bật / tắt Auto đánh (cài đặt Auto trong Menu)"],
		["mount", "Cưỡi / xuống thú cưỡi"], ["pet_summon", "Triệu hồi / cất thú cưng"],
	]],
	["Tương tác", [
		["interact", "Nói chuyện với NPC gần bên"],
	]],
	["Giao diện", [
		["toggle_character", "Thông tin nhân vật"], ["toggle_inventory", "Hành trang"],
		["toggle_skills", "Cây kỹ năng"], ["toggle_pets", "Thú cưng & thú cưỡi"], ["toggle_quests", "Nhiệm vụ"],
		["cancel", "Menu / đóng bảng"],
		["toggle_gm", "Bảng GM (cheat, chỉ khi gm_enabled)"],
	]],
]
const MOVE_ACTIONS := ["move_up", "move_left", "move_down", "move_right"]
const KEY_LABELS := {"Up": "Lên", "Down": "Xuống", "Left": "Trái", "Right": "Phải", "Escape": "Esc"}
const TOUCH_TIPS := [
	"Bấm vào mặt đất: nhân vật đi tới đó.",
	"Bấm một lần vào quái hoặc NPC: chọn làm mục tiêu (vòng đỏ = quái, vòng xanh = NPC).",
	"Bấm đúp vào quái: đuổi theo và tấn công.",
	"Bấm đúp vào NPC: đi tới và nói chuyện (hoặc chọn NPC rồi đứng gần bấm phím tương tác).",
	"Giữ nút ĐÁNH hoặc giữ phím đánh: đánh liên tục.",
	"Joystick ảo (mặc định bật trên điện thoại): di chuyển. Bật / tắt trong Menu.",
	"Menu (nút góc trên bên phải): Cưỡi thú, Triệu hồi thú cưng và tab Auto (tự đánh, tự dùng kỹ năng, tự nhặt đồ theo phẩm chất).",
	"Bấm vào khung trạng thái (góc trên bên trái): mở bảng nhân vật. Túi đồ, kỹ năng, thú cưng, nhiệm vụ là các tab trong bảng đó.",
]

var _list: VBoxContainer = null


func _init() -> void:
	add_theme_constant_override("separation", 6)
	add_child(UIKit.label("Phím tắt", 16, UIKit.COL_GOLD))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)


## Tên các phím gán cho một hành động (đã Việt hoá một số phím đặc biệt). Dùng chung cho cây kỹ năng.
static func key_names(action: String) -> Array:
	var out: Array = []
	if not InputMap.has_action(action):
		return out
	for ev in InputMap.action_get_events(action):
		var k := ev as InputEventKey
		if k == null:
			continue
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		var key_name := OS.get_keycode_string(code)
		out.append(str(KEY_LABELS.get(key_name, key_name)))
	return out


func refresh() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()

	_add_header("Di chuyển")
	_add_row("Phím chữ", _nth_keys(MOVE_ACTIONS, 0))
	_add_row("Phím mũi tên", _nth_keys(MOVE_ACTIONS, 1))

	var skills: Array = []
	if Game.pd != null:
		skills = Game.pd.hotbar()
	for group in GROUPS:
		_add_header(str(group[0]))
		for row in group[1]:
			var action := str(row[0])
			var desc := str(row[1])
			if action == "toggle_gm" and not GM.enabled():
				continue
			if action.begins_with("skill_"):
				var idx := int(action.substr(6)) - 1
				if idx >= skills.size() or str(skills[idx]) == "":
					continue  # ô phím này đang trống
				desc += ": " + str(DB.skills.get(str(skills[idx]), {}).get("name", "?"))
			elif action == "dash" and Game.pd != null:
				var mv: Dictionary = Game.pd.class_def().get("movement", {})
				if mv.is_empty():
					continue  # lớp này không có kỹ năng di chuyển
				desc += ": " + str(mv.get("name", "?"))
			_add_row(desc, key_names(action))

	_add_header("Cảm ứng / chuột")
	for tip in TOUCH_TIPS:
		var l := UIKit.label("- " + str(tip), 12, Color(0.78, 0.84, 0.95), true)
		l.custom_minimum_size = Vector2(270, 0)
		_list.add_child(l)


## Phím thứ idx của từng hành động (vd. idx 0 -> W A S D, idx 1 -> mũi tên).
func _nth_keys(actions: Array, idx: int) -> Array:
	var out: Array = []
	for a in actions:
		var names := key_names(str(a))
		if idx < names.size():
			out.append(names[idx])
	return out


func _add_header(text: String) -> void:
	var l := UIKit.label(text, 13, UIKit.COL_GOLD)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_child(l)
	_list.add_child(pad)


func _add_row(desc: String, keys: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var l := UIKit.label(desc, 12, Color(0.85, 0.9, 1.0))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	for k in keys:
		row.add_child(_keycap(str(k)))
	_list.add_child(row)


func _keycap(text: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(0.22, 0.27, 0.40), Color(0.62, 0.70, 0.92), 4, 1, 3))
	var l := UIKit.label(text, 12)
	l.custom_minimum_size = Vector2(14, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p
