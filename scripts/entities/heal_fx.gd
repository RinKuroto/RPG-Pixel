class_name HealFx
extends Node2D
## Hiệu ứng hồi phục / hồi sinh quanh một nhân vật (người chơi, hoặc chủ của thú cưng đang hồi máu cho họ). Tự bám theo nhân vật và tự xoá khi phát hết.
## Có 5 loại (id):
##   potion_hp  dùng bình / đồ ăn hồi máu          potion_mp  dùng bình hồi mana
##   heal       kỹ năng hồi máu (và thú cưng / đồng hành hồi máu)      mana  thú cưng / đồng hành hồi mana
##   revive     được hồi sinh (vật phẩm hồi sinh, hồi sinh tại chỗ trong phó bản, hồi sinh ở điểm hồi sinh sau khi gục)
## Hình tạm vẽ bằng code. Muốn dùng hình của bạn: đặt sprite sheet vào assets/effects/status/<id>/cast.png (dải khung xếp ngang như hoạt ảnh kỹ năng,
## ví dụ assets/effects/status/potion_hp/cast.png). Loại nào có ảnh thì hình tạm của loại đó tắt. Chỉnh số khung / tốc độ / kích thước / vị trí
## bằng khối "status_fx" trong config.json. Riêng kỹ năng hồi máu còn có thể có ảnh riêng tại assets/effects/skills/<id kỹ năng>/cast.png.
## Hướng dẫn đầy đủ: README, mục "Hiệu ứng hồi phục và hồi sinh".

const IDS := ["potion_hp", "potion_mp", "heal", "mana", "revive"]
const NS := "status"
const LIFE := {"potion_hp": 0.95, "potion_mp": 0.95, "heal": 1.25, "mana": 1.25, "revive": 1.8}
const COLORS := {"potion_hp": "#62e684", "potion_mp": "#5aa8ff", "heal": "#8affb0", "mana": "#78b4ff", "revive": "#ffe08a"}
const COUNT := {"potion_hp": 8, "potion_mp": 8, "heal": 12, "mana": 12, "revive": 18}

var id: String = "potion_hp"
var target: Node2D = null
var color: Color = Color.WHITE
var life: float = 1.0
var _t: float = 0.0
var _h: float = 36.0  ## chiều cao thân nhân vật (px), để hạt bay lên tới đầu
var _parts: Array = []


# ------------------------------------------------------------------ API
## Khối config.json -> "status_fx".
static func config() -> Dictionary:
	var raw: Variant = DB.cfg("status_fx", {})
	if raw is Dictionary:
		var d: Dictionary = raw
		return d
	return {}


static func enabled() -> bool:
	return bool(config().get("enabled", true))


## Màu của loại fid: config.status_fx.<id>.color, không có thì màu mặc định.
static func color_of(fid: String) -> Color:
	var hex := str(COLORS.get(fid, "#ffffff"))
	var raw: Variant = config().get(fid, {})
	if raw is Dictionary:
		var d: Dictionary = raw
		hex = str(d.get("color", hex))
	return Color.from_string(hex, Color.WHITE)


## Phát hiệu ứng loại fid quanh who. tint (alpha > 0) ép màu, ví dụ màu riêng của một kỹ năng hồi máu.
static func play(fid: String, who: Node2D, tint: Color = Color(0, 0, 0, 0)) -> void:
	if who == null or not is_instance_valid(who) or Game.world == null or not enabled():
		return
	if not (fid in IDS):
		return
	if SkillFx.has(fid, "cast", NS):  # có ảnh của bạn thì dùng ảnh, không vẽ hình tạm
		SkillFx.play(fid, "cast", _mid(who), Vector2.RIGHT, 0.0, who, 0.0, NS)
		return
	var fx := HealFx.new()
	fx.setup(fid, who, tint if tint.a > 0.0 else color_of(fid))
	Game.world.add_child(fx)


## Điểm giữa thân nhân vật (nếu có center_pos), không thì cao hơn chân một chút.
static func _mid(who: Node2D) -> Vector2:
	if who.has_method("center_pos"):
		var v: Variant = who.call("center_pos")
		if v is Vector2:
			var vv: Vector2 = v
			return vv
	return who.global_position + Vector2(0, -20)


