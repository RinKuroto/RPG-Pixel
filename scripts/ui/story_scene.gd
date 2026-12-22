class_name StoryScene
extends CanvasLayer
## Lớp phủ cảnh cốt truyện: màn hình đen hiện chữ kể chuyện, ảnh trượt dài kèm chữ, hộp thoại có chân dung,
## dải chữ lớn (tên chiêu thức...) và nút "Bỏ qua" nhỏ ở góc trên bên phải.
## StoryRunner điều khiển bằng các hàm play_* (đều await được); lớp này không tự chạy.
## Ảnh trượt: assets/<image>.png (không đuôi); chưa có ảnh thì vẽ nền bằng code theo "style".

signal advanced
signal skipped

const CHARS_PER_SEC := 42.0
const ADVANCE_KEYS: Array = [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]

var skippable: bool = true
var _mode: String = ""  ## "", "text", "slide", "dialogue", "banner"
var _lines: Array = []
var _li: int = -1
var _typed: float = 0.0
var _full: bool = false
var _wait: float = 0.0
var _auto_wait: float = 0.0
var _t: float = 0.0
var _speed: float = CHARS_PER_SEC
var _slide_def: Dictionary = {}
var _slide_dur: float = 6.0
var _slide_t: float = 0.0
var _banner_dur: float = 2.0
var _banner_col: Color = Color(1.0, 0.85, 0.4)
var _done: bool = false

var _root: Control = null
var _black: ColorRect = null
var _text_box: VBoxContainer = null
var _text_label: Label = null
var _hint: Label = null
var _slide_art: SlideArt = null
var _slide_title: Label = null
var _slide_text: Label = null
var _dlg: PanelContainer = null
var _avatar: NpcAvatar = null
var _who: Label = null
var _dlg_text: Label = null
var _dlg_hint: Label = null
var _banner: Label = null
var _skip_btn: Button = null
var _flash: ColorRect = null


class SlideArt extends Control:
	## Nền ảnh trượt: ảnh thật nếu có, không thì vẽ cảnh bằng code (trời, núi, rừng, lửa...).
	var tex: Texture2D = null
	var style: String = "void"
	var t: float = 0.0
	var dur: float = 6.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var k := clampf(t / maxf(0.1, dur), 0.0, 1.0)
		if tex != null:
			# ảnh trượt dài: phóng nhẹ và trôi ngang từ trái sang phải
			var ts := tex.get_size()
			var zoom := 1.12 + 0.10 * k
			var dw := w * zoom
			var dh := h * zoom
			var ox := -w * 0.06 - w * 0.10 * k
			var oy := -(dh - h) * 0.5
			draw_texture_rect(tex, Rect2(ox, oy, dw, dh), false)
			return
		# ---- vẽ tạm bằng code
		var top := Color(0.05, 0.06, 0.12)
		var bot := Color(0.16, 0.18, 0.30)
		match style:
			"forest":
				top = Color(0.05, 0.10, 0.08)
				bot = Color(0.12, 0.24, 0.16)
			"village":
				top = Color(0.10, 0.12, 0.22)
				bot = Color(0.30, 0.24, 0.20)
			"battle":
				top = Color(0.10, 0.04, 0.10)
				bot = Color(0.34, 0.12, 0.14)
			"dawn":
				top = Color(0.16, 0.14, 0.28)
				bot = Color(0.62, 0.42, 0.32)
		draw_rect(Rect2(0, 0, w, h), bot)
		for i in 24:
			var f := float(i) / 24.0
			var c := top.lerp(bot, f)
			draw_rect(Rect2(0, h * f, w, h / 24.0 + 1.0), c)
		# mặt trời / mặt trăng trôi chậm
		var sun_x := w * (0.20 + 0.55 * k)
		var sun_y := h * 0.36
		draw_circle(Vector2(sun_x, sun_y), h * 0.16, Color(1.0, 0.86, 0.55, 0.20))
		draw_circle(Vector2(sun_x, sun_y), h * 0.09, Color(1.0, 0.90, 0.66, 0.85))
		# dãy núi xa
		var pts := PackedVector2Array()
		pts.append(Vector2(0, h))
		for i in 17:
			var fx := float(i) / 16.0
			var fy := h * (0.62 + 0.10 * sin(fx * 7.0 + 0.6) + 0.05 * sin(fx * 17.0))
			pts.append(Vector2(w * fx - w * 0.05 * k, fy))
		pts.append(Vector2(w, h))
		draw_colored_polygon(pts, Color(0.04, 0.05, 0.09, 0.85))
		# hàng cây / cột gần
		for i in 12:
			var fx2 := float(i) / 11.0
			var bx := w * fx2 - w * 0.08 * k
			var bh := h * (0.22 + 0.10 * sin(float(i) * 2.1))
			draw_rect(Rect2(bx - 3.0, h - bh, 6.0, bh), Color(0.02, 0.03, 0.05, 0.95))
			draw_circle(Vector2(bx, h - bh), h * 0.075, Color(0.02, 0.03, 0.05, 0.95))
		# lớp sương mờ
		draw_rect(Rect2(0, h * 0.55, w, h * 0.45), Color(0.0, 0.0, 0.0, 0.25))


