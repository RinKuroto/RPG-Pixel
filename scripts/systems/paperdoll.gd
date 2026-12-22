class_name Paperdoll
extends RefCounted
## Vẽ nhân vật người chơi từ mô hình của Appearance: ghép các lớp ảnh theo bộ phận (chân, thân, đầu) hoặc, khi chưa có ảnh,
## vẽ hình tạm bằng code (búp bê nhỏ: mũ, tóc, mặt, áo, váy / quần, tay chân đung đưa khi đi).
## Hình tạm thể hiện đúng loại đồ: mũ vải / mũ giáp / mũ phù thủy, áo thường / áo da / giáp / áo choàng / áo nữ, quần / giáp chân / váy,
## và đổi chi tiết theo phẩm chất (sừng, mào lửa, viền vàng...). Gốc toạ độ là CHÂN nhân vật, y âm là hướng lên (như Actor).
## Hàm draw vẽ ở hệ toạ độ hiện tại của CanvasItem, không đổi transform.

const SHOE := Color(0.27, 0.19, 0.13)
const GOLD := Color(0.93, 0.78, 0.32)
const DARK := Color(0.1, 0.1, 0.14)
const ORDER := ["legs", "body", "head"]


## Vẽ nhân vật. dir: 0 xuống, 1 trái, 2 phải, 3 lên. Trả về false nếu không vẽ được gì (Actor sẽ vẽ hình tạm).
## Cánh (m["wing"]) vẽ sau lưng nhân vật: trước thân khi quay mặt xuống / sang bên, sau thân khi quay lưng.
## seat_crop < 0: đứng bình thường. seat_crop >= 0: đang NGỒI trên thú cưỡi: hình vẽ bằng code đổi sang tư thế ngồi (đùi ngang, cẳng chân buông
## hai bên), hình sprite chỉ vẽ phần trên của khung (bỏ seat_crop phần dưới để giấu chân; 0 = vẽ nguyên).
static func draw(ci: CanvasItem, m: Dictionary, dir: int, time: float, moving: bool, flash: bool = false, alpha: float = 1.0, seat_crop: float = -1.0) -> bool:
	if m.is_empty():
		return false
	var wing: Dictionary = m.get("wing", {})
	if wing.is_empty():
		return _draw_body(ci, m, dir, time, moving, flash, alpha, seat_crop)
	var st0 := _state(dir, time, moving, flash, alpha)
	if dir != 3:
		_wings(ci, st0, m, dir, time, moving)
	var drew := _draw_body(ci, m, dir, time, moving, flash, alpha, seat_crop)
	if dir == 3:
		_wings(ci, st0, m, dir, time, moving)
	return drew


## Bản sao spec sprite chỉ vẽ phần trên của khung (người cưỡi ngồi). crop <= 0: giữ nguyên.
static func _seated_spec(spec: Dictionary, crop: float) -> Dictionary:
	if crop <= 0.0:
		return spec
	var s := spec.duplicate()
	s["crop_frac"] = crop
	return s


static func _draw_body(ci: CanvasItem, m: Dictionary, dir: int, time: float, moving: bool, flash: bool, alpha: float, seat_crop: float = -1.0) -> bool:
	var st := _state(dir, time, moving, flash, alpha)
	st["seated"] = seat_crop >= 0.0
	var crop := maxf(seat_crop, 0.0)
	st["seat_crop"] = crop
	var dis: Dictionary = m.get("disguise", {})
	var parts: Array = m.get("parts", [])
	var ok := true
	if not dis.is_empty():
		var dk := str(dis.get("kind", ""))
		if dk == "sheet":
			ok = Assets.draw_sprite(ci, _seated_spec(dis["spec"], crop), dir, time, moving, flash, alpha)
		elif dk == "blob":
			_blob(ci, st, dis["color"], time)
		else:
			var dlook := {"skin": dis["skin"], "hair": dis["hair"], "hair_style": dis["hair_style"], "gender": "male"}
			_doll(ci, st, dis["parts"], dlook)
		return ok
	var base := str(m.get("base", "doll"))
	if base == "sheet":
		ok = Assets.draw_sprite(ci, _seated_spec(m["base_spec"], crop), dir, time, moving, flash, alpha)
		if ok:
			for e in parts:
				_sheet_entry(ci, e, dir, time, moving, flash, alpha, crop)
	elif base == "layers":
		ok = false
		for e in parts:
			if _sheet_entry(ci, e, dir, time, moving, flash, alpha, crop):
				ok = true
	else:
		var look := {"skin": m["skin"], "hair": m["hair"], "hair_style": m["hair_style"], "gender": m["gender"]}
		_doll(ci, st, parts, look, dir, time, moving, flash, alpha)
	return ok


