class_name ChestAnim
extends Control
## Hoạt ảnh mở rương báu: lớp phủ toàn màn hình hiện khi người chơi bấm Mở một rương (vật phẩm loại "chest").
##
## Diễn biến (màu theo phẩm chất của rương: Vàng / Tím / Cam / Đỏ, hạng càng cao càng lâu và càng rực):
##   1. Màn hình tối lại, rương hiện lên;  2. rương rung mạnh dần, tia sáng và đốm sáng bốc lên;
##   3. nắp bật tung, loá sáng, cột sáng và vòng sóng toả ra;  4. phần thưởng bay ra từng món một (món hiếm nhất ra sau cùng,
##   có vầng sáng riêng);  5. nút "Mở tiếp" (nếu túi còn rương cùng loại) và "Đóng".
## Bấm chuột / Space / Enter / Esc khi đang chạy = tua nhanh tới kết quả, bấm lần nữa = đóng.
##
## Phần thưởng đã vào túi trước khi hoạt ảnh bắt đầu (PlayerData._open_chest), nên tắt game giữa chừng cũng không mất đồ.
## Từng dòng nhật ký "+ món" được ghi đúng lúc món đó lộ ra (tua nhanh / đóng sớm thì ghi nốt các dòng còn lại).
##
## Hình ảnh (tuỳ chọn, thiếu thì game tự vẽ rương bằng code theo màu phẩm chất):
##   assets/chests/<id rương>_closed.png  rương đóng (hoặc assets/chests/<id>.png; nếu cũng không có thì dùng icon của vật phẩm)
##   assets/chests/<id rương>_open.png    rương mở (không có thì giữ hình đóng và chỉ có hiệu ứng nổ sáng)
## Âm thanh (tuỳ chọn): assets/audio/chest_shake, chest_open, chest_reveal, chest_rare (.ogg / .wav / .mp3);
##   đổi tên bằng config.chest_anim.sfx = {"shake": "audio/...", "open": ..., "reveal": ..., "rare": ...}.
## Cấu hình: data/config.json → "chest_anim": {"enabled", "speed", "shake_time", "reveal_gap"}.

const CARD_W := 124.0
const CARD_H := 116.0
const ICON := 56.0
const GAP := 8.0
const MAX_PER_ROW := 5
const MAX_PARTICLES := 220
const T_IN := 0.30  ## rương hiện ra mất bấy nhiêu giây
const T_AFTER_OPEN := 0.45  ## từ lúc bật nắp tới khi thẻ phần thưởng đầu tiên bay ra
const WOOD := Color(0.40, 0.25, 0.12)
const DARK := Color(0.05, 0.035, 0.03)

var _chest_id: String = ""
var _items: Array = []  ## phần thưởng đã gom và sắp xếp (Chests.describe + "ord", "score")
var _cards: Array = []  ## Control từng thẻ phần thưởng, cùng thứ tự _items
var _card_pos: Array = []  ## vị trí đích của từng thẻ (cập nhật trong _layout)
var _queue: Array = []  ## các lần mở rương tới khi đang phát: [{"id", "results"}]
var _parts: Array = []

var _t: float = 0.0
var _speed: float = 1.0
var _t_open: float = 1.3  ## thời điểm bật nắp
var _t_reveal: float = 1.75  ## thời điểm thẻ đầu tiên bay ra
var _t_end: float = 3.0  ## thời điểm xong hết (hiện nút)
var _gap: float = 0.32
var _col: Color = Color.WHITE
var _rank: int = 2
var _done: bool = false
var _burst_done: bool = false
var _silent: bool = false  ## đang tua nhanh: bỏ qua hiệu ứng / âm thanh, chỉ ghi nhật ký
var _logged: int = 0
var _spark_acc: float = 0.0
var _tex_closed: Texture2D = null
var _tex_open: Texture2D = null
var _rng := RandomNumberGenerator.new()

var _title: Label = null
var _hint: Label = null
var _more_btn: Button = null
var _close_btn: Button = null


static func cfg() -> Dictionary:
	var c: Variant = DB.cfg("chest_anim", {})
	return (c as Dictionary) if typeof(c) == TYPE_DICTIONARY else {}


