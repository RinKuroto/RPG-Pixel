class_name Actor
extends CharacterBody2D
## Lớp cơ sở cho Player và Monster: vẽ sprite (hoặc hình tạm), thanh máu,
## buff, làm chậm, nhấp nháy khi trúng đòn.
## Gốc toạ độ của node là vị trí CHÂN nhân vật.

var facing: int = 0  ## 0 xuống, 1 trái, 2 phải, 3 lên
var face_vec: Vector2 = Vector2.DOWN
var anim_time: float = 0.0
var moving: bool = false
var dead: bool = false
var flash_timer: float = 0.0
var slow_pct: float = 0.0
var slow_timer: float = 0.0
var buffs: Dictionary = {}  ## stat -> {"amount": float, "time": float}
var sprite_spec: Dictionary = {}
var body_color: Color = Color.WHITE
var body_size: float = 12.0  ## bán kính hình tạm
var bar_color: Color = Color(0.85, 0.2, 0.2)
var label_color: Color = Color.WHITE
var show_bars: bool = true
var bar_width: float = 30.0  ## chiều rộng thanh máu trên đầu
var name_size: int = 11  ## cỡ chữ tên trên đầu
var targeted: bool = false
var anim_state: String = ""  ## trạng thái hoạt ảnh đang phát ("" = đứng / đi bình thường): attack, cast, hurt, die, tên chiêu... (xem Assets.draw_entity)
var anim_state_t: float = 0.0
var anim_hit_time: float = 0.0  ## giây từ lúc bắt đầu hoạt ảnh vừa phát tới khung "hit_frame" (0 = đòn trúng ngay); play_anim đặt
var _anim_len: float = 0.0
var _anim_hold: bool = false
var _sched: Array = []  ## việc chờ chạy sau một khoảng giây: [giây còn lại, Callable]


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	shape.shape = circle
	shape.position = Vector2(0, -4)
	add_child(shape)


func _process(delta: float) -> void:
	anim_time += delta
	if anim_state != "":
		anim_state_t += delta
		if not _anim_hold and anim_state != "die" and anim_state_t >= _anim_len:
			anim_state = ""
	if not _sched.is_empty():
		_run_sched(delta)
	if flash_timer > 0.0:
		flash_timer -= delta
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_pct = 0.0
	for stat in buffs.keys():
		buffs[stat]["time"] = float(buffs[stat]["time"]) - delta
		if float(buffs[stat]["time"]) <= 0.0:
			buffs.erase(stat)
	queue_redraw()


# ------------------------------------------------------------------ hoạt ảnh trạng thái (attack, cast, hurt, die...)
## Phát hoạt ảnh trạng thái. names: tên (String) hoặc danh sách tên thử lần lượt, dùng tên đầu tiên có sheet (ví dụ ["bite", "attack"]:
## sheet riêng của chiêu trước, sheet chung sau). hold: giữ khung cuối cho tới khi gọi release_anim() / clear_anim()
## (dùng cho thời gian gồng chiêu). Trả về thời lượng giây, hoặc 0 nếu không có sheet nào (thực thể giữ hình đang có, không đổi gì).
## Sau khi gọi, anim_hit_time là thời điểm đòn trúng (giây) theo "hit_frame" của hoạt ảnh đó.
func play_anim(names: Variant, hold: bool = false) -> float:
	anim_hit_time = 0.0
	if sprite_spec.is_empty() or anim_state == "die":
		return 0.0
	var list: Array = names if names is Array else [names]
	for raw in list:
		var st := str(raw)
		var info := Assets.anim_info(sprite_spec, st)
		if info.is_empty():
			continue
		if st == "hurt" and anim_state != "" and anim_state != "hurt":
			return 0.0  # trúng đòn không ngắt hoạt ảnh đang đánh / niệm
		anim_state = st
		anim_state_t = 0.0
		_anim_len = float(info["duration"])
		_anim_hold = hold or bool(info["loop"])
		anim_hit_time = float(info["hit_time"])
		return _anim_len
	return 0.0


## Thôi giữ khung cuối: hoạt ảnh đang phát chạy nốt rồi trở về dáng đứng / đi.
func release_anim() -> void:
	_anim_hold = false


## Dừng hoạt ảnh trạng thái ngay (trừ khi đã gục).
func clear_anim() -> void:
	if anim_state != "die":
		anim_state = ""
	_anim_hold = false