static func _sheet_entry(ci: CanvasItem, e: Dictionary, dir: int, time: float, moving: bool, flash: bool, alpha: float, crop: float = 0.0) -> bool:
	if str(e.get("kind", "")) != "sheet":
		return false
	var drew := false
	if e.has("under"):
		drew = Assets.draw_sprite(ci, _seated_spec(e["under"], crop), dir, time, moving, flash, alpha)
	if Assets.draw_sprite(ci, _seated_spec(e["spec"], crop), dir, time, moving, flash, alpha):
		drew = true
	return drew


# ------------------------------------------------------------------ cánh
## Cánh sau lưng. Có ảnh characters/wings/<id>.png thì vẽ ảnh (một cặp cánh dang rộng, căn giữa theo thân, nhân với "scale");
## chưa có ảnh thì vẽ tạm bằng code: mỗi cánh là một quạt lông, màu thân theo loại cánh, màu viền theo bậc lông
## (xanh -> vàng -> tím -> cam), bậc càng cao lông càng nhiều và dài. Cánh vỗ nhẹ, đi bộ thì vỗ nhanh hơn.
static func _wings(ci: CanvasItem, st: Dictionary, m: Dictionary, _dir: int, time: float, moving: bool) -> void:
	var w: Dictionary = m.get("wing", {})
	var bh := float(m.get("body_height", Appearance.DOLL_BASE_H - 2.0))
	var sy := -bh * 0.62  # độ cao vai
	var side := bool(st["side"])
	var fx := float(st["fx"])
	var flap := sin(time * (9.0 if moving else 3.0)) * (0.2 if moving else 0.09)
	var tex: Variant = w.get("image")
	if tex is Texture2D:
		var t: Texture2D = tex
		var sz := t.get_size() * float(w.get("scale", 1.0))
		if side:
			sz.x *= 0.55
		var x0 := -fx * 3.0 - sz.x * 0.5
		ci.draw_texture_rect(t, Rect2(x0, sy - sz.y * 0.5 + float(st["oy"]), sz.x, sz.y), false, Color(1, 1, 1, float(st["a"])))
		return
	var tier := int(w.get("tier", 0))
	var main: Color = w.get("main", Color(0.7, 0.8, 1.0))
	var edge: Color = w.get("edge", Color(0.3, 0.6, 1.0))
	var n := 4 + tier
	var length := 15.0 + 3.0 * float(tier)
	var oy := float(st["oy"])
	if side:
		# nhìn ngang: cánh xa (tối hơn, nhô cao hơn một chút) rồi cánh gần, cùng hất ra sau lưng
		var back := -fx
		_wing_fan(ci, st, Vector2(back * 2.0 + fx * 1.5, sy - 2.0 + oy), back, n, length * 0.85, main.darkened(0.3), edge.darkened(0.3), flap)
		_wing_fan(ci, st, Vector2(back * 2.5, sy + oy), back, n, length * 0.95, main, edge, flap)
	else:
		for s in [-1.0, 1.0]:
			_wing_fan(ci, st, Vector2(float(s) * 3.0, sy + oy), float(s), n, length, main, edge, flap)


## Một cánh: n chiếc lông xoè từ vai, hướng xuôi theo "dirx" (-1 trái / +1 phải), lông trên cùng hất lên cao nhất.
static func _wing_fan(ci: CanvasItem, st: Dictionary, anchor: Vector2, dirx: float, n: int, length: float, main: Color, edge: Color, flap: float) -> void:
	for i in n:
		var u := float(i) / float(maxi(n - 1, 1))  # 0 = lông trên, 1 = lông dưới
		var ang := deg_to_rad(lerpf(78.0, -18.0, u)) + flap
		var d := Vector2(dirx * cos(ang), -sin(ang))
		var perp := Vector2(-d.y, d.x)
		var len_i := length * (0.62 + 0.38 * sin(PI * (u * 0.8 + 0.1)))
		var tip := anchor + d * len_i
		var mid := anchor + d * len_i * 0.45
		var wd := 3.0
		var pts := [anchor, mid + perp * wd, tip, mid - perp * wd]
		_p(ci, st, pts, main)
		var outline := PackedVector2Array([anchor, mid + perp * wd, tip, mid - perp * wd, anchor])
		ci.draw_polyline(outline, _c(st, edge), 1.0)