## Hoạt ảnh có được bật không (config.chest_anim.enabled, mặc định bật).
static func enabled() -> bool:
	return bool(cfg().get("enabled", true))


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()

	_title = UIKit.label("", 24, Color.WHITE)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_constant_override("outline_size", 5)
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_child(_title)

	_hint = UIKit.label("", 13, Color(0.75, 0.8, 0.9))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)

	_more_btn = UIKit.button("Mở tiếp", Vector2(150, 38))
	_more_btn.pressed.connect(_on_more)
	add_child(_more_btn)
	_close_btn = UIKit.button("Đóng", Vector2(120, 38))
	_close_btn.pressed.connect(_close)
	add_child(_close_btn)

	resized.connect(_layout)
	hide()
	visibility_changed.connect(_on_visibility_changed)


# ------------------------------------------------------------------ điều khiển
## Bắt đầu phát hoạt ảnh cho một lần mở rương (đang phát thì xếp hàng chờ).
func play(chest_id: String, results: Array) -> void:
	if visible and _chest_id != "":
		_queue.append({"id": chest_id, "results": results})
		return
	_start(chest_id, results)


func _start(chest_id: String, results: Array) -> void:
	var c := cfg()
	_chest_id = chest_id
	_rank = DB.quality_rank(chest_id)
	_col = DB.quality_color(chest_id) if _rank >= 0 else Color(0.95, 0.8, 0.45)
	_speed = clampf(float(c.get("speed", 1.0)), 0.25, 4.0)
	var shake := clampf(float(c.get("shake_time", 1.0)), 0.2, 5.0) * (1.0 + 0.2 * float(clampi(_rank - 2, 0, 3)))
	_gap = clampf(float(c.get("reveal_gap", 0.32)), 0.08, 2.0)
	_t = 0.0
	_t_open = T_IN + shake
	_t_reveal = _t_open + T_AFTER_OPEN
	_items = _group(results)
	_t_end = _t_reveal + float(maxi(0, _items.size() - 1)) * _gap + 0.75
	_done = false
	_burst_done = false
	_silent = false
	_logged = 0
	_spark_acc = 0.0
	_parts.clear()
	_tex_closed = _find_closed_tex(chest_id)
	_tex_open = Assets.tex("chests/%s_open" % chest_id)
	_title.text = DB.item_name(chest_id)
	_title.add_theme_color_override("font_color", _col.lerp(Color.WHITE, 0.25))
	_hint.text = "Bấm để bỏ qua"
	_more_btn.hide()
	_close_btn.hide()
	_build_cards()
	show()
	_layout()
	_sfx_key("shake")


func _find_closed_tex(id: String) -> Texture2D:
	var t := Assets.tex("chests/%s_closed" % id)
	if t == null:
		t = Assets.tex("chests/%s" % id)
	if t == null:
		t = Assets.tex(str(DB.item(id).get("icon", "")))
	return t


