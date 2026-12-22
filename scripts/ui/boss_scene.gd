class_name BossScene
extends Control
## Cảnh của Boss ngẫu nhiên và của NPC hóa Boss: màn hình tối lại, hiện thanh viền điện ảnh, loé sáng, rung, tiêu đề lớn,
## rồi các câu thoại gõ từng chữ có ảnh chân dung (xem Avatars). Space / Enter / E / bấm chuột: qua câu; Esc: bỏ qua cả cảnh.
## Trong lúc phát, Game.cutscene = true nên quái đứng yên, và HUD khoá điều khiển (BossScene nằm trong HUD._all_panels).
##
## Dữ liệu cảnh (dùng chung cho "intro" / "outro" của Boss ngẫu nhiên và "scene" của NPC hóa Boss):
##   title, subtitle   chữ lớn (bỏ trống = không có màn tiêu đề)
##   color             màu tiêu đề (mặc định đỏ cam)
##   title_seconds     thời gian màn tiêu đề (mặc định 2.2)
##   flash             màu loé sáng lúc mở màn (bỏ trống = không loé)
##   shake             độ rung lúc mở màn (0 - 30)
##   bars              có thanh viền đen trên / dưới (mặc định true)
##   skippable         cho bỏ qua bằng Esc (mặc định true)
##   lines             [{"who": "npc" | "player" | "narrator" | "tên riêng", "text": "...", "face": "angry"}]
##                     "npc" là chính Boss / NPC đang nói; {player} trong text được thay bằng tên người chơi.

signal finished

const CHARS_PER_SEC := 44.0
const BAR_RATIO := 0.11
const ADVANCE_KEYS: Array = [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]

enum Phase { IDLE, TITLE, LINES, OUT }

var def: Dictionary = {}
var speaker_def: Dictionary = {}  ## dữ liệu có thể chứa "avatar" (quái hoặc NPC)
var speaker_id: String = ""
var speaker_name: String = ""
var speaker_color: Color = Color(1.0, 0.4, 0.3)

var _phase: Phase = Phase.IDLE
var _t: float = 0.0
var _lines: Array = []
var _li: int = -1
var _typed: float = 0.0
var _full: bool = false
var _title_secs: float = 2.2
var _shake: float = 0.0
var _skippable: bool = true
var _done_cb: Callable = Callable()

var _dim: ColorRect = null
var _bar_top: ColorRect = null
var _bar_bot: ColorRect = null
var _flash: ColorRect = null
var _title_box: VBoxContainer = null
var _title: Label = null
var _sub: Label = null
var _box: PanelContainer = null
var _avatar: NpcAvatar = null
var _who: Label = null
var _text: Label = null
var _hint: Label = null
var _skip: Label = null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	_build()
	hide()


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build() -> void:
	_dim = _rect(Color(0, 0, 0, 0))
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_bar_top = _rect(Color.BLACK)
	_bar_bot = _rect(Color.BLACK)
	add_child(_bar_top)
	add_child(_bar_bot)
	_title_box = VBoxContainer.new()
	_title_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.offset_top = -40.0
	add_child(_title_box)
	_title = UIKit.label("", 40, Color(1.0, 0.35, 0.25))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_title.add_theme_constant_override("outline_size", 6)
	_title_box.add_child(_title)
	_sub = UIKit.label("", 18, Color(0.9, 0.92, 0.97))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_sub.add_theme_constant_override("outline_size", 4)
	_title_box.add_child(_sub)

	_box = PanelContainer.new()
	_box.anchor_left = 0.1
	_box.anchor_right = 0.9
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", UIKit.box(Color(0.02, 0.02, 0.05, 0.86), Color(0.6, 0.6, 0.72, 0.55), 6, 1, 12))
	add_child(_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(row)
	_avatar = NpcAvatar.new()
	row.add_child(_avatar)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(vb)
	_who = UIKit.label("", 15, Color(0.7, 0.9, 1.0))
	vb.add_child(_who)
	_text = UIKit.label("", 17, Color(0.92, 0.94, 1.0), true)
	_text.custom_minimum_size = Vector2(300, 66)
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_text)
	_hint = UIKit.label("▼", 13, Color(1, 1, 1, 0.6))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(_hint)

	_skip = UIKit.label("Esc: bỏ qua", 12, Color(1, 1, 1, 0.5))
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.anchor_top = 1.0
	_skip.anchor_bottom = 1.0
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip.offset_right = -16.0
	_skip.offset_bottom = -6.0
	add_child(_skip)
	_flash = _rect(Color(1, 1, 1, 0))
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)