# ------------------------------------------------------------------ vòng đời
func setup(fid: String, who: Node2D, col: Color) -> void:
	id = fid
	target = who
	color = col
	life = float(LIFE.get(fid, 1.0))
	z_index = 91
	position = who.global_position
	_h = clampf((who.global_position.y - _mid(who).y) * 2.5, 22.0, 120.0)  # center_pos nằm ở 40% chiều cao thân
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in int(COUNT.get(fid, 8)):
		_parts.append({"x": rng.randf_range(-1.0, 1.0), "d": rng.randf_range(0.0, 0.45), "s": rng.randf_range(0.8, 1.25),
				"z": rng.randf_range(0.7, 1.3), "ph": rng.randf() * TAU})


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	if target != null and is_instance_valid(target):
		global_position = target.global_position
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / life, 0.0, 1.0)
	match id:
		"potion_hp":
			_draw_potion(k, false)
		"potion_mp":
			_draw_potion(k, true)
		"heal":
			_draw_heal(k, false)
		"mana":
			_draw_heal(k, true)
		"revive":
			_draw_revive(k)


# ------------------------------------------------------------------ hình vẽ dùng chung
## Vòng sáng dẹt dưới chân (nhìn từ trên xuống).
func _ring(r: float, a: float, w: float, col: Color) -> void:
	if a <= 0.0 or r <= 0.5:
		return
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.42))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(col, a), w)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ground_glow(r: float, a: float, col: Color) -> void:
	if a <= 0.0:
		return
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.42))
	for i in 3:
		draw_circle(Vector2.ZERO, r * (1.0 - float(i) * 0.25), Color(col, a * (0.12 + 0.08 * float(i))))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Cột sáng mờ từ chân lên cao h: 3 lớp chồng, đậm ở chân và nhạt dần lên trên.
func _column(h: float, a: float, wid: float, col: Color) -> void:
	if a <= 0.0 or h <= 1.0:
		return
	for i in 3:
		var w := wid * (1.0 - float(i) * 0.28)
		var pts := PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(w * 0.7, -h), Vector2(-w * 0.7, -h)])
		var cs := PackedColorArray([Color(col, a * 0.35), Color(col, a * 0.35), Color(col, 0.0), Color(col, 0.0)])
		draw_polygon(pts, cs)


func _plus(p: Vector2, s: float, col: Color) -> void:
	var w := maxf(1.5, s * 0.55)
	draw_line(p + Vector2(-s, 0), p + Vector2(s, 0), col, w)
	draw_line(p + Vector2(0, -s), p + Vector2(0, s), col, w)


## Sao bốn cánh (kim cương + vạch ngang).
func _spark(p: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.45, 0), p + Vector2(0, s), p + Vector2(-s * 0.45, 0)])
	draw_colored_polygon(pts, col)
	draw_line(p + Vector2(-s, 0), p + Vector2(s, 0), Color(col, col.a * 0.6), 1.0)


func _heart(p: Vector2, s: float, col: Color) -> void:
	draw_circle(p + Vector2(-s * 0.5, -s * 0.25), s * 0.55, col)
	draw_circle(p + Vector2(s * 0.5, -s * 0.25), s * 0.55, col)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 1.02, -s * 0.05), p + Vector2(s * 1.02, -s * 0.05), p + Vector2(0, s * 1.05)]), col)


# ------------------------------------------------------------------ từng loại
## Dùng bình: vòng sáng dưới chân, cột sáng mờ và các dấu cộng (máu) / sao (mana) bay lên.
func _draw_potion(k: float, mana: bool) -> void:
	var col := color
	var fade := 1.0 - smoothstep(0.55, 1.0, k)
	var grow := minf(1.0, k * 3.0)
	_ground_glow(26.0 * (0.6 + 0.4 * grow), fade, col)
	_ring(8.0 + 30.0 * grow, fade, 2.5, col)
	_column(_h * 1.15 * minf(1.0, k * 2.5), fade * 0.9, 13.0, col)
	for part in _parts:
		var pr: Dictionary = part
		var tt := (_t - float(pr["d"])) / (life * 0.7)
		if tt <= 0.0 or tt >= 1.0:
			continue
		var p := Vector2(float(pr["x"]) * 17.0 + sin(tt * 5.0 + float(pr["ph"])) * 3.0, -4.0 - tt * _h * 1.25 * float(pr["s"]))
		var a := sin(tt * PI)
		var sz := 3.2 * float(pr["z"])
		if mana:
			_spark(p, sz * 1.5, Color(col.lightened(0.35), a))
		else:
			_plus(p, sz, Color(col.lightened(0.3), a))


