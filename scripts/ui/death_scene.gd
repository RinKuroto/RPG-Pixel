class_name DeathScene
extends Control
## Cảnh gục: phát khi người chơi bị quái hạ. Gồm hoạt ảnh gục (người chơi ngã / bị hất văng / tan dần...), làm chậm, rung và nháy màn hình,
## zoom camera, thanh viền điện ảnh, tiêu đề, rồi các câu thoại gõ từng chữ (bấm Space / Enter / E / chuột để qua câu, Esc để bỏ qua cả cảnh).
## Hết cảnh thì phát tín hiệu "finished": Player gọi Game.handle_player_death() (phạt vàng, hồi sinh ở làng).
## Trong phó bản ("lite") cảnh chỉ có hoạt ảnh + tiêu đề, không chặn trò chơi và tự tắt khi người chơi hồi sinh.
## Dữ liệu cảnh: data/death_scenes.json (xem DeathScenes). Xem thử không cần chết: bảng GM > Chế độ thử > Cảnh gục.

signal finished

enum Phase { ANIM, REVIVE, TITLE, BEATS, OUTRO, DONE }

const CHARS_PER_SEC := 42.0
const BAR_RATIO := 0.12
const ADVANCE_KEYS: Array = [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_ESCAPE]

var scene_id: String = ""
var def: Dictionary = {}
var info: Dictionary = {}
var player: Player = null
var lite: bool = false  ## phó bản: không chặn, không thoại
var preview: bool = false  ## GM xem thử: không phạt, không ghi nhớ đã xem
var revive_offer: bool = false  ## trong túi có vật phẩm hồi sinh: hoạt ảnh gục xong thì dừng ở pha REVIVE để hỏi (hoặc tự dùng) trước khi chạy tiêu đề và thoại

var _phase: Phase = Phase.ANIM
var _gt: float = 0.0  ## thời gian trong game (bị làm chậm theo slow-mo)
var _rt: float = 0.0  ## thời gian thực của pha hiện tại
var _rt_total: float = 0.0
var _last_ms: int = 0
var _anim_dur: float = 1.5
var _beats: Array = []
var _bi: int = -1
var _typed: float = 0.0
var _beat_full: bool = false
var _beat_wait: float = 0.0
var _beat_auto: float = 4.0
var _slow_scale: float = 1.0
var _slow_secs: float = 0.0
var _slow_t: float = 0.0
var _shake_amp: float = 0.0
var _shake_t: float = 0.0
var _cleaned: bool = false
var _flash_a: float = 0.0
var _flash_col: Color = Color(1, 0.2, 0.2)
var _zoom_to: float = 1.0
var _dim_col: Color = Color(0, 0, 0)
var _dim_alpha: float = 0.7
var _bars_on: bool = true
var _title_col: Color = Color(1.0, 0.35, 0.3)
var _title_secs: float = 2.0
var _fx_t: float = 0.0
var _burst_done: bool = false
var _out_t: float = 0.0
var _emitted: bool = false
var _skippable: bool = true
var _revive_started: bool = false

var _dim: ColorRect = null
var _flash: ColorRect = null
var _bar_top: ColorRect = null
var _bar_bot: ColorRect = null
var _title_box: VBoxContainer = null
var _title: Label = null
var _sub: Label = null
var _box: PanelContainer = null
var _who: Label = null
var _text: Label = null
var _hint: Label = null
var _skip_hint: Label = null


func setup(p_player: Player, p_id: String, p_def: Dictionary, p_info: Dictionary, p_lite: bool, p_preview: bool = false, p_revive_offer: bool = false) -> void:
	player = p_player
	revive_offer = p_revive_offer and not p_lite and not p_preview
	scene_id = p_id
	def = p_def
	info = p_info
	lite = p_lite
	preview = p_preview
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Node này đã nằm trong cây (HUD add_child rồi mới gọi setup): set_anchors_preset() lúc này chỉ đổi neo và GIỮ NGUYÊN hình chữ nhật 0x0,
	# nên thanh viền, màn tối, tiêu đề và hộp thoại đều có kích thước 0 (vô hình dù các pha vẫn chạy). Phải đặt cả neo lẫn offset.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if lite else Control.MOUSE_FILTER_STOP
	z_index = 100
	_read_def()
	_build()
	_start()


# ------------------------------------------------------------------ đọc dữ liệu
func _col(key: String, fallback: Color) -> Color:
	return Color.from_string(str(def.get(key, "")), fallback)