# ------------------------------------------------------------------ búp bê
## Vẽ các bộ phận theo thứ tự chân -> thân -> đầu; bộ phận nào có ảnh thì vẽ ảnh, không thì vẽ hình tạm.
static func _doll(ci: CanvasItem, st: Dictionary, entries: Array, look: Dictionary, dir: int = -1, time: float = 0.0, moving: bool = false, flash: bool = false, alpha: float = 1.0) -> void:
	var by_id: Dictionary = {}
	for e in entries:
		by_id[str((e as Dictionary).get("id", ""))] = e
	var head: Dictionary = by_id.get("head", {})
	if str(head.get("kind", "")) == "doll":
		_hair_back(ci, st, head["style"], look)
	for pid in ORDER:
		var e: Dictionary = by_id.get(pid, {})
		match str(e.get("kind", "")):
			"sheet":
				if dir >= 0:
					_sheet_entry(ci, e, dir, time, moving, flash, alpha, float(st.get("seat_crop", 0.0)))
			"doll":
				var style: Dictionary = e["style"]
				match pid:
					"legs":
						_legs(ci, st, style, look)
					"body":
						_body(ci, st, style, look)
					"head":
						_head(ci, st, style, look)
			_:
				pass


static func _state(dir: int, time: float, moving: bool, flash: bool, alpha: float) -> Dictionary:
	var sw := sin(time * 12.0) if moving else 0.0
	return {
		"sw": sw,
		"oy": -absf(sw) * 1.1 if moving else sin(time * 2.0) * 0.35,
		"fx": -1.0 if dir == 1 else (1.0 if dir == 2 else 0.0),
		"back": dir == 3,
		"side": dir == 1 or dir == 2,
		"flash": flash,
		"a": alpha,
		"seated": false,
	}


# ------------------------------------------------------------------ nét vẽ cơ bản
static func _c(st: Dictionary, c: Color) -> Color:
	var out := c
	if bool(st["flash"]):
		out = out.lerp(Color.WHITE, 0.7)
	out.a = c.a * float(st["a"])
	return out


static func _r(ci: CanvasItem, st: Dictionary, x0: float, y0: float, x1: float, y1: float, c: Color) -> void:
	ci.draw_rect(Rect2(minf(x0, x1), minf(y0, y1), absf(x1 - x0), absf(y1 - y0)), _c(st, c))


static func _p(ci: CanvasItem, st: Dictionary, pts: Array, c: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), _c(st, c))


static func _o(ci: CanvasItem, st: Dictionary, x: float, y: float, r: float, c: Color) -> void:
	ci.draw_circle(Vector2(x, y), r, _c(st, c))


static func _dome(cx: float, cy: float, r: float) -> Array:
	var pts: Array = []
	for i in 9:
		var a := PI + PI * float(i) / 8.0
		pts.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
	return pts


static func _ellipse(cx: float, cy: float, rx: float, ry: float) -> Array:
	var pts: Array = []
	for i in 14:
		var a := TAU * float(i) / 14.0
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return pts


