class_name TitleScreen
extends CanvasLayer
## Màn hình chính: Tiếp tục / Game mới (đặt tên + chọn lớp nhân vật) / Thoát.
## Có thể thay nền bằng hình của bạn: đặt assets/ui/title_bg.png

signal new_game_requested(player_name: String, class_id: String)
signal continue_requested

var _main_box: VBoxContainer = null
var _new_box: VBoxContainer = null
var _name_edit: LineEdit = null
var _desc: Label = null
var _selected_class: String = "warrior"
var _class_buttons: Dictionary = {}


func _ready() -> void:
	layer = 20
	var root := Control.new()
	root.theme = UIKit.build_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var bg_tex := Assets.tex("ui/title_bg")
	if bg_tex != null:
		var bg := TextureRect.new()
		bg.texture = bg_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(bg)
	else:
		var bg2 := ColorRect.new()
		bg2.color = Color(0.06, 0.08, 0.14)
		bg2.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(bg2)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 14)
	center.add_child(holder)

	var title := UIKit.label(str(ProjectSettings.get_setting("application/config/name", "RPG")), 44, UIKit.COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	holder.add_child(title)
	var sub := UIKit.label("Phiêu lưu, đánh quái, lên cấp", 15, Color(0.75, 0.82, 0.95))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	holder.add_child(sub)

	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 10)
	_main_box.custom_minimum_size = Vector2(260, 0)
	holder.add_child(_main_box)
	var b_continue := UIKit.button("Tiếp tục", Vector2(0, 44))
	b_continue.disabled = not Game.has_save()
	b_continue.pressed.connect(func() -> void: continue_requested.emit())
	_main_box.add_child(b_continue)
	var b_new := UIKit.button("Game mới", Vector2(0, 44))
	b_new.pressed.connect(_show_new)
	_main_box.add_child(b_new)
	var b_quit := UIKit.button("Thoát", Vector2(0, 44))
	b_quit.pressed.connect(func() -> void: get_tree().quit())
	_main_box.add_child(b_quit)

	_build_new_box(holder)
	_new_box.visible = false


func _build_new_box(parent: Control) -> void:
	_new_box = VBoxContainer.new()
	_new_box.add_theme_constant_override("separation", 12)
	parent.add_child(_new_box)

	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 8)
	name_row.add_child(UIKit.label("Tên nhân vật:", 14))
	_name_edit = LineEdit.new()
	_name_edit.text = "Hiệp sĩ"
	_name_edit.max_length = 16
	_name_edit.custom_minimum_size = Vector2(200, 34)
	name_row.add_child(_name_edit)
	_new_box.add_child(name_row)

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 10)
	_new_box.add_child(cards)
	var group := ButtonGroup.new()
	for cid in DB.classes.keys():
		var c: Dictionary = DB.classes[cid]
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(170, 96)
		var base: Dictionary = c.get("base", {})
		b.text = "%s\nHP %d   MP %d\nATK %d   DEF %d" % [c.get("name", cid), int(base.get("hp", 0)), int(base.get("mp", 0)), int(base.get("atk", 0)), int(base.get("def", 0))]
		b.pressed.connect(_select_class.bind(str(cid)))
		cards.add_child(b)
		_class_buttons[cid] = b
	_desc = UIKit.label("", 13, Color(0.8, 0.88, 1.0), true)
	_desc.custom_minimum_size = Vector2(540, 40)
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_new_box.add_child(_desc)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var b_back := UIKit.button("Quay lại", Vector2(130, 42))
	b_back.pressed.connect(_show_main)
	var b_go := UIKit.button("Bắt đầu", Vector2(160, 42))
	b_go.pressed.connect(_on_start)
	row.add_child(b_back)
	row.add_child(b_go)
	_new_box.add_child(row)
	_select_class(_selected_class if DB.classes.has(_selected_class) else str(DB.classes.keys()[0]))


func _select_class(cid: String) -> void:
	_selected_class = cid
	if _class_buttons.has(cid):
		(_class_buttons[cid] as Button).button_pressed = true
	_desc.text = str(DB.classes.get(cid, {}).get("desc", ""))


func _show_new() -> void:
	_main_box.visible = false
	_new_box.visible = true


func _show_main() -> void:
	_new_box.visible = false
	_main_box.visible = true


func _on_start() -> void:
	var n := _name_edit.text.strip_edges()
	if n == "":
		n = "Hiệp sĩ"
	new_game_requested.emit(n, _selected_class)