func _read_def() -> void:
	_anim_dur = clampf(float(def.get("anim_seconds", 1.5)), 0.4, 8.0)
	var sl: Variant = def.get("slowmo", {})
	if typeof(sl) == TYPE_DICTIONARY and not lite:
		_slow_scale = clampf(float((sl as Dictionary).get("scale", 0.4)), 0.1, 1.0)
		_slow_secs = clampf(float((sl as Dictionary).get("seconds", 0.8)), 0.0, 5.0)
	_shake_amp = clampf(float(def.get("shake", 0.0)), 0.0, 40.0)
	_zoom_to = clampf(float(def.get("zoom", 1.0)), 1.0, 3.0)
	var fl := str(def.get("flash", ""))
	if fl != "":
		_flash_col = Color.from_string(fl, Color(1, 0.2, 0.2))
		_flash_a = 0.55
	var dm: Variant = def.get("dim", {})
	if typeof(dm) == TYPE_DICTIONARY:
		_dim_col = Color.from_string(str((dm as Dictionary).get("color", "#000000")), Color.BLACK)
		_dim_alpha = clampf(float((dm as Dictionary).get("alpha", 0.7)), 0.0, 1.0)
	_bars_on = bool(def.get("bars", true)) and not lite
	_title_col = _col("title_color", Color(1.0, 0.35, 0.3))
	_title_secs = clampf(float(def.get("title_seconds", 2.0)), 0.5, 10.0)
	_skippable = bool(def.get("skippable", true))
	_beats = []
	if not lite:
		var bs: Variant = def.get("beats", [])
		var seen := 0
		if Game.pd != null:
			seen = int(Game.pd.death_seen.get(scene_id, 0))
		if typeof(bs) == TYPE_ARRAY and not (bool(def.get("first_only", false)) and seen > 0 and not preview):
			for b in bs:
				if typeof(b) == TYPE_DICTIONARY and str((b as Dictionary).get("text", "")) != "":
					_beats.append(b)
	if Game.pd != null and not preview:
		Game.pd.death_seen[scene_id] = int(Game.pd.death_seen.get(scene_id, 0)) + 1


# ------------------------------------------------------------------ dựng giao diện
func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build() -> void:
	_dim = _rect(Color(_dim_col.r, _dim_col.g, _dim_col.b, 0.0))
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_bar_top = _rect(Color.BLACK)
	_bar_bot = _rect(Color.BLACK)
	_bar_top.visible = _bars_on
	_bar_bot.visible = _bars_on
	add_child(_bar_top)
	add_child(_bar_bot)

	_title_box = VBoxContainer.new()
	_title_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.modulate.a = 0.0
	if lite:
		_title_box.alignment = BoxContainer.ALIGNMENT_BEGIN
		_title_box.offset_top = 90.0
	else:
		_title_box.offset_top = -60.0
	add_child(_title_box)
	_title = UIKit.label(DeathScenes.fmt(str(def.get("title", "GỤC NGÃ")), info), 22 if lite else 40, _title_col)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_title.add_theme_constant_override("outline_size", 6)
	_title_box.add_child(_title)
	_sub = UIKit.label(DeathScenes.fmt(str(def.get("subtitle", "")), info), 14 if lite else 18, Color(0.88, 0.9, 0.95))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_sub.add_theme_constant_override("outline_size", 4)
	_title_box.add_child(_sub)

	_box = PanelContainer.new()
	_box.anchor_left = 0.12
	_box.anchor_right = 0.88
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_bottom = -(get_viewport_rect().size.y * BAR_RATIO + 14.0)
	_box.custom_minimum_size = Vector2(0, 92)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", UIKit.box(Color(0.02, 0.02, 0.05, 0.82), Color(0.6, 0.6, 0.72, 0.55), 6, 1, 12))
	_box.visible = false
	add_child(_box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(vb)
	_who = UIKit.label("", 15, Color(0.7, 0.9, 1.0))
	vb.add_child(_who)
	_text = UIKit.label("", 17, Color(0.92, 0.94, 1.0), true)
	_text.custom_minimum_size = Vector2(300, 44)
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_text)
	_hint = UIKit.label("▼", 13, Color(1, 1, 1, 0.6))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(_hint)

	_skip_hint = UIKit.label("Esc: bỏ qua", 12, Color(1, 1, 1, 0.5))
	_skip_hint.anchor_left = 1.0
	_skip_hint.anchor_right = 1.0
	_skip_hint.anchor_top = 1.0
	_skip_hint.anchor_bottom = 1.0
	_skip_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip_hint.offset_right = -16.0
	_skip_hint.offset_bottom = -(get_viewport_rect().size.y * BAR_RATIO * 0.3)
	_skip_hint.visible = _skippable and not lite
	add_child(_skip_hint)

	_flash = _rect(Color(_flash_col.r, _flash_col.g, _flash_col.b, 0.0))
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)