## Chạy fn sau delay giây (đòn đánh chờ tới khung "hit_frame" của hoạt ảnh). Hủy tự nhiên khi thực thể bị xoá.
func schedule(delay: float, fn: Callable) -> void:
	_sched.append([delay, fn])


func _run_sched(delta: float) -> void:
	var due: Array = []
	for i in range(_sched.size() - 1, -1, -1):
		_sched[i][0] = float(_sched[i][0]) - delta
		if float(_sched[i][0]) <= 0.0:
			due.push_front(_sched[i][1])
			_sched.remove_at(i)
	for fn in due:
		if (fn as Callable).is_valid():
			(fn as Callable).call()


# ------------------------------------------------------------------ buff / debuff
func buff_mult(stat: String) -> float:
	return 1.0 + float(buffs.get(stat, {}).get("amount", 0.0))


func apply_buff(stat: String, amount: float, duration: float) -> void:
	buffs[stat] = {"amount": amount, "time": duration}


func apply_slow(pct: float, duration: float) -> void:
	slow_pct = maxf(slow_pct, pct)
	slow_timer = maxf(slow_timer, duration)


func speed_factor() -> float:
	return 1.0 - slow_pct


func set_facing_from(v: Vector2) -> void:
	if v.length() < 0.01:
		return
	face_vec = v.normalized()
	facing = Assets.dir_from_vector(v, facing)


# ------------------------------------------------------------------ các hàm lớp con ghi đè
func hp_ratio() -> float:
	return 1.0


func display_name() -> String:
	return ""


func get_attack() -> float:
	return 0.0


func get_defense() -> float:
	return 0.0


func take_damage(_amount: int, _crit: bool = false, _source: Node = null) -> void:
	pass


func head_height() -> float:
	if sprite_spec.has("frame_h"):
		return float(sprite_spec["frame_h"]) * float(sprite_spec.get("scale", 1.0)) + _body_lift()
	return body_size * 2.0 + _body_lift()


## Chiều cao dùng để tính tâm cơ thể (mặc định bằng head_height; Player ghi đè vì mũ phù thủy cao hơn thân).
func _body_height() -> float:
	return head_height()


## Tâm cơ thể (dùng để nhắm bắn, tính khoảng cách)
func center_pos() -> Vector2:
	return global_position + Vector2(0, -_body_height() * 0.4)


# ------------------------------------------------------------------ vẽ
## Lớp con ghi đè để cho nhân vật "gục" (hoạt ảnh cảnh gục). Trả về {"offset": Vector2, "angle": float, "scale": Vector2, "alpha": float,
## "sprite": Dictionary (hình gục riêng, tuỳ chọn), "t": giây} hoặc {} khi bình thường.
func _death_pose() -> Dictionary:
	return {}


func _draw() -> void:
	var pose := _death_pose()
	if not pose.is_empty():
		_draw_fallen(pose)
		return
	# bóng dưới chân: một vệt bầu dục dẹt cố định sát chân, không phụ thuộc mặt trời hay đèn.
	# Map bật bóng thì dùng màu / độ đậm của map (giống bóng chân cây, nhà - ShadowLayer), không thì đen mờ như mặc định
	var w := Game.world as World
	var sc := Color(0, 0, 0, 0.28)
	if w != null and w.shadow_alpha > 0.0:
		sc = Color(w.shadow_color.r, w.shadow_color.g, w.shadow_color.b, clampf(w.shadow_alpha, 0.18, 0.6))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, body_size * 0.9, sc)
	if targeted:
		var ring_tex := Assets.tex("misc/ring_target_monster")  # ảnh vòng chọn do bạn vẽ (vòng tròn nhìn từ trên xuống)
		if ring_tex != null:
			var rr := body_size + 6.0
			draw_texture_rect(ring_tex, Rect2(-rr, -rr, rr * 2.0, rr * 2.0), false)
		else:
			draw_arc(Vector2.ZERO, body_size + 5.0, 0.0, TAU, 28, Color(1.0, 0.25, 0.25, 0.95), 2.5)
	_draw_ground_fx()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	_draw_under_body()
	var lift := _body_lift()
	if lift != 0.0:
		draw_set_transform(Vector2(0.0, -lift), 0.0, Vector2.ONE)
	if not _draw_sprite_body(facing, anim_time, moving, flash_timer > 0.0, 1.0):
		_draw_placeholder()
	if lift != 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_over_body()
	_draw_overhead()