func _init() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	_root = Control.new()
	_root.theme = UIKit.build_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_black)

	_slide_art = SlideArt.new()
	_slide_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slide_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slide_art.visible = false
	_root.add_child(_slide_art)

	# chữ kể chuyện giữa màn hình đen
	_text_box = VBoxContainer.new()
	_text_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_box.visible = false
	_root.add_child(_text_box)
	_text_label = UIKit.label("", 20, Color(0.90, 0.92, 0.98), true)
	_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_label.custom_minimum_size = Vector2(620, 0)
	_text_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_text_box.add_child(_text_label)
	_hint = UIKit.label("▼", 14, Color(1, 1, 1, 0.55))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_box.add_child(_hint)

	# tiêu đề + chữ của ảnh trượt
	_slide_title = UIKit.label("", 34, Color(1.0, 0.88, 0.55))
	_slide_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slide_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_slide_title.add_theme_constant_override("outline_size", 6)
	_slide_title.anchor_left = 0.08
	_slide_title.anchor_right = 0.92
	_slide_title.anchor_top = 0.16
	_slide_title.anchor_bottom = 0.16
	_slide_title.offset_bottom = 48.0
	_slide_title.visible = false
	_slide_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_slide_title)

	_slide_text = UIKit.label("", 19, Color(0.94, 0.95, 1.0), true)
	_slide_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slide_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_slide_text.add_theme_constant_override("outline_size", 5)
	_slide_text.anchor_left = 0.14
	_slide_text.anchor_right = 0.86
	_slide_text.anchor_top = 0.70
	_slide_text.anchor_bottom = 0.70
	_slide_text.offset_bottom = 90.0
	_slide_text.visible = false
	_slide_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_slide_text)

	# hộp thoại
	_dlg = PanelContainer.new()
	_dlg.anchor_left = 0.10
	_dlg.anchor_right = 0.90
	_dlg.anchor_top = 1.0
	_dlg.anchor_bottom = 1.0
	_dlg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dlg.offset_bottom = -18.0
	_dlg.custom_minimum_size = Vector2(0, 112)
	_dlg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg.add_theme_stylebox_override("panel", UIKit.box(Color(0.02, 0.02, 0.05, 0.88), Color(0.6, 0.6, 0.72, 0.55), 6, 1, 12))
	_dlg.visible = false
	_root.add_child(_dlg)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg.add_child(row)
	_avatar = NpcAvatar.new()
	row.add_child(_avatar)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(vb)
	_who = UIKit.label("", 15, Color(0.7, 0.9, 1.0))
	vb.add_child(_who)
	_dlg_text = UIKit.label("", 17, Color(0.92, 0.94, 1.0), true)
	_dlg_text.custom_minimum_size = Vector2(300, 50)
	_dlg_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_dlg_text)
	_dlg_hint = UIKit.label("▼", 13, Color(1, 1, 1, 0.6))
	_dlg_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(_dlg_hint)

	# dải chữ lớn (tên chiêu thức)
	_banner = UIKit.label("", 44, Color(1.0, 0.85, 0.4))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_banner)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

	# nút Bỏ qua nhỏ ở góc trên bên phải
	_skip_btn = Button.new()
	_skip_btn.text = "Bỏ qua ▸"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.add_theme_font_size_override("font_size", 12)
	_skip_btn.anchor_left = 1.0
	_skip_btn.anchor_right = 1.0
	_skip_btn.anchor_top = 0.0
	_skip_btn.anchor_bottom = 0.0
	_skip_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip_btn.offset_left = -104.0
	_skip_btn.offset_right = -12.0
	_skip_btn.offset_top = 10.0
	_skip_btn.offset_bottom = 38.0
	_skip_btn.pressed.connect(_on_skip)
	_root.add_child(_skip_btn)


func set_skippable(on: bool) -> void:
	skippable = on
	_skip_btn.visible = on


## Hiện / ẩn toàn bộ lớp phủ (dùng khi cần để lộ thế giới phía sau, ví dụ lúc trận đánh kịch bản diễn ra).
func set_overlay(on: bool) -> void:
	_root.visible = on
	if not on:
		_mode = ""
		_text_box.visible = false
		_slide_art.visible = false
		_slide_title.visible = false
		_slide_text.visible = false
		_dlg.visible = false
		_banner.visible = false
		_black.visible = false
		_flash.color.a = 0.0