# ------------------------------------------------------------------ chân
static func _legs(ci: CanvasItem, st: Dictionary, style: Dictionary, look: Dictionary) -> void:
	var c: Color = style["color"]
	var tier := int(style["tier"])
	var side: bool = st["side"]
	var seated: bool = bool(st.get("seated", false))
	match str(style["kind"]):
		"skirt":
			var skin: Color = look["skin"]
			var hem_y := -8.4 if seated else -4.2  # ngồi: váy ngắn lại để thấy cẳng chân buông xuống
			if seated:
				_leg_seated(ci, st, skin, SHOE, -11.0)
			else:
				_leg_pair(ci, st, skin, SHOE, -8.0)
			var hw := 4.4 if side else 5.2
			var hem := 7.0 if side else 8.2
			_p(ci, st, [Vector2(-hw, -12.5), Vector2(hw, -12.5), Vector2(hem, hem_y), Vector2(-hem, hem_y)], c)
			_r(ci, st, -hem, hem_y - 1.2, hem, hem_y, GOLD if tier >= 3 else c.lightened(0.24))
			if not side:
				_r(ci, st, -0.5, -12.5, 0.5, hem_y - 1.2, c.darkened(0.15))
		"greaves":
			if seated:
				_leg_seated(ci, st, c, c.darkened(0.4), -11.0)
				_r(ci, st, -1.5, -11.0, 1.5, -9.4, c.lightened(0.28))  # tấm che hông
			else:
				_leg_pair(ci, st, c, c.darkened(0.4), -11.0)
				var pad := c.lightened(0.28)
				if side:
					_r(ci, st, -1.8, -7.6, 1.8, -5.6, pad)
				else:
					_r(ci, st, -4.2, -7.6, -1.1, -5.6, pad)
					_r(ci, st, 1.1, -7.6, 4.2, -5.6, pad)
				if tier >= 3:
					_r(ci, st, -4.6, -3.4, 4.6, -3.0, GOLD)
		"none":
			pass
		_:
			if seated:
				_leg_seated(ci, st, c, SHOE, -11.0)
			else:
				_leg_pair(ci, st, c, SHOE, -11.0)


## Tư thế NGỒI trên thú cưỡi: đùi nằm ngang, cẳng chân buông xuống hai bên sườn thú (nhìn trước / sau) hoặc về phía trước (nhìn ngang). y_top là hông.
static func _leg_seated(ci: CanvasItem, st: Dictionary, col: Color, boot: Color, y_top: float) -> void:
	var o: float = float(st["oy"]) * 0.5
	if bool(st["side"]):
		var fx: float = st["fx"]
		for k in 2:  # chân xa (tối, lệch ra sau) vẽ trước, rồi chân gần
			var sh := -fx * 1.6 if k == 0 else 0.0
			var cc := col.darkened(0.25) if k == 0 else col
			var bb := boot.darkened(0.25) if k == 0 else boot
			_r(ci, st, sh, y_top + o, sh + fx * 5.5, y_top + 2.6 + o, cc)
			_r(ci, st, sh + fx * 3.2, y_top + 2.6 + o, sh + fx * 5.8, y_top + 7.4 + o, cc)
			_r(ci, st, sh + fx * 3.2, y_top + 5.2 + o, sh + fx * 6.2, y_top + 7.8 + o, bb)
	else:
		for s in [-1.0, 1.0]:
			var sf := float(s)
			_r(ci, st, sf * 1.0, y_top + o, sf * 7.0, y_top + 2.8 + o, col)
			_r(ci, st, sf * 5.4, y_top + 2.8 + o, sf * 7.8, y_top + 7.4 + o, col)
			_r(ci, st, sf * 5.2, y_top + 5.0 + o, sf * 8.0, y_top + 7.8 + o, boot)


## Hai chân bước lệch pha; y_top là đỉnh chân, phần dưới cùng 3px là giày.
static func _leg_pair(ci: CanvasItem, st: Dictionary, col: Color, boot: Color, y_top: float) -> void:
	var sw: float = st["sw"]
	var la := maxf(0.0, sw) * 2.2
	var lb := maxf(0.0, -sw) * 2.2
	if bool(st["side"]):
		var xa := sw * 3.0
		var xb := -sw * 3.0
		_r(ci, st, xa - 2.0, y_top, xa + 2.0, -la, col.darkened(0.2))
		_r(ci, st, xa - 2.0, -3.0 - la, xa + 2.2, -la, boot.darkened(0.2))
		_r(ci, st, xb - 2.0, y_top, xb + 2.0, -lb, col)
		_r(ci, st, xb - 2.0, -3.0 - lb, xb + 2.2, -lb, boot)
	else:
		_r(ci, st, -4.6, y_top, -0.7, -la, col)
		_r(ci, st, -4.6, -3.0 - la, -0.7, -la, boot)
		_r(ci, st, 0.7, y_top, 4.6, -lb, col)
		_r(ci, st, 0.7, -3.0 - lb, 4.6, -lb, boot)