## Phát cảnh qua BossScene của HUD. Không có HUD hoặc cảnh rỗng thì gọi on_done ngay.
static func run(scene: Dictionary, p_speaker_def: Dictionary, p_speaker_id: String, p_speaker_name: String, p_color: Color, on_done: Callable = Callable()) -> void:
	var hud: Variant = Game.hud
	var bs: Variant = hud.get("boss_scene") if hud != null else null
	if bs == null or scene.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	(bs as BossScene).play(scene, p_speaker_def, p_speaker_id, p_speaker_name, p_color, on_done)


## Phát một cảnh. p_def là dữ liệu cảnh (xem đầu file); p_speaker_def là dữ liệu của Boss / NPC (để lấy "avatar"); on_done gọi khi xong (kể cả khi bỏ qua).
func play(p_def: Dictionary, p_speaker_def: Dictionary, p_speaker_id: String, p_speaker_name: String, p_color: Color, on_done: Callable = Callable()) -> void:
	if _phase != Phase.IDLE:
		return
	def = p_def
	speaker_def = p_speaker_def
	speaker_id = p_speaker_id
	speaker_name = p_speaker_name
	speaker_color = p_color
	_done_cb = on_done
	_lines = []
	for raw in def.get("lines", []):
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("text", "")).strip_edges() != "":
			_lines.append(raw)
	_title_secs = clampf(float(def.get("title_seconds", 2.2)), 0.5, 10.0)
	_shake = clampf(float(def.get("shake", 0.0)), 0.0, 30.0)
	_skippable = bool(def.get("skippable", true))
	var bars := bool(def.get("bars", true))
	_bar_top.visible = bars
	_bar_bot.visible = bars
	_skip.visible = _skippable
	var tcol := Color.from_string(str(def.get("color", "")), Color(1.0, 0.35, 0.25))
	_title.text = str(def.get("title", ""))
	_title.add_theme_color_override("font_color", tcol)
	_sub.text = str(def.get("subtitle", ""))
	_title_box.modulate.a = 0.0
	_box.hide()
	_dim.color.a = 0.0
	var fl := str(def.get("flash", ""))
	if fl != "":
		var fc := Color.from_string(fl, Color.WHITE)
		_flash.color = Color(fc.r, fc.g, fc.b, 0.7)
	else:
		_flash.color.a = 0.0
	_layout_bars()
	_t = 0.0
	# Đóng các bảng khác TRƯỚC khi hiện cảnh (cảnh cũng nằm trong danh sách bảng của HUD, đóng sau sẽ tự ẩn luôn cảnh).
	if Game.hud != null and Game.hud.has_method("close_all_panels"):
		Game.hud.close_all_panels()
	Game.cutscene = true
	Game.ui_blocking = true
	show()
	if str(def.get("title", "")) != "":
		_phase = Phase.TITLE
	else:
		_start_lines()


func _layout_bars() -> void:
	var h := get_viewport_rect().size.y * BAR_RATIO
	_bar_top.anchor_right = 1.0
	_bar_top.offset_bottom = h
	_bar_bot.anchor_right = 1.0
	_bar_bot.anchor_top = 1.0
	_bar_bot.anchor_bottom = 1.0
	_bar_bot.offset_top = -h
	_box.offset_bottom = -(h + 10.0) if _bar_top.visible else -16.0