func _on_skip() -> void:
	if _mode == "" or _done:
		return
	_done = true
	skipped.emit()
	advanced.emit()


# ------------------------------------------------------------------ chữ kể chuyện trên màn hình đen
## lines: danh sách câu; hiện lần lượt, bấm Space / Enter / E / chuột để qua câu. await đến khi hết.
func play_text(lines: Array, speed: float = CHARS_PER_SEC) -> void:
	_black.visible = true
	_black.color = Color(0, 0, 0, 1)
	_slide_art.visible = false
	_slide_title.visible = false
	_slide_text.visible = false
	_dlg.visible = false
	_banner.visible = false
	_text_box.visible = true
	_lines = []
	for l in lines:
		var s := str(l).strip_edges()
		if s != "":
			_lines.append(s)
	_speed = maxf(8.0, speed)
	_li = -1
	_mode = "text"
	_done = false
	_next_text_line()
	await advanced


func _next_text_line() -> void:
	_li += 1
	if _li >= _lines.size():
		_text_box.visible = false
		_mode = ""
		_done = true
		advanced.emit()
		return
	_text_label.text = str(_lines[_li])
	_text_label.visible_characters = 0
	_typed = 0.0
	_full = false
	_wait = 0.0
	_auto_wait = 1.6 + float(_text_label.text.length()) * 0.045
	_hint.visible = false


# ------------------------------------------------------------------ ảnh trượt dài kèm chữ
## def: {"image": "story/ten_anh", "style": "void|forest|village|battle|dawn", "title": "...", "text": "...", "seconds": 6, "color": "#ffd98a"}
func play_slide(def: Dictionary) -> void:
	_black.visible = false
	_text_box.visible = false
	_dlg.visible = false
	_banner.visible = false
	_slide_def = def
	_slide_dur = clampf(float(def.get("seconds", 6.0)), 1.0, 30.0)
	_slide_t = 0.0
	var img := str(def.get("image", ""))
	var tex: Texture2D = Assets.tex(img) if img != "" else null
	_slide_art.tex = tex
	_slide_art.style = str(def.get("style", "void"))
	_slide_art.dur = _slide_dur
	_slide_art.t = 0.0
	_slide_art.visible = true
	_slide_art.queue_redraw()
	var title := str(def.get("title", ""))
	_slide_title.text = title
	_slide_title.add_theme_color_override("font_color", Color.from_string(str(def.get("color", "#ffd98a")), Color(1.0, 0.85, 0.4)))
	_slide_title.visible = title != ""
	_slide_title.modulate.a = 0.0
	_slide_text.text = str(def.get("text", ""))
	_slide_text.visible = str(def.get("text", "")) != ""
	_slide_text.modulate.a = 0.0
	_mode = "slide"
	_done = false
	await advanced


# ------------------------------------------------------------------ hộp thoại có chân dung
## lines: [{"who": "npc"|"player"|"narrator", "text": "...", "face": "..."}]
func play_dialogue(lines: Array, speaker_def: Dictionary, speaker_id: String, speaker_name: String, color: Color) -> void:
	_black.visible = false
	_text_box.visible = false
	_slide_art.visible = false
	_slide_title.visible = false
	_slide_text.visible = false
	_banner.visible = false
	_dlg.visible = true
	_lines = []
	for raw in lines:
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("text", "")).strip_edges() != "":
			_lines.append(raw)
	_speaker_def = speaker_def
	_speaker_id = speaker_id
	_speaker_name = speaker_name
	_speaker_color = color
	_li = -1
	_mode = "dialogue"
	_done = false
	_next_dialogue_line()
	await advanced


var _speaker_def: Dictionary = {}
var _speaker_id: String = ""
var _speaker_name: String = ""
var _speaker_color: Color = Color(0.7, 0.8, 0.9)


func _next_dialogue_line() -> void:
	_li += 1
	if _li >= _lines.size():
		_dlg.visible = false
		_mode = ""
		_done = true
		advanced.emit()
		return
	var ln: Dictionary = _lines[_li]
	var who := str(ln.get("who", "npc"))
	var face := str(ln.get("face", ""))
	var pname := Game.pd.player_name if Game.pd != null else "Bạn"
	match who:
		"player":
			_who.text = pname
			_who.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
			_dlg_text.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
			_avatar.dimmed = false
			_avatar.show_portrait(Avatars.player_texture(face), Avatars.player_color(), pname)
		"narrator":
			_who.text = ""
			_who.visible = false
			_dlg_text.add_theme_color_override("font_color", Color(0.82, 0.86, 0.95))
			_avatar.dimmed = true
			_avatar.show_portrait(Avatars.texture(_speaker_def, _speaker_id, face), _speaker_color, _speaker_name)
		_:
			_who.text = _speaker_name
			_who.visible = true
			_who.add_theme_color_override("font_color", _speaker_color.lightened(0.25))
			_dlg_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98))
			_avatar.dimmed = false
			_avatar.show_portrait(Avatars.texture(_speaker_def, _speaker_id, face), _speaker_color, _speaker_name)
	_dlg_text.text = StoryScenes.fmt(str(ln.get("text", "")))
	_dlg_text.visible_characters = 0
	_typed = 0.0
	_full = false
	_wait = 0.0
	_auto_wait = maxf(1.0, float(ln.get("seconds", 1.6 + float(_dlg_text.text.length()) * 0.045)))
	_dlg_hint.visible = false