# ------------------------------------------------------------------ bắt đầu
func _start() -> void:
	_last_ms = Time.get_ticks_msec()
	if not lite:
		Game.ui_blocking = true
		if Game.hud != null:
			Game.hud.close_all_panels()
		Engine.time_scale = _slow_scale if _slow_secs > 0.0 else 1.0
	# người chơi: hoạt ảnh gục (hình riêng nếu có)
	var spr: Dictionary = {}
	var sv: Variant = def.get("sprite", {})
	if typeof(sv) == TYPE_DICTIONARY and not (sv as Dictionary).is_empty():
		var s2: Dictionary = (sv as Dictionary).duplicate()
		s2["path"] = str(s2.get("path", "")).replace("{class}", Game.pd.class_id if Game.pd != null else "")
		if Assets.tex(str(s2["path"])) != null:
			spr = s2
			if not def.has("anim_seconds"):
				_anim_dur = clampf(float(int(s2.get("frames", 4))) / maxf(1.0, float(s2.get("fps", 8))) + 0.4, 0.6, 8.0)
	var anim := str(def.get("anim", "none" if not spr.is_empty() else "collapse"))
	if not DeathScenes.ANIMS.has(anim):
		anim = "collapse"
	var from_pos: Vector2 = info.get("pos", Vector2.ZERO)
	player.begin_death(anim, _anim_dur, spr, from_pos, bool(info.get("has_pos", false)))
	_sfx()
	if Game.world != null:
		Game.world.spawn_effect("ring", player.global_position, 40.0, _flash_col, 0.5)
	_set_dim(0.0)


func _sfx() -> void:
	var path := str(def.get("sfx", ""))
	if path == "":
		return
	var st := Assets.audio(path)
	if st == null:
		return
	var ap := AudioStreamPlayer.new()
	ap.stream = st
	add_child(ap)
	ap.play()


# ------------------------------------------------------------------ vòng lặp
func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	var rd := minf(0.1, float(now - _last_ms) / 1000.0)
	_last_ms = now
	_rt += rd
	_rt_total += rd
	_fx_t += rd
	_shake_t += rd
	if player == null or not is_instance_valid(player):
		_cleanup()
		return
	if not preview and not player.dead and _phase != Phase.DONE:  # đã hồi sinh (phó bản) hoặc bị GM hồi
		_cleanup()
		return
	_gt += delta
	player.death_t = _gt
	_update_slowmo(rd)
	_update_camera(rd)
	_update_flash(rd)
	_update_bars()
	match _phase:
		Phase.ANIM:
			_tick_anim(rd)
		Phase.REVIVE:
			_tick_revive()
		Phase.TITLE:
			_tick_title(rd)
		Phase.BEATS:
			_tick_beats(rd)
		Phase.OUTRO:
			_tick_outro(rd)
		_:
			pass
	if lite and _rt_total > 30.0:
		_cleanup()


func _update_slowmo(rd: float) -> void:
	if lite or _slow_secs <= 0.0:
		return
	_slow_t += rd
	var sc := _slow_scale
	if _slow_t > _slow_secs:
		sc = lerpf(_slow_scale, 1.0, clampf((_slow_t - _slow_secs) / 0.4, 0.0, 1.0))
	Engine.time_scale = sc
	if _slow_t > _slow_secs + 0.4:
		_slow_secs = 0.0
		Engine.time_scale = 1.0


func _update_camera(rd: float) -> void:
	var cam: Camera2D = player.camera
	if cam == null:
		return
	var z := lerpf(cam.zoom.x, _zoom_to, clampf(rd * 3.0, 0.0, 1.0)) if _phase != Phase.DONE else cam.zoom.x
	cam.zoom = Vector2(z, z)
	var amp := _shake_amp * exp(-3.2 * _shake_t)
	cam.offset = Vector2(0, -16) + (Vector2(randf_range(-amp, amp), randf_range(-amp, amp)) if amp > 0.3 else Vector2.ZERO)