func _input(event: InputEvent) -> void:
	if not visible or _chest_id == "":
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and (k.is_action_pressed("cancel") or k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
			get_viewport().set_input_as_handled()
			_advance()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.pressed and m.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			_advance()


## Đang chạy: tua nhanh tới kết quả. Đã xong: đóng.
func _advance() -> void:
	if _done:
		_close()
	else:
		_skip()


func _skip() -> void:
	_silent = true
	_t = maxf(_t, _t_end)
	_tick_events()
	_silent = false
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	_hint.text = "Bấm để đóng"
	_close_btn.show()
	_update_more()
	_layout()


func _close() -> void:
	_flush_log()
	_clear_cards()
	_items.clear()
	_parts.clear()
	_chest_id = ""
	if not _queue.is_empty():
		var nx: Dictionary = _queue.pop_front()
		_start(str(nx["id"]), nx["results"])
		return
	hide()


## "Mở tiếp": đóng rồi mở rương cùng loại tiếp theo trong túi.
func _on_more() -> void:
	var id := _chest_id
	var pd := Game.pd
	_close()
	if pd == null:
		return
	for i in pd.inventory.size():
		var s: Variant = pd.inventory[i]
		if s != null and str((s as Dictionary)["id"]) == id:
			pd.use_item(i)
			return


func _update_more() -> void:
	var pd := Game.pd
	var total := 0
	var first := -1
	if pd != null:
		for i in pd.inventory.size():
			var s: Variant = pd.inventory[i]
			if s != null and str((s as Dictionary)["id"]) == _chest_id:
				total += int((s as Dictionary).get("count", 1))
				if first < 0:
					first = i
	if first < 0:
		_more_btn.hide()
		return
	_more_btn.text = "Mở tiếp (còn %d)" % total
	_more_btn.disabled = not pd.chest_has_room(first)
	_more_btn.tooltip_text = "Túi đồ không đủ chỗ" if _more_btn.disabled else ""
	_more_btn.show()


## Ẩn từ bên ngoài (đóng mọi bảng, về màn hình chính...): ghi nốt nhật ký và dọn.
func _on_visibility_changed() -> void:
	if visible:
		return
	_flush_log()
	for q in _queue:
		var qd: Dictionary = q
		for r in qd["results"]:
			_log_line(Chests.describe(r))
	_queue.clear()
	_clear_cards()
	_items.clear()
	_parts.clear()
	_chest_id = ""


# ------------------------------------------------------------------ dữ liệu phần thưởng
## Gom phần thưởng giống nhau (vàng, Gem, vật phẩm xếp chồng được), sắp theo độ hiếm tăng dần: món hiếm nhất ra sau cùng.
func _group(results: Array) -> Array:
	var merged: Array = []
	var stack_at: Dictionary = {}
	var gold := 0
	var gem := 0
	for r in results:
		var rd: Dictionary = r
		if rd.has("item"):
			var iid := str(rd["item"])
			var cnt := int(rd.get("count", 1))
			var stackable := not ItemGen.is_equip(iid)
			if stackable and stack_at.has(iid):
				var m: Dictionary = merged[int(stack_at[iid])]
				m["count"] = int(m["count"]) + cnt
			else:
				if stackable:
					stack_at[iid] = merged.size()
				merged.append({"item": iid, "count": cnt})
		elif rd.has("gold"):
			gold += int(rd["gold"])
		elif rd.has("gem"):
			gem += int(rd["gem"])
	if gold > 0:
		merged.append({"gold": gold})
	if gem > 0:
		merged.append({"gem": gem})
	var out: Array = []
	for i in merged.size():
		var d := Chests.describe(merged[i])
		d["ord"] = i
		d["score"] = -0.5 if str(d["kind"]) == "gold" else (0.5 if str(d["kind"]) == "gem" else float(d["rank"]))
		out.append(d)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if float(a["score"]) != float(b["score"]):
			return float(a["score"]) < float(b["score"])
		return int(a["ord"]) < int(b["ord"]))
	return out


func _log_line(d: Dictionary) -> void:
	if Game.pd != null:
		Game.pd.message.emit("  + %s" % str(d["label"]), d["color"])


## Ghi nốt các dòng nhật ký của những món chưa lộ ra.
func _flush_log() -> void:
	while _logged < _items.size():
		_log_line(_items[_logged])
		_logged += 1


func _build_cards() -> void:
	_clear_cards()
	for e in _items:
		var d: Dictionary = e
		var card := Control.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size = Vector2(CARD_W, CARD_H)
		card.pivot_offset = Vector2(CARD_W, CARD_H) * 0.5
		card.modulate.a = 0.0
		card.visible = false
		var ic := IconRect.new(ICON)
		ic.clickable = false
		ic.mouse_filter = Control.MOUSE_FILTER_PASS  # vẫn hiện bảng thông tin khi trỏ vào, bấm thì tính là bấm vào màn hình
		ic.position = Vector2((CARD_W - ICON) * 0.5, 4.0)
		ic.size = Vector2(ICON, ICON)
		if str(d["kind"]) == "item":
			ic.set_item(str(d["id"]), int(d["count"]))
		else:
			ic.fallback_color = d["color"]
			ic.letter = "V" if str(d["kind"]) == "gold" else "G"
			ic.queue_redraw()
		card.add_child(ic)
		var lb := UIKit.label(str(d["label"]), 13, d["color"], true)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.position = Vector2(0.0, ICON + 10.0)
		lb.size = Vector2(CARD_W, 40.0)
		card.add_child(lb)
		add_child(card)
		_cards.append(card)