## Vẽ nhân vật đang gục: xoay / dịch / mờ dần quanh chân, không vẽ tên và thanh máu.
func _draw_fallen(pose: Dictionary) -> void:
	var a: float = float(pose.get("alpha", 1.0))
	modulate.a = a
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, body_size * 0.9, Color(0, 0, 0, 0.28))
	var off: Vector2 = pose.get("offset", Vector2.ZERO)
	var sc: Vector2 = pose.get("scale", Vector2.ONE)
	draw_set_transform(off, float(pose.get("angle", 0.0)), sc)
	var spr: Dictionary = pose.get("sprite", {})
	var drawn := false
	if pose.has("state"):  # gục bằng sheet trạng thái của sprite (monsters/wolf_die.png...)
		drawn = Assets.draw_entity(self, sprite_spec, facing, anim_time, false, str(pose["state"]), float(pose.get("t", 0.0)))
	elif not spr.is_empty():
		drawn = Assets.draw_anim_once(self, spr, facing, float(pose.get("t", 0.0)))
	if not drawn:
		drawn = _draw_sprite_body(facing, anim_time, false, false, 1.0)
	if not drawn:
		_draw_placeholder()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Vẽ thân nhân vật bằng sprite; trả về false nếu chưa có hình (lúc đó vẽ hình tròn tạm). Player ghi đè để vẽ diện mạo ghép lớp
## (đầu / thân / chân theo trang bị, Ngụy trang) bằng Paperdoll.
func _draw_sprite_body(dir: int, time: float, is_moving: bool, flash: bool, alpha: float) -> bool:
	return Assets.draw_entity(self, sprite_spec, dir, time, is_moving, anim_state, anim_state_t, flash, alpha)


## Lớp con ghi đè để vẽ hiệu ứng dưới chân (vòng sáng của quái Tinh Anh / Boss...).
## Được gọi khi hệ toạ độ đang bị dẹt theo chiều dọc, nên hình tròn sẽ hiện thành hình elip nằm trên mặt đất.
func _draw_ground_fx() -> void:
	pass


## Lớp con ghi đè để vẽ thứ nằm DƯỚI thân (thú cưỡi của người chơi). Vẽ ở hệ toạ độ bình thường, gốc là chân.
func _draw_under_body() -> void:
	pass


## Lớp con ghi đè để vẽ thứ nằm TRƯỚC thân (lớp phủ của thú cưỡi che phần hông / đùi người cưỡi). Hệ toạ độ bình thường, gốc là chân.
func _draw_over_body() -> void:
	pass


## Độ nâng thân lên khỏi mặt đất (pixel): người cưỡi ngồi cao hơn, thú cưng bay lơ lửng. Bóng vẫn nằm dưới chân.
func _body_lift() -> float:
	return 0.0


func _draw_placeholder() -> void:
	var c := body_color
	if flash_timer > 0.0:
		c = c.lerp(Color.WHITE, 0.7)
	var r := body_size
	var centre := Vector2(0, -r)
	draw_circle(centre, r, c.darkened(0.4))
	draw_circle(centre, r - 1.5, c)
	if facing != 3:
		var perp := Vector2(-face_vec.y, face_vec.x)
		var eye_c := centre + face_vec * (r * 0.4)
		for s in [-1.0, 1.0]:
			var p: Vector2 = eye_c + perp * (r * 0.32 * s) + Vector2(0, -2)
			draw_circle(p, 2.2, Color.WHITE)
			draw_circle(p + face_vec * 0.8, 1.1, Color.BLACK)


func _draw_overhead() -> void:
	var top := -head_height() - 6.0
	var font := Assets.font()
	var nm := display_name()
	if nm != "":
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
		var tp := Vector2(-w * 0.5, top - 5.0)
		draw_string(font, tp + Vector2(1, 1), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, Color(0, 0, 0, 0.8))
		draw_string(font, tp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, label_color)
	if show_bars:
		var bw := bar_width
		draw_rect(Rect2(-bw * 0.5, top, bw, 4.0), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(-bw * 0.5 + 0.5, top + 0.5, (bw - 1.0) * clampf(hp_ratio(), 0.0, 1.0), 3.0), bar_color)