## Kỹ năng hồi máu / thú cưng hồi: mạnh hơn bình, thêm vòng sóng thứ hai, hạt xoáy quanh người và trái tim (hoặc sao) nổi lên trên đầu.
func _draw_heal(k: float, mana: bool) -> void:
	var col := color
	var fade := 1.0 - smoothstep(0.6, 1.0, k)
	var grow := minf(1.0, k * 2.5)
	_ground_glow(38.0 * (0.6 + 0.4 * grow), fade, col)
	_ring(10.0 + 46.0 * grow, fade, 3.0, col)
	var k2 := clampf((k - 0.18) * 1.6, 0.0, 1.0)
	if k2 > 0.0 and k2 < 1.0:
		_ring(8.0 + 56.0 * k2, 1.0 - k2, 2.0, col.lightened(0.3))
	_column(_h * 1.3 * minf(1.0, k * 2.2), fade, 19.0, col)
	for part in _parts:
		var pr: Dictionary = part
		var tt := (_t - float(pr["d"])) / (life * 0.75)
		if tt <= 0.0 or tt >= 1.0:
			continue
		var ang := float(pr["ph"]) + tt * TAU * 1.1
		var p := Vector2(cos(ang) * (16.0 + 8.0 * float(pr["z"])), -6.0 - tt * _h * 1.2 * float(pr["s"]) + sin(ang) * 4.0)
		var a := sin(tt * PI)
		var sz := 3.4 * float(pr["z"])
		if mana:
			_spark(p, sz * 1.5, Color(col.lightened(0.35), a))
		else:
			_plus(p, sz, Color(col.lightened(0.3), a))
	var tk := clampf((k - 0.1) / 0.8, 0.0, 1.0)
	if tk > 0.0 and tk < 1.0:
		var top := Vector2(0, -_h * 1.05 - tk * 22.0)
		var ha := sin(tk * PI)
		if mana:
			_spark(top, 9.0, Color(col.lightened(0.5), ha))
		else:
			_heart(top, 7.0, Color(col.lerp(Color(1.0, 0.42, 0.5), 0.55), ha))


## Hồi sinh: chớp trắng, trụ sáng rọi từ trên cao xuống, hai vòng sóng lan ra từ chân, tia toả quanh người và các hạt vàng bay lên.
func _draw_revive(k: float) -> void:
	var col := color
	var mid := Vector2(0, -_h * 0.45)
	var fl := 1.0 - clampf(k / 0.14, 0.0, 1.0)
	if fl > 0.0:
		draw_circle(mid, 34.0 + 26.0 * (1.0 - fl), Color(1, 1, 1, 0.75 * fl))
	var env := smoothstep(0.0, 0.14, k) * (1.0 - smoothstep(0.55, 1.0, k))
	if env > 0.0:
		var wid := 24.0 * (1.0 - 0.5 * smoothstep(0.3, 1.0, k))
		var top := -460.0
		for i in 3:
			var w := wid * (1.0 - float(i) * 0.3)
			var a := env * (0.30 + 0.22 * float(i))
			var pts := PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(w * 0.8, top), Vector2(-w * 0.8, top)])
			var cs := PackedColorArray([Color(col, a), Color(col, a), Color(col, 0.0), Color(col, 0.0)])
			draw_polygon(pts, cs)
		_ground_glow(54.0, env, col)
	for j in 2:
		var kk := clampf((k - 0.06 - float(j) * 0.14) / 0.5, 0.0, 1.0)
		if kk > 0.0 and kk < 1.0:
			_ring(10.0 + 78.0 * kk, 1.0 - kk, 3.5 - float(j), col.lightened(0.25 * float(j)))
	var rk := clampf((k - 0.04) / 0.4, 0.0, 1.0)
	if rk > 0.0 and rk < 1.0:
		for n in 14:
			var dv := Vector2.from_angle(TAU * float(n) / 14.0 + 0.2)
			draw_line(mid + dv * (16.0 + 20.0 * rk), mid + dv * (28.0 + 58.0 * rk), Color(col.lightened(0.4), 1.0 - rk), 2.5 * (1.0 - rk) + 0.8)
	for part in _parts:
		var pr: Dictionary = part
		var tt := (_t - 0.15 - float(pr["d"]) * 1.5) / (life * 0.6)
		if tt <= 0.0 or tt >= 1.0:
			continue
		var p := Vector2(float(pr["x"]) * 30.0 + sin(tt * 6.0 + float(pr["ph"])) * 5.0, -tt * (_h + 70.0) * float(pr["s"]))
		var a2 := sin(tt * PI)
		if int(float(pr["ph"]) * 10.0) % 2 == 0:
			_spark(p, 5.0 * float(pr["z"]), Color(col.lightened(0.4), a2))
		else:
			_plus(p, 3.4 * float(pr["z"]), Color(col.lightened(0.5), a2))