# ------------------------------------------------------------------ thân
static func _body(ci: CanvasItem, st: Dictionary, style: Dictionary, look: Dictionary) -> void:
	var o: float = st["oy"]
	var c: Color = style["color"]
	var kind := str(style["kind"])
	var tier := int(style["tier"])
	var skin: Color = look["skin"]
	var side: bool = st["side"]
	var back: bool = st["back"]
	var sw: float = st["sw"]
	var hw := 4.2 if side else 6.0
	var y0 := -23.0 + o
	var y1 := -11.0 + o
	var shade := c.darkened(0.22)
	var acc := GOLD if tier >= 3 else c.lightened(0.38)
	if kind == "none":
		return

	# --- khối thân
	match kind:
		"robe":
			var fl := 1.8 if side else 2.6
			_p(ci, st, [Vector2(-hw, y0), Vector2(hw, y0), Vector2(hw + fl, -3.0), Vector2(-hw - fl, -3.0)], c)
			_r(ci, st, -hw - fl, -4.4, hw + fl, -3.0, acc)
			_r(ci, st, -hw, -17.0 + o, hw, -15.4 + o, acc)
		"blouse":
			_p(ci, st, [Vector2(-hw + 0.6, y0), Vector2(hw - 0.6, y0), Vector2(hw - 1.8, -17.0 + o), Vector2(hw - 1.0, y1), Vector2(-hw + 1.0, y1), Vector2(-hw + 1.8, -17.0 + o)], c)
			_r(ci, st, -hw + 1.2, y1 - 1.5, hw - 1.2, y1, acc)
		_:
			_p(ci, st, [Vector2(-hw, y0), Vector2(hw, y0), Vector2(hw - 0.6, y1), Vector2(-hw + 0.6, y1)], c)
			if not side:
				_r(ci, st, hw - 1.7, y0 + 1.0, hw - 0.7, y1, shade)

	# --- tay (sau khối thân với góc nhìn ngang thì tay gần vẽ đè lên)
	var long_sleeve := kind == "leather" or kind == "plate" or kind == "robe"
	var sleeve := c.lightened(0.1) if kind == "plate" else c
	var upper := 9.5 if long_sleeve else 5.0
	var ytop := -22.5 + o
	if side:
		var ax := sw * 3.0
		_r(ci, st, ax - 1.5, ytop, ax + 1.5, ytop + upper, sleeve)
		if not long_sleeve:
			_r(ci, st, ax - 1.2, ytop + upper, ax + 1.2, ytop + 9.5, skin)
		_o(ci, st, ax, ytop + 10.0, 1.7, skin)
	else:
		for sgn in [-1.0, 1.0]:
			var ax2 := float(sgn) * (hw + 1.3)
			var swing := -float(sgn) * sw * 1.6
			_r(ci, st, ax2 - 1.4, ytop, ax2 + 1.4, ytop + upper + swing * 0.4, sleeve)
			if not long_sleeve:
				_r(ci, st, ax2 - 1.1, ytop + upper, ax2 + 1.1, ytop + 9.5 + swing, skin)
			_o(ci, st, ax2, ytop + 10.0 + swing, 1.7, skin if not long_sleeve else sleeve.darkened(0.15))
			if kind == "blouse":
				_o(ci, st, ax2, ytop + 1.2, 2.6, c.lightened(0.12))  # tay bồng

	# --- chi tiết
	match kind:
		"shirt":
			if not back:
				_p(ci, st, [Vector2(-2.2, y0), Vector2(2.2, y0), Vector2(0.0, y0 + 2.6)], skin)
		"leather":
			_r(ci, st, -hw, y1 - 2.4, hw, y1 - 0.9, shade.darkened(0.25))
			if not side:
				_r(ci, st, -0.9, y1 - 2.5, 0.9, y1 - 0.8, GOLD)
				ci.draw_line(Vector2(-hw, y0 + 1.0), Vector2(hw - 1.0, y1 - 3.0), _c(st, shade), 1.5)
		"plate":
			_p(ci, st, [Vector2(-hw + 1.2, y0 + 0.8), Vector2(hw - 1.2, y0 + 0.8), Vector2(hw - 1.8, y1 - 2.6), Vector2(-hw + 1.8, y1 - 2.6)], c.lightened(0.18))
			_r(ci, st, -hw, y1 - 2.4, hw, y1 - 0.9, shade)
			if not side:
				_r(ci, st, -0.9, y1 - 2.5, 0.9, y1 - 0.8, GOLD)
			var pads: Array = [0.0] if side else [-hw - 0.4, hw + 0.4]
			for px in pads:
				_o(ci, st, float(px), y0 + 1.4, 3.0, c.lightened(0.22))
				if tier >= 3:
					_p(ci, st, [Vector2(float(px) - 1.6, y0 - 1.0), Vector2(float(px) + 1.6, y0 - 1.0), Vector2(float(px), y0 - 4.6)], acc)
			if tier >= 4:
				_r(ci, st, -hw, y0, hw, y0 + 0.9, GOLD)
		"blouse":
			if not back:
				_p(ci, st, [Vector2(-1.8, y0), Vector2(1.8, y0), Vector2(0.0, y0 + 2.2)], skin)
				_nbow(ci, st, 0.0, y0 + 1.6, acc)
			else:
				_nbow(ci, st, 0.0, -15.4 + o, acc)
		"robe":
			if not back:
				_p(ci, st, [Vector2(-2.0, y0), Vector2(2.0, y0), Vector2(0.0, y0 + 3.0)], skin)