func _clear_cards() -> void:
	for c in _cards:
		if is_instance_valid(c):
			(c as Node).queue_free()
	_cards.clear()
	_card_pos.clear()


# ------------------------------------------------------------------ bố cục
func _unit() -> float:
	return clampf(minf(size.x, size.y) / 600.0, 0.7, 1.3)


func _per_row() -> int:
	var n := maxi(1, _cards.size())
	var maxp := clampi(int((size.x - 24.0) / (CARD_W + GAP)), 1, MAX_PER_ROW)
	var rows := ceili(float(n) / float(maxp))
	return ceili(float(n) / float(rows))


func _rows() -> int:
	return ceili(float(maxi(1, _cards.size())) / float(_per_row()))


## Tâm rương trên màn hình: cả khối (tiêu đề, rương, thẻ, nút) được căn giữa theo chiều dọc.
func _center_pt() -> Vector2:
	var u := _unit()
	var total := 246.0 * u + float(_rows()) * (CARD_H + GAP) + 48.0
	var y0 := maxf(8.0, (size.y - total) * 0.5)
	return Vector2(size.x * 0.5, y0 + 150.0 * u)


func _layout() -> void:
	if _chest_id == "":
		return
	var u := _unit()
	var c := _center_pt()
	_title.position = Vector2(0.0, maxf(4.0, c.y - 150.0 * u))
	_title.size = Vector2(size.x, 32.0)
	var n := _cards.size()
	var per_row := _per_row()
	var rows := _rows()
	var top := c.y + 96.0 * u
	_card_pos.clear()
	for i in n:
		var row := floori(float(i) / float(per_row))
		var col := i % per_row
		var in_row := mini(per_row, n - row * per_row)
		var row_w := float(in_row) * (CARD_W + GAP) - GAP
		_card_pos.append(Vector2(size.x * 0.5 - row_w * 0.5 + float(col) * (CARD_W + GAP), top + float(row) * (CARD_H + GAP)))
	var by := top + float(rows) * (CARD_H + GAP) + 2.0
	if _more_btn.visible:
		_more_btn.position = Vector2(size.x * 0.5 - _more_btn.size.x - 6.0, by)
		_close_btn.position = Vector2(size.x * 0.5 + 6.0, by)
	else:
		_close_btn.position = Vector2(size.x * 0.5 - _close_btn.size.x * 0.5, by)
	_hint.position = Vector2(0.0, size.y - 30.0)
	_hint.size = Vector2(size.x, 22.0)


# ------------------------------------------------------------------ vòng lặp
func _process(delta: float) -> void:
	if not visible or _chest_id == "":
		return
	var d := minf(delta, 0.05) * _speed
	_t += d
	var u := _unit()
	if _t > T_IN and _t < _t_open:  # rung: đốm sáng bốc lên quanh rương
		var p := clampf((_t - T_IN) / maxf(0.01, _t_open - T_IN), 0.0, 1.0)
		_spark_acc += d * (8.0 + 34.0 * p)
		while _spark_acc >= 1.0:
			_spark_acc -= 1.0
			var at := _center_pt() + Vector2(_rng.randf_range(-48.0, 48.0), _rng.randf_range(-24.0, 36.0)) * u
			_spawn(at, Vector2(_rng.randf_range(-18.0, 18.0), _rng.randf_range(-120.0, -50.0)) * u, _rng.randf_range(0.7, 1.2), _rng.randf_range(2.0, 4.0), _col.lerp(Color.WHITE, 0.5), 0.0)
	_tick_events()
	_update_particles(d)
	_update_cards()
	if not _done and _t >= _t_end:
		_finish()
	_hint.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.005)
	queue_redraw()