func _start_lines() -> void:
	if _lines.is_empty():
		_phase = Phase.OUT
		_t = 0.0
		return
	_phase = Phase.LINES
	_title_box.modulate.a = 0.0
	_li = -1
	_next_line()


func _next_line() -> void:
	_li += 1
	if _li >= _lines.size():
		_phase = Phase.OUT
		_t = 0.0
		_box.hide()
		return
	var ln: Dictionary = _lines[_li]
	var who := str(ln.get("who", "npc"))
	var face := str(ln.get("face", ""))
	var pname := Game.pd.player_name if Game.pd != null else ""
	match who:
		"player":
			_who.text = pname
			_who.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
			_avatar.dimmed = false
			_avatar.show_portrait(Avatars.player_texture(face), Avatars.player_color(), pname)
		"narrator":
			_who.text = ""
			_avatar.dimmed = true
			_avatar.show_portrait(Avatars.texture(speaker_def, speaker_id, face), speaker_color, speaker_name)
		"npc", "":
			_who.text = speaker_name
			_who.add_theme_color_override("font_color", speaker_color.lightened(0.25))
			_avatar.dimmed = false
			_avatar.show_portrait(Avatars.texture(speaker_def, speaker_id, face), speaker_color, speaker_name)
		_:
			_who.text = who
			_who.add_theme_color_override("font_color", speaker_color.lightened(0.25))
			_avatar.dimmed = false
			_avatar.show_portrait(Avatars.texture(speaker_def, speaker_id, face), speaker_color, who)
	_text.text = str(ln.get("text", "")).replace("{player}", pname)
	_typed = 0.0
	_full = false
	_text.visible_characters = 0
	_hint.visible = false
	_box.show()


func _process(delta: float) -> void:
	if _phase == Phase.IDLE:
		return
	_t += delta
	_dim.color.a = minf(0.62, _dim.color.a + delta * 1.6) if _phase != Phase.OUT else maxf(0.0, _dim.color.a - delta * 2.2)
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 1.5)
	if _shake > 0.0 and _t < 0.7:
		var k := _shake * (1.0 - _t / 0.7)
		_title_box.position = Vector2(randf_range(-k, k), randf_range(-k, k))
	else:
		_title_box.position = Vector2.ZERO
	match _phase:
		Phase.TITLE:
			var a := 1.0
			if _t < 0.4:
				a = _t / 0.4
			elif _t > _title_secs - 0.4:
				a = maxf(0.0, (_title_secs - _t) / 0.4)
			_title_box.modulate.a = a
			if _t >= _title_secs:
				_start_lines()
		Phase.LINES:
			if not _full:
				_typed += delta * CHARS_PER_SEC
				_text.visible_characters = int(_typed)
				if int(_typed) >= _text.text.length():
					_finish_typing()
		Phase.OUT:
			if _t >= 0.35:
				_end()


func _finish_typing() -> void:
	_full = true
	_text.visible_characters = -1
	_hint.visible = true


func _input(event: InputEvent) -> void:
	if _phase == Phase.IDLE:
		return
	var pressed := false
	var is_skip := false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_ESCAPE:
				pressed = true
				is_skip = true
			elif ADVANCE_KEYS.has(ke.keycode):
				pressed = true
	elif event is InputEventMouseButton:
		var me := event as InputEventMouseButton
		pressed = me.pressed and me.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	else:
		return
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if is_skip:
		if _skippable and _phase != Phase.OUT:
			_phase = Phase.OUT
			_t = 0.0
			_box.hide()
			_title_box.modulate.a = 0.0
		return
	match _phase:
		Phase.TITLE:
			if _t > 0.5:
				_start_lines()
		Phase.LINES:
			if not _full:
				_finish_typing()
			else:
				_next_line()


func _end() -> void:
	_phase = Phase.IDLE
	hide()
	_title_box.position = Vector2.ZERO
	Game.cutscene = false
	var cb := _done_cb
	_done_cb = Callable()
	finished.emit()
	if cb.is_valid():
		cb.call()


func _exit_tree() -> void:
	if _phase != Phase.IDLE:
		Game.cutscene = false