## Nơ nhỏ (hai cánh tam giác + nút giữa).
static func _nbow(ci: CanvasItem, st: Dictionary, x: float, y: float, c: Color) -> void:
	_p(ci, st, [Vector2(x, y), Vector2(x - 3.4, y - 1.8), Vector2(x - 3.4, y + 1.8)], c)
	_p(ci, st, [Vector2(x, y), Vector2(x + 3.4, y - 1.8), Vector2(x + 3.4, y + 1.8)], c)
	_o(ci, st, x, y, 1.0, c.darkened(0.2))


# ------------------------------------------------------------------ đầu
## Phần tóc nằm SAU thân (tóc dài rủ hai bên khi nhìn thẳng, tóc đuôi ngựa khi nhìn ngang).
static func _hair_back(ci: CanvasItem, st: Dictionary, style: Dictionary, look: Dictionary) -> void:
	if str(style["kind"]) == "beast":
		return
	var o: float = st["oy"]
	var hair: Color = look["hair"]
	var hs := str(look["hair_style"])
	var fx: float = st["fx"]
	if bool(st["back"]):
		return
	if hs == "long":
		if bool(st["side"]):
			_r(ci, st, minf(-fx * 7.4, -fx * 1.0), -29.0 + o, maxf(-fx * 7.4, -fx * 1.0), -16.5 + o, hair)
		else:
			_r(ci, st, -7.5, -29.0 + o, -5.3, -16.5 + o, hair)
			_r(ci, st, 5.3, -29.0 + o, 7.5, -16.5 + o, hair)
	elif hs == "ponytail" and bool(st["side"]):
		_p(ci, st, [Vector2(-fx * 5.5, -31.0 + o), Vector2(-fx * 9.6, -27.0 + o), Vector2(-fx * 7.6, -20.5 + o), Vector2(-fx * 5.2, -26.5 + o)], hair)


static func _head(ci: CanvasItem, st: Dictionary, style: Dictionary, look: Dictionary) -> void:
	var o: float = st["oy"]
	var kind := str(style["kind"])
	var skin: Color = look["skin"]
	var hair: Color = look["hair"]
	var hs := str(look["hair_style"])
	var female := str(look.get("gender", "male")) == "female"
	var back: bool = st["back"]
	var side: bool = st["side"]
	var fx: float = st["fx"]
	var cy := -28.6 + o
	if kind == "beast":
		_beast_head(ci, st, style, cy)
		return
	if hs != "none":
		if back:
			if hs == "long":
				_p(ci, st, [Vector2(-6.9, cy), Vector2(6.9, cy), Vector2(5.8, -15.5 + o), Vector2(-5.8, -15.5 + o)], hair)
			_o(ci, st, 0.0, cy - 0.6, 7.1, hair)
			if hs == "ponytail":
				_r(ci, st, -1.6, cy + 2.0, 1.6, cy + 10.0, hair)
				_o(ci, st, 0.0, cy + 2.4, 1.6, hair.lightened(0.3))
		else:
			_o(ci, st, 0.0, cy - 0.6, 7.1 if not side else 7.0, hair)
	else:
		_o(ci, st, 0.0, cy - 0.6, 6.4, skin)
	if not back:
		# mặt
		var fcx := fx * 1.9
		_o(ci, st, fcx, cy + 1.2, 5.9 if not side else 5.7, skin)
		if hs != "none":
			_p(ci, st, _dome(0.0, cy - 0.4, 6.7), hair)  # tóc mái
		if side:
			_o(ci, st, fx * 4.3, cy + 1.0, 0.95, DARK)
			if female:
				_o(ci, st, fx * 3.8, cy + 3.2, 1.3, Color(1.0, 0.55, 0.6, 0.35))
		else:
			for s in [-1.0, 1.0]:
				_o(ci, st, float(s) * 2.4, cy + 1.0, 0.95, DARK)
				_o(ci, st, float(s) * 2.4 + 0.3, cy + 0.7, 0.35, Color.WHITE)
				if female:
					_o(ci, st, float(s) * 3.7, cy + 3.3, 1.3, Color(1.0, 0.55, 0.6, 0.35))
			_r(ci, st, -0.9, cy + 3.7, 0.9, cy + 4.1, Color(0.72, 0.36, 0.32))
	# mũ
	match kind:
		"cap":
			_cap(ci, st, style, o)
		"helm":
			_helm(ci, st, style, o)
		"wizard":
			_wizard(ci, st, style, o)
		_:
			pass