func _update_flash(rd: float) -> void:
	if _flash_a > 0.0:
		_flash_a = maxf(0.0, _flash_a - rd * 1.6)
	_flash.color = Color(_flash_col.r, _flash_col.g, _flash_col.b, _flash_a)


func _update_bars() -> void:
	if not _bars_on:
		return
	var sz := size
	var bh := sz.y * BAR_RATIO
	var k := clampf(_rt_total / 0.6, 0.0, 1.0)
	if _phase == Phase.DONE:
		k = 1.0
	k = 1.0 - pow(1.0 - k, 3.0)
	_bar_top.position = Vector2(0, -bh + bh * k)
	_bar_top.size = Vector2(sz.x, bh)
	_bar_bot.position = Vector2(0, sz.y - bh * k)
	_bar_bot.size = Vector2(sz.x, bh)


func _set_dim(a: float) -> void:
	_dim.color = Color(_dim_col.r, _dim_col.g, _dim_col.b, a)


# ------------------------------------------------------------------ các pha
func _tick_anim(_rd: float) -> void:
	var k := clampf(_gt / _anim_dur, 0.0, 1.0)
	if not lite:
		_set_dim(_dim_alpha * clampf((k - 0.35) / 0.65, 0.0, 1.0))
	if player.death_anim() == "shatter" and not _burst_done and k > 0.12:
		_burst_done = true
		_shatter_burst()
	if (_gt >= _anim_dur and _rt_total >= _anim_dur * 0.4) or _rt_total > _anim_dur * 3.0 + 1.0:
		if revive_offer:
			_goto(Phase.REVIVE)
		else:
			_goto(Phase.TITLE)


## Hoạt ảnh gục đã xong, người chơi nằm trên đất: hỏi dùng vật phẩm hồi sinh (Player lo hộp thoại và việc tiêu hao vật phẩm).
## Dùng thì player.dead = false và _process tự dọn cảnh; không dùng (hoặc hết giờ) thì chạy tiếp tiêu đề và thoại như thường.
func _tick_revive() -> void:
	if not _revive_started:  # lần đầu vào pha này: mở hộp hỏi
		_revive_started = true
		player.begin_revive_offer()
		return
	if not player.revive_pending:
		_goto(Phase.TITLE)


func _shatter_burst() -> void:
	if Game.world == null:
		return
	var c := player.global_position + Vector2(0, -14)
	Game.world.spawn_effect("ring", c, 60.0, _flash_col, 0.7)
	for i in 14:
		var p := c + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 34.0)
		Game.world.spawn_effect("hit", p, randf_range(8.0, 16.0), _flash_col.lerp(Color.WHITE, randf() * 0.5), randf_range(0.35, 0.8))


func _goto(p: Phase) -> void:
	_phase = p
	_rt = 0.0
	_skip_hint.visible = _skippable and not lite and p != Phase.REVIVE
	if p == Phase.BEATS:
		_next_beat()


func _tick_title(_rd: float) -> void:
	var a := clampf(_rt / 0.6, 0.0, 1.0)
	_title_box.modulate.a = a
	if lite:  # phó bản: giữ tiêu đề tới khi hồi sinh (xem thử thì tắt sau vài giây)
		if preview and _rt >= 2.5:
			_goto(Phase.OUTRO)
		return
	if _rt >= _title_secs:
		_title_box.modulate.a = 1.0
		_goto(Phase.BEATS if not _beats.is_empty() else Phase.OUTRO)


