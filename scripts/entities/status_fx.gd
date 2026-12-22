class_name StatusFx
extends Node2D
## Hiệu ứng hoạt ảnh (sprite sheet) cho TRẠNG THÁI trên quái: cháy, bỏng lạnh, trúng độc, choáng, đóng băng,
## trói chân, thiêu đốt (giảm sát thương), làm chậm, đánh dấu gai, DoT chung, và lúc bung gai nhọn.
##
## Ảnh: assets/effects/status_fx/<id>/body.png (dải khung xếp ngang, khung vuông cạnh = chiều cao ảnh, nền trong suốt).
## Riêng "burst" (bung gai nhọn) dùng assets/effects/status_fx/burst/burst.png, phát MỘT lần rồi tự xoá.
## Sinh ảnh mẫu: python3 art_src/status_fx/make_status_fx.py
## Chỉnh từng id trong config.json -> "status_anim": fps, scale, offset [x, y], frames, sheet, blend (mix/add),
## tint + color, duration. Id nào không có ảnh thì quái vẽ hình tạm bằng code như cũ (Monster._draw_ground_fx).

const DIR := "effects/status_fx/"
const IDS := ["burn", "poison", "chill", "freeze", "stun", "root", "weaken", "slow", "dot", "mark", "paralyze", "burst"]
const DEFAULT_FPS := {"burn": 10.0, "poison": 8.0, "chill": 8.0, "freeze": 6.0, "stun": 8.0, "root": 6.0, "weaken": 8.0, "slow": 5.0, "dot": 8.0, "mark": 6.0, "paralyze": 12.0, "burst": 16.0}
const ADD_IDS := ["burn", "chill", "poison", "dot", "mark", "paralyze", "burst"]  # mặc định cộng sáng (blend "add") cho các id này

static var _cache: Dictionary = {}


## Khối cấu hình riêng của một id trong config.json -> "status_anim" ({} nếu không có).
static func cfg(id: String) -> Dictionary:
	var raw: Variant = DB.cfg("status_anim", {})
	if raw is Dictionary:
		var d: Variant = (raw as Dictionary).get(id, {})
		if d is Dictionary:
			return d
	return {}


static func _vec(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() == 2:
		var a: Array = v
		return Vector2(float(a[0]), float(a[1]))
	return fallback


static func _stage_of(id: String) -> String:
	return "burst" if id == "burst" else "body"


## Thông số sheet của một id (có ảnh trong assets/effects/status_fx/<id>/ hoặc "sheet" trỏ tới ảnh khác). {} nếu chưa có ảnh.
static func stage(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var out: Dictionary = {}
	var c := cfg(id)
	var t := Assets.tex(str(c.get("sheet", DIR + id + "/" + _stage_of(id))))
	if t != null:
		var fh := maxi(1, int(c.get("frame_h", t.get_height())))
		var fw := maxi(1, int(c.get("frame_w", fh)))
		var cols := maxi(1, int(float(t.get_width()) / float(fw)))
		out = {
			"tex": t, "fw": fw, "fh": fh, "cols": cols,
			"frames": clampi(int(c.get("frames", cols)), 1, cols),
			"fps": maxf(1.0, float(c.get("fps", DEFAULT_FPS.get(id, 8.0)))),
			"loop": id != "burst",
			"scale": maxf(0.05, float(c.get("scale", 1.0))),
			"offset": _vec(c.get("offset"), Vector2.ZERO),
			"rotate": false, "mirror": false, "fit": false, "anchor": "center", "stretch": false,
			"add": str(c.get("blend", "add" if id in ADD_IDS else "mix")) == "add",
			"tint": bool(c.get("tint", false)),
			"color": Color.from_string(str(c.get("color", "#ffffff")), Color.WHITE),
			"duration": maxf(0.0, float(c.get("duration", 0.0))),
			"follow": false, "where": "random", "count": 1,
		}
	_cache[id] = out
	return out


static func has(id: String) -> bool:
	return not stage(id).is_empty()


## Gắn hiệu ứng id lên một node (quái): node con bám theo chủ, lặp liên tục tới khi chủ gọi remove()/queue_free().
## life > 0: tự xoá sau chừng đó giây. Trả về null nếu id chưa có ảnh.
static func attach(host: Node2D, id: String, life: float = 0.0) -> StatusFx:
	if host == null or not is_instance_valid(host):
		return null
	var d := stage(id)
	if d.is_empty():
		return null
	var fx := StatusFx.new()
	fx.setup(id, life)
	host.add_child(fx)
	return fx


## Phát MỘT lần tại chỗ (bung gai nhọn): đặt ở tâm cơ thể chủ rồi tự xoá khi hết khung.
static func burst(host: Node2D, id: String = "burst") -> bool:
	if host == null or not is_instance_valid(host) or Game.world == null:
		return false
	var d := stage(id)
	if d.is_empty():
		return false
	var fx := StatusFx.new()
	fx.setup(id, maxf(0.05, float(d["frames"]) / float(d["fps"])))
	Game.world.add_child(fx)
	var at: Vector2 = host.global_position
	if host.has_method("center_pos"):
		var v: Variant = host.call("center_pos")
		if v is Vector2:
			at = v
	fx.global_position = at
	return true


var fx_id: String = ""
var _d: Dictionary = {}
var _t: float = 0.0
var _life: float = 0.0  ## > 0: tự xoá sau chừng này giây (burst, mark); <= 0: sống theo trạng thái
var _tint: Color = Color.WHITE


func setup(p_id: String, p_life: float = 0.0) -> void:
	fx_id = p_id
	_d = stage(p_id)
	_life = p_life
	z_index = 2
	if bool(_d.get("add", false)):
		material = SkillFx.add_material()
	if bool(_d.get("tint", false)):
		_tint = Color(_d.get("color", Color.WHITE))
	position = Vector2.ZERO  # offset nằm trong draw_frame (d["offset"])


func _process(delta: float) -> void:
	if _d.is_empty():
		queue_free()
		return
	_t += delta
	if _life > 0.0 and _t >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if _d.is_empty():
		return
	SkillFx.draw_frame(self, _d, _t, 0.0, false, 0.0, 0.0, _tint)