func _tick_events() -> void:
	if not _burst_done and _t >= _t_open:
		_burst_done = true
		_on_burst()
	while _logged < _items.size() and _t >= _t_reveal + float(_logged) * _gap:
		_reveal(_logged)
		_logged += 1


func _on_burst() -> void:
	if _silent:
		return
	var u := _unit()
	var origin := _center_pt() + Vector2(0.0, -20.0 * u)
	var n := 38 + 14 * maxi(_rank - 1, 0)
	for i in n:
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(130.0, 420.0) * u
		var col := _col if i % 3 != 0 else Color.WHITE.lerp(_col, 0.3)
		_spawn(origin, Vector2(cos(ang), sin(ang)) * spd - Vector2(0.0, 60.0 * u), _rng.randf_range(0.7, 1.5), _rng.randf_range(2.5, 5.5), col, 260.0 * u)
	_sfx_key("open")


## Phần thưởng thứ i lộ ra: ghi nhật ký, âm thanh, và nổ sáng nếu là món hiếm (tím trở lên).
func _reveal(i: int) -> void:
	var d: Dictionary = _items[i]
	_log_line(d)
	if _silent:
		return
	var rk := int(d["rank"])
	_sfx_key("rare" if rk >= 3 else "reveal")
	if rk >= 3 and i < _card_pos.size():
		var cp: Vector2 = _card_pos[i] + Vector2(CARD_W * 0.5, 4.0 + ICON * 0.5)
		var col: Color = d["color"]
		for _j in 10 + 5 * (rk - 3):
			var ang := _rng.randf_range(0.0, TAU)
			_spawn(cp, Vector2(cos(ang), sin(ang)) * _rng.randf_range(60.0, 190.0), _rng.randf_range(0.5, 1.0), _rng.randf_range(2.0, 4.0), col.lerp(Color.WHITE, 0.4), 120.0)


func _spawn(pos: Vector2, vel: Vector2, life: float, sz: float, col: Color, grav: float) -> void:
	if _parts.size() >= MAX_PARTICLES:
		return
	_parts.append({"p": pos, "v": vel, "l": life, "m": life, "s": sz, "c": col, "g": grav})


func _update_particles(d: float) -> void:
	var i := _parts.size() - 1
	while i >= 0:
		var q: Dictionary = _parts[i]
		q["l"] = float(q["l"]) - d
		if float(q["l"]) <= 0.0:
			_parts.remove_at(i)
		else:
			var v: Vector2 = q["v"]
			v.y += float(q["g"]) * d
			q["v"] = v
			q["p"] = (q["p"] as Vector2) + v * d
		i -= 1


func _update_cards() -> void:
	var u := _unit()
	var from := _center_pt() + Vector2(0.0, -10.0 * u) - Vector2(CARD_W, CARD_H) * 0.5
	for i in _cards.size():
		if i >= _card_pos.size():
			break
		var card := _cards[i] as Control
		var k := clampf((_t - (_t_reveal + float(i) * _gap)) / 0.55, 0.0, 1.0)
		card.visible = k > 0.0
		if k <= 0.0:
			continue
		var tgt: Vector2 = _card_pos[i]
		card.position = from.lerp(tgt, _ease_out(k)) + Vector2(0.0, -34.0 * u * sin(k * PI))
		card.scale = Vector2.ONE * lerpf(0.25, 1.0, _ease_out_back(k))
		card.modulate.a = clampf(k * 3.0, 0.0, 1.0)


# ------------------------------------------------------------------ âm thanh
func _sfx_key(key: String) -> void:
	if _silent:
		return
	var path := "audio/chest_" + key
	var sfx: Variant = cfg().get("sfx", {})
	if typeof(sfx) == TYPE_DICTIONARY and (sfx as Dictionary).has(key):
		path = str(sfx[key])
	var st := Assets.audio(path)
	if st == null:
		return
	var ap := AudioStreamPlayer.new()
	ap.stream = st
	add_child(ap)
	ap.finished.connect(ap.queue_free)
	ap.play()


# ------------------------------------------------------------------ vẽ
static func _ease_out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)


static func _ease_out_back(k: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)