static func _cap(ci: CanvasItem, st: Dictionary, style: Dictionary, o: float) -> void:
	var c: Color = style["color"]
	_p(ci, st, _dome(0.0, -30.0 + o, 7.3), c)
	_r(ci, st, -7.3, -30.5 + o, 7.3, -29.0 + o, c.darkened(0.3))
	if not bool(st["back"]) and not bool(st["side"]):
		_r(ci, st, -4.0, -29.0 + o, 4.0, -28.2 + o, c.darkened(0.45))


static func _helm(ci: CanvasItem, st: Dictionary, style: Dictionary, o: float) -> void:
	var c: Color = style["color"]
	var tier := int(style["tier"])
	var back: bool = st["back"]
	var side: bool = st["side"]
	var fx: float = st["fx"]
	var acc := GOLD if tier >= 3 else c.lightened(0.3)
	_p(ci, st, _dome(0.0, -30.0 + o, 7.6), c)
	_r(ci, st, -7.6, -30.6 + o, 7.6, -29.0 + o, c.darkened(0.25))
	if not back:
		if side:
			_r(ci, st, fx * 1.0, -29.2 + o, fx * 7.0, -27.8 + o, DARK)
			_r(ci, st, -fx * 4.5, -29.0 + o, -fx * 7.4, -24.0 + o, c.darkened(0.15))
		else:
			_r(ci, st, -4.4, -29.6 + o, 4.4, -28.2 + o, DARK)
			_r(ci, st, -7.6, -29.2 + o, -6.0, -24.2 + o, c.darkened(0.15))
			_r(ci, st, 6.0, -29.2 + o, 7.6, -24.2 + o, c.darkened(0.15))
	_r(ci, st, -0.7, -37.0 + o, 0.7, -30.6 + o, acc)  # gờ giữa mũ
	if tier >= 3:  # sừng
		for s in [-1.0, 1.0]:
			var sx := float(s)
			_p(ci, st, [Vector2(sx * 5.2, -34.0 + o), Vector2(sx * 7.6, -33.0 + o), Vector2(sx * 10.4, -40.5 + o)], acc)
	if tier >= 4:  # mào lửa
		var flame := [Color(0.92, 0.45, 0.16), Color(1.0, 0.7, 0.22), Color(0.92, 0.45, 0.16)]
		for i in 3:
			var fxx := (float(i) - 1.0) * 3.2
			var top := -42.5 - (3.5 if i == 1 else 0.0)
			_p(ci, st, [Vector2(fxx - 1.7, -36.6 + o), Vector2(fxx + 1.7, -36.6 + o), Vector2(fxx, top + o)], flame[i])