# ------------------------------------------------------------------ dải chữ lớn
func play_banner(text: String, color: Color = Color(1.0, 0.85, 0.4), seconds: float = 2.0) -> void:
	_black.visible = false
	_text_box.visible = false
	_slide_art.visible = false
	_slide_title.visible = false
	_slide_text.visible = false
	_dlg.visible = false
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.visible = true
	_banner.modulate.a = 0.0
	_banner_dur = maxf(0.4, seconds)
	_banner_col = color
	_t = 0.0
	_mode = "banner"
	_done = false
	await advanced


func flash(color: Color, strength: float = 0.6) -> void:
	_flash.color = Color(color.r, color.g, color.b, strength)


# ------------------------------------------------------------------ vòng lặp
func _process(delta: float) -> void:
	var rd := delta
	if _mode == "":
		# làm mờ vệt loé
		if _flash.color.a > 0.0:
			_flash.color.a = maxf(0.0, _flash.color.a - rd * 1.8)
		return
	_t += rd
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - rd * 1.8)
	match _mode:
		"text":
			_tick_text(rd)
		"slide":
			_tick_slide(rd)
		"dialogue":
			_tick_dialogue(rd)
		"banner":
			_tick_banner(rd)


func _tick_text(rd: float) -> void:
	if not _full:
		_typed += rd * _speed
		_text_label.visible_characters = int(_typed)
		if _typed >= float(_text_label.text.length()):
			_full = true
			_text_label.visible_characters = -1
			_hint.visible = true
	else:
		_wait += rd
		_hint.modulate.a = 0.5 + 0.5 * sin(_t * 5.0)
		if _wait >= _auto_wait:
			_next_text_line()


func _tick_slide(rd: float) -> void:
	_slide_t += rd
	_slide_art.t = _slide_t
	_slide_art.queue_redraw()
	var a := clampf(_slide_t / 0.8, 0.0, 1.0)
	_slide_title.modulate.a = a
	_slide_text.modulate.a = clampf((_slide_t - 0.5) / 0.8, 0.0, 1.0)
	if _slide_t >= _slide_dur:
		_slide_art.visible = false
		_slide_title.visible = false
		_slide_text.visible = false
		_mode = ""
		_done = true
		advanced.emit()


func _tick_dialogue(rd: float) -> void:
	if not _full:
		_typed += rd * CHARS_PER_SEC
		_dlg_text.visible_characters = int(_typed)
		if _typed >= float(_dlg_text.text.length()):
			_full = true
			_dlg_text.visible_characters = -1
			_dlg_hint.visible = true
	else:
		_wait += rd
		_dlg_hint.modulate.a = 0.5 + 0.5 * sin(_t * 5.0)
		if _wait >= _auto_wait:
			_next_dialogue_line()


func _tick_banner(rd: float) -> void:
	var k := _t / _banner_dur
	_banner.modulate.a = clampf(k / 0.15, 0.0, 1.0) * clampf((1.0 - k) / 0.25, 0.0, 1.0)
	if _t >= _banner_dur:
		_banner.visible = false
		_mode = ""
		_done = true
		advanced.emit()


# ------------------------------------------------------------------ nhập liệu
func _input(event: InputEvent) -> void:
	if _mode == "" or _done:
		return
	var pressed := false
	if event is InputEventKey:
		var ke := event as InputEventKey
		pressed = ke.pressed and not ke.echo and ADVANCE_KEYS.has(ke.keycode)
	elif event is InputEventMouseButton:
		var me := event as InputEventMouseButton
		pressed = me.pressed and me.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	match _mode:
		"text":
			if not _full:
				_typed = float(_text_label.text.length())
				_text_label.visible_characters = -1
				_full = true
				_hint.visible = true
			else:
				_next_text_line()
		"dialogue":
			if not _full:
				_typed = float(_dlg_text.text.length())
				_dlg_text.visible_characters = -1
				_full = true
				_dlg_hint.visible = true
			else:
				_next_dialogue_line()
		"slide":
			# bấm để qua ảnh trượt
			_slide_t = _slide_dur
		"banner":
			_t = _banner_dur