static func _ellipse(center: Vector2, rx: float, ry: float, n: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## Xoay các điểm quanh pivot rồi dời đi off (dùng cho nắp rương).
static func _xf(pts: PackedVector2Array, pivot: Vector2, ang: float, off: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(pivot + (p - pivot).rotated(ang) + off)
	return out


func _draw() -> void:
	if _chest_id == "":
		return
	var u := _unit()
	var c := _center_pt()
	var a_in := clampf(_t / T_IN, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.05, 0.80 * a_in))
	var since := _t - _t_open  # < 0: chưa bật nắp
	var shake_p := clampf((_t - T_IN) / maxf(0.01, _t_open - T_IN), 0.0, 1.0)
	_draw_glow(c, u, shake_p, since)
	if since >= 0.0:
		_draw_rays(c, u, since)
	_draw_chest(c, u, a_in, shake_p, since)
	_draw_card_halos()
	for q in _parts:
		var qd: Dictionary = q
		var k := float(qd["l"]) / float(qd["m"])
		var col: Color = qd["c"]
		draw_circle(qd["p"], float(qd["s"]) * (0.4 + 0.6 * k), Color(col, clampf(k * 1.5, 0.0, 1.0)))
	if since >= 0.0 and since < 0.4:  # loá sáng lúc bật nắp
		var fl := 1.0 - since / 0.4
		fl = fl * fl * minf(0.85, 0.40 + 0.09 * float(maxi(_rank, 0)))
		draw_rect(Rect2(Vector2.ZERO, size), Color(_col.lerp(Color.WHITE, 0.7), fl))


func _draw_glow(c: Vector2, u: float, shake_p: float, since: float) -> void:
	var r := (80.0 + 50.0 * shake_p) * u
	var a := 0.10 + 0.16 * shake_p
	if since >= 0.0:
		r = lerpf(r, 230.0 * u, clampf(since / 0.5, 0.0, 1.0))
		a = lerpf(0.5, 0.16 + 0.04 * float(clampi(_rank - 2, 0, 3)), clampf(since / 1.6, 0.0, 1.0))
	a *= clampf(_t / T_IN, 0.0, 1.0) * (0.85 + 0.15 * sin(_t * 6.0))
	var mid := c + Vector2(0.0, -20.0 * u)
	for k in 7:
		var f := float(k) / 7.0
		draw_circle(mid, r * (1.0 - f * 0.8), Color(_col, a * (0.25 + 0.75 * f) * 0.5))


func _draw_rays(c: Vector2, u: float, since: float) -> void:
	var origin := c + Vector2(0.0, -24.0 * u)
	var grow := _ease_out(clampf(since / 0.45, 0.0, 1.0))
	var a := 0.34 * (1.0 - clampf((since - 0.3) / 2.2, 0.0, 1.0)) + 0.07
	var n := 12 + 2 * clampi(_rank - 2, 0, 3)
	var spin := _t * 0.45
	for i in n:
		var ang := spin + TAU * float(i) / float(n)
		var half := 0.055 + 0.02 * float(i % 3)
		var ray_len := 300.0 * u * grow * (0.75 + 0.25 * float((i * 7) % 5) / 4.0)
		var p1 := origin + Vector2(cos(ang - half), sin(ang - half)) * ray_len
		var p2 := origin + Vector2(cos(ang + half), sin(ang + half)) * ray_len
		draw_polygon(PackedVector2Array([origin, p1, p2]), PackedColorArray([Color(_col, a), Color(_col, 0.0), Color(_col, 0.0)]))
	if since < 0.7:  # vòng sóng
		var k := since / 0.7
		draw_arc(origin, 30.0 * u + 330.0 * u * _ease_out(k), 0.0, TAU, 64, Color(_col.lerp(Color.WHITE, 0.5), 0.8 * (1.0 - k)), 3.0 + 4.0 * (1.0 - k))


func _draw_chest(c: Vector2, u: float, a_in: float, shake_p: float, since: float) -> void:
	var s_base := u * 1.5
	var s := s_base * _ease_out_back(a_in)
	var off := Vector2.ZERO
	var rot := 0.0
	if since < 0.0 and _t > T_IN:  # rung mạnh dần, dồn lại một nhịp ngay trước khi bật nắp
		var amp := (1.5 + 8.0 * pow(shake_p, 1.5)) * u
		off = Vector2(sin(_t * 52.0) * amp, absf(sin(_t * 31.0)) * -amp * 0.35)
		rot = sin(_t * 41.0) * 0.045 * shake_p
		if shake_p > 0.88:
			s *= lerpf(1.0, 0.93, (shake_p - 0.88) / 0.12)
	elif since >= 0.0:  # nảy lên khi nổ
		s *= 1.0 + 0.16 * exp(-since * 6.5) * cos(since * 22.0)
	draw_set_transform(c + off + Vector2(0.0, 48.0 * s_base), rot, Vector2(s, s))
	var wh := _col.lerp(Color.WHITE, 0.6)
	# độ mở của nắp: 0 = đóng; hé nhẹ ngay trước khi bật để ánh sáng lọt ra
	var e := 0.0
	if since >= 0.0:
		e = _ease_out_back(clampf(since / 0.35, 0.0, 1.0))
	elif _t > T_IN and shake_p > 0.85:
		e = (shake_p - 0.85) / 0.15 * 0.12
	draw_colored_polygon(_ellipse(Vector2(0.0, 2.0), 64.0, 9.0), Color(0, 0, 0, 0.35))
	if _tex_closed != null:  # có hình thì dùng hình; chưa có thì vẽ bằng code
		var tex := _tex_open if (since >= 0.0 and _tex_open != null) else _tex_closed
		var tsz := tex.get_size()
		var fit := 132.0 / maxf(tsz.x, tsz.y)
		var dsz := tsz * fit
		draw_texture_rect(tex, Rect2(Vector2(-dsz.x * 0.5, -dsz.y), dsz), false)
		_draw_beam(-dsz.y * 0.85, since, wh)  # cột sáng bắn lên từ gần đỉnh hình rương
	else:
		_draw_code_chest(e, since, wh)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Rương vẽ bằng code (khi chưa có hình): thân gỗ, đai kim loại ám màu phẩm chất, nắp bật tung kèm cột sáng.
func _draw_code_chest(e: float, since: float, wh: Color) -> void:
	var metal := _col.lerp(Color(0.62, 0.56, 0.45), 0.45)
	# miệng rương (thấy khi nắp mở): viền tối và lòng rương rực sáng
	draw_colored_polygon(_ellipse(Vector2(0.0, -49.0), 50.0, 8.0), WOOD.darkened(0.55))
	draw_colored_polygon(_ellipse(Vector2(0.0, -49.0), 44.0, 6.0), Color(DARK).lerp(wh, clampf(e, 0.0, 1.0) * 0.95))
	# thân rương
	draw_rect(Rect2(-52.0, -48.0, 104.0, 48.0), WOOD)
	draw_rect(Rect2(-52.0, -48.0, 6.0, 48.0), WOOD.darkened(0.25))
	draw_rect(Rect2(46.0, -48.0, 6.0, 48.0), WOOD.darkened(0.25))
	for ly in [-32.0, -16.0]:
		draw_line(Vector2(-52.0, ly), Vector2(52.0, ly), WOOD.darkened(0.35), 2.0)
	for bx in [-36.0, 28.0]:
		draw_rect(Rect2(bx, -48.0, 8.0, 48.0), metal)
		draw_line(Vector2(bx + 1.5, -48.0), Vector2(bx + 1.5, 0.0), metal.lightened(0.3), 1.5)
	draw_rect(Rect2(-54.0, -9.0, 108.0, 9.0), metal.darkened(0.25))
	for sx in [-42.0, 42.0]:
		draw_circle(Vector2(sx, -4.5), 2.5, metal.lightened(0.35))
	# khoá
	draw_rect(Rect2(-9.0, -50.0, 18.0, 22.0), metal.lightened(0.15))
	draw_rect(Rect2(-9.0, -50.0, 18.0, 22.0), metal.darkened(0.4), false, 1.5)
	draw_circle(Vector2(0.0, -41.0), 3.0, DARK)
	draw_rect(Rect2(-1.0, -41.0, 2.0, 7.0), DARK)
	_draw_beam(-50.0, since, wh)
	# nắp: bật lên và nghiêng khi mở
	var pivot := Vector2(-54.0, -46.0)
	var ang := -0.28 * e
	var off := Vector2(-4.0 * e, -24.0 * e)
	var lid := PackedVector2Array([Vector2(-54, -46), Vector2(54, -46), Vector2(54, -58), Vector2(48, -74), Vector2(30, -86), Vector2(-30, -86), Vector2(-48, -74), Vector2(-54, -58)])
	draw_colored_polygon(_xf(lid, pivot, ang, off), WOOD.lightened(0.08))
	for bx in [-36.0, 28.0]:
		draw_colored_polygon(_xf(PackedVector2Array([Vector2(bx, -46), Vector2(bx + 8.0, -46), Vector2(bx + 8.0, -84), Vector2(bx, -84)]), pivot, ang, off), metal)
	draw_colored_polygon(_xf(PackedVector2Array([Vector2(-55, -51), Vector2(55, -51), Vector2(55, -44), Vector2(-55, -44)]), pivot, ang, off), metal.darkened(0.2))
	var top_edge := PackedVector2Array([Vector2(-54, -58), Vector2(-48, -74), Vector2(-30, -86), Vector2(30, -86), Vector2(48, -74), Vector2(54, -58)])
	draw_polyline(_xf(top_edge, pivot, ang, off), WOOD.lightened(0.35), 2.0)
	if _rank >= 3:  # tím trở lên: nạm một viên ngọc ở giữa nắp
		var gem := _xf(PackedVector2Array([Vector2(0, -82), Vector2(10, -70), Vector2(0, -58), Vector2(-10, -70)]), pivot, ang, off)
		draw_colored_polygon(gem, _col.lerp(Color.WHITE, 0.35))
		draw_polyline(PackedVector2Array([gem[0], gem[1], gem[2], gem[3], gem[0]]), metal.darkened(0.5), 1.5)
	if _rank >= 4:  # cam trở lên: thêm đinh tán trên hai đai
		for sp in _xf(PackedVector2Array([Vector2(-32, -62), Vector2(-32, -78), Vector2(32, -62), Vector2(32, -78)]), pivot, ang, off):
			draw_circle(sp, 2.5, metal.lightened(0.4))


## Cột sáng bắn lên từ miệng rương (toạ độ cục bộ của rương).
func _draw_beam(open_y: float, since: float, wh: Color) -> void:
	if since < 0.0:
		return
	var bk := clampf(since / 0.25, 0.0, 1.0) * (1.0 - clampf((since - 0.35) / 1.5, 0.0, 1.0) * 0.7)
	var ba := 0.55 * bk
	if ba <= 0.01:
		return
	draw_polygon(
		PackedVector2Array([Vector2(-34.0, open_y), Vector2(34.0, open_y), Vector2(90.0, open_y - 380.0), Vector2(-90.0, open_y - 380.0)]),
		PackedColorArray([Color(wh, ba), Color(wh, ba), Color(_col, 0.0), Color(_col, 0.0)]))


## Vầng sáng sau thẻ phần thưởng hiếm (tím trở lên).
func _draw_card_halos() -> void:
	for i in _items.size():
		var d: Dictionary = _items[i]
		if int(d["rank"]) < 3 or i >= _card_pos.size():
			continue
		var k := clampf((_t - (_t_reveal + float(i) * _gap)) / 0.6, 0.0, 1.0)
		if k <= 0.0:
			continue
		var cp: Vector2 = _card_pos[i] + Vector2(CARD_W * 0.5, 4.0 + ICON * 0.5)
		var col: Color = d["color"]
		var pulse := 0.75 + 0.25 * sin(_t * 5.0 + float(i))
		for j in 4:
			var f := float(j) / 4.0
			draw_circle(cp, (74.0 - 44.0 * f) * (0.6 + 0.4 * k), Color(col, 0.08 * k * pulse * (1.0 + f)))