## Mũ phù thủy: vành rộng, chóp nhọn gập ngọn, dải mũ; bậc cao có khoá vàng và ngôi sao.
static func _wizard(ci: CanvasItem, st: Dictionary, style: Dictionary, o: float) -> void:
	var c: Color = style["color"]
	var tier := int(style["tier"])
	var by := -32.2 + o
	var band := GOLD if tier >= 2 else c.lightened(0.45)
	_p(ci, st, _ellipse(0.0, by, 11.2, 3.5), c.darkened(0.3))
	_p(ci, st, _ellipse(0.0, by - 0.6, 10.7, 3.0), c)
	_p(ci, st, [Vector2(-6.2, by - 0.8), Vector2(6.2, by - 0.8), Vector2(2.6, by - 11.0), Vector2(-2.6, by - 11.0)], c)
	_p(ci, st, [Vector2(-2.6, by - 11.0), Vector2(2.6, by - 11.0), Vector2(6.4, by - 14.6), Vector2(4.2, by - 15.8), Vector2(0.2, by - 13.0)], c.darkened(0.08))
	_r(ci, st, -6.0, by - 3.8, 6.0, by - 2.0, band)
	if tier >= 2:
		_r(ci, st, -1.3, by - 4.1, 1.3, by - 1.7, GOLD.lightened(0.2))
	if tier >= 4:
		_o(ci, st, 0.0, by - 7.5, 1.3, Color(1.0, 0.95, 0.7))


static func _beast_head(ci: CanvasItem, st: Dictionary, style: Dictionary, cy: float) -> void:
	var c: Color = style["color"]
	var back: bool = st["back"]
	var side: bool = st["side"]
	var fx: float = st["fx"]
	var pink := Color(0.95, 0.65, 0.7)
	for s in [-1.0, 1.0]:
		var sx := float(s)
		_p(ci, st, [Vector2(sx * 6.6, cy - 3.0), Vector2(sx * 2.4, cy - 6.0), Vector2(sx * 5.6, cy - 12.0)], c.darkened(0.15))
		_p(ci, st, [Vector2(sx * 5.4, cy - 4.2), Vector2(sx * 3.3, cy - 6.0), Vector2(sx * 5.3, cy - 9.6)], pink)
	_o(ci, st, 0.0, cy, 7.0, c.darkened(0.2))
	_o(ci, st, 0.0, cy, 6.5, c)
	if back:
		return
	var sn := c.lightened(0.4)
	if side:
		_p(ci, st, _ellipse(fx * 5.2, cy + 2.4, 3.0, 2.2), sn)
		_o(ci, st, fx * 7.4, cy + 1.8, 1.0, DARK)
		_o(ci, st, fx * 3.2, cy - 0.8, 0.95, DARK)
	else:
		_p(ci, st, _ellipse(0.0, cy + 3.0, 3.6, 2.6), sn)
		_o(ci, st, 0.0, cy + 2.2, 1.1, DARK)
		for s in [-1.0, 1.0]:
			_o(ci, st, float(s) * 2.6, cy - 0.8, 0.95, DARK)


# ------------------------------------------------------------------ Ngụy trang kiểu Slime
static func _blob(ci: CanvasItem, st: Dictionary, color: Color, time: float) -> void:
	var sw: float = st["sw"]
	var sq := 1.0 + sin(time * 5.0) * 0.06 + absf(sw) * 0.1
	var ry := 17.0 * sq
	var rx := 11.5 / sq
	var cy := -3.0
	var pts: Array = []
	var outline: Array = []
	for i in 11:
		var a := PI + PI * float(i) / 10.0
		pts.append(Vector2(cos(a) * rx, cy + sin(a) * ry))
		outline.append(Vector2(cos(a) * (rx + 1.2), cy + sin(a) * (ry + 1.2)))
	pts.append(Vector2(rx * 0.9, -0.3))
	pts.append(Vector2(-rx * 0.9, -0.3))
	outline.append(Vector2((rx + 1.2) * 0.9, 0.5))
	outline.append(Vector2(-(rx + 1.2) * 0.9, 0.5))
	_p(ci, st, outline, color.darkened(0.4))
	_p(ci, st, pts, color)
	_p(ci, st, _ellipse(-rx * 0.4, cy - ry * 0.62, rx * 0.2, ry * 0.12), color.lightened(0.45))
	if bool(st["back"]):
		return
	var fx: float = st["fx"]
	var ey := cy - ry * 0.3
	for s in [-1.0, 1.0]:
		if bool(st["side"]) and float(s) * fx < 0.0:
			continue
		var ex := float(s) * rx * 0.34 + fx * rx * 0.3
		_o(ci, st, ex, ey, 2.0, DARK)
		_o(ci, st, ex + 0.5, ey - 0.6, 0.7, Color.WHITE)
	var mx := fx * rx * 0.3
	_r(ci, st, mx - 1.6, ey + 3.6, mx + 1.6, ey + 4.5, DARK)