func _next_beat() -> void:
	_bi += 1
	if _bi >= _beats.size():
		_box.visible = false
		_goto(Phase.OUTRO)
		return
	var b: Dictionary = _beats[_bi]
	var who := str(b.get("who", "narrator"))
	var txt := DeathScenes.fmt(str(b.get("text", "")), info)
	_title_box.modulate.a = 0.0
	_box.visible = true
	match who:
		"narrator":
			_who.text = ""
			_who.visible = false
			_text.add_theme_color_override("font_color", Color(0.82, 0.86, 0.95))
		"player":
			_who.text = Game.pd.player_name if Game.pd != null else "Bạn"
			_who.visible = true
			_who.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
			_text.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		"killer":
			_who.text = str(info.get("name", "Kẻ địch"))
			_who.visible = true
			_who.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
			_text.add_theme_color_override("font_color", Color(1.0, 0.9, 0.88))
		_:
			_who.text = DeathScenes.fmt(who, info)
			_who.visible = true
			_who.add_theme_color_override("font_color", Color.from_string(str(b.get("color", "#ffd98a")), Color(1.0, 0.85, 0.5)))
			_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98))
	_text.text = txt
	_text.visible_characters = 0
	_typed = 0.0
	_beat_full = false
	_beat_wait = 0.0
	_beat_auto = maxf(0.8, float(b.get("seconds", 1.2 + float(txt.length()) * 0.05)))
	_hint.visible = false
	if b.has("shake"):
		_shake_amp = clampf(float(b["shake"]), 0.0, 40.0)
		_shake_t = 0.0
	if str(b.get("flash", "")) != "":
		_flash_col = Color.from_string(str(b["flash"]), Color(1, 0.2, 0.2))
		_flash_a = 0.5


func _tick_beats(rd: float) -> void:
	_set_dim(_dim_alpha)
	if not _beat_full:
		_typed += rd * CHARS_PER_SEC
		_text.visible_characters = int(_typed)
		if _typed >= float(_text.text.length()):
			_beat_full = true
			_text.visible_characters = -1
			_hint.visible = true
	else:
		_beat_wait += rd
		_hint.modulate.a = 0.5 + 0.5 * sin(_fx_t * 5.0)
		if _beat_wait >= _beat_auto:
			_next_beat()


func _enter_outro() -> void:
	_box.visible = false
	_goto(Phase.OUTRO)


func _tick_outro(rd: float) -> void:
	_out_t += rd
	var k := clampf(_out_t / 0.7, 0.0, 1.0)
	_title_box.modulate.a = maxf(0.0, _title_box.modulate.a - rd * 3.0)
	if preview:
		# xem thử: tắt dần cảnh rồi trả người chơi về như cũ
		_set_dim(_dim_alpha * (1.0 - k))
		if _out_t >= 0.8:
			_cleanup()
		return
	_dim.color = Color(0, 0, 0, maxf(_dim.color.a, k))
	if _out_t >= 0.8 and not _emitted:
		_emitted = true
		_phase = Phase.DONE
		finished.emit()
		var t := create_tween()
		t.tween_interval(1.2)  # giữ màn đen cho tới khi Main đổi map xong
		t.tween_callback(_cleanup)


# ------------------------------------------------------------------ nhập liệu
func _input(event: InputEvent) -> void:
	if lite or _phase == Phase.DONE or _phase == Phase.REVIVE:  # pha REVIVE: để hộp hỏi hồi sinh tự nhận chuột và phím
		return
	var pressed := false
	if event is InputEventKey:
		var ke := event as InputEventKey
		pressed = ke.pressed and not ke.echo and ADVANCE_KEYS.has(ke.keycode)   # chỉ Space / Enter / E / Esc, tránh lỡ tay bấm phím di chuyển khi vừa gục
	elif event is InputEventMouseButton:
		var me := event as InputEventMouseButton
		pressed = me.pressed and me.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	else:
		return
	if not pressed:
		return
	get_viewport().set_input_as_handled()  # chặn phím tắt khác trong lúc xem cảnh
	if event.is_action_pressed("cancel"):
		if _skippable and _phase != Phase.OUTRO:
			_enter_outro()
		return
	match _phase:
		Phase.TITLE:
			if _rt > 0.4:
				_goto(Phase.BEATS if not _beats.is_empty() else Phase.OUTRO)
		Phase.BEATS:
			if not _beat_full:
				_typed = float(_text.text.length())
				_text.visible_characters = -1
				_beat_full = true
				_hint.visible = true
			else:
				_next_beat()
		_:
			pass


# ------------------------------------------------------------------ dọn dẹp
func _cleanup() -> void:
	if _cleaned:
		return
	_cleaned = true
	_phase = Phase.DONE
	Engine.time_scale = 1.0
	if not lite:
		Game.ui_blocking = false
	if player != null and is_instance_valid(player):
		var cam: Camera2D = player.camera
		if cam != null:
			cam.zoom = Vector2.ONE
			cam.offset = Vector2(0, -16)
		if preview:
			player.end_death_preview()
	queue_free()


func _exit_tree() -> void:
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
	if not lite and not _cleaned:
		Game.ui_blocking = false
