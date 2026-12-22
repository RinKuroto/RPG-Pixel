class_name AnimFx
extends Node2D
## Một hoạt ảnh sprite sheet đang phát (SkillFx.play tạo ra, phát hết thì tự xoá). Không tự dựng trực tiếp.

var _d: Dictionary = {}
var _t: float = 0.0
var _life: float = 0.5
var _angle: float = 0.0
var _flip: bool = false
var _fit_w: float = 0.0
var _length: float = 0.0
var _tint: Color = Color.WHITE
var _follow: Node2D = null
var _rel: Vector2 = Vector2.ZERO  ## vị trí so với node bám theo
var _speed: float = 1.0  ## tốc độ phát (giãn khung cho vừa thời gian cho trước)


func setup(d: Dictionary, pos: Vector2, dir: Vector2, fit_w: float, length: float, follow: Node2D, life: float = 0.0) -> void:
	_d = d
	position = pos
	z_index = 90
	_fit_w = fit_w
	_length = length
	var dv := dir if dir.length() > 0.01 else Vector2.RIGHT
	_angle = dv.angle() if bool(d["rotate"]) else 0.0
	_flip = bool(d["mirror"]) and not bool(d["rotate"]) and dv.x < 0.0
	_tint = Color(d["color"]) if bool(d["tint"]) else Color.WHITE
	var dur := float(d["duration"])
	if dur > 0.0:
		_life = dur
	elif bool(d["loop"]):
		_life = 1.0  # lặp mà không khai "duration" thì chỉ chạy 1 giây rồi tự xoá
	else:
		_life = float(d["frames"]) / float(d["fps"])
	if life > 0.0:
		_life = life
		if bool(d["stretch"]) and not bool(d["loop"]):
			_speed = (float(d["frames"]) / float(d["fps"])) / life  # các khung trải đều hết thời gian cảnh báo
	if bool(d["add"]):
		material = SkillFx.add_material()
	_follow = follow
	if follow != null:
		_rel = pos - follow.global_position


func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		queue_free()
		return
	if _follow != null:
		if is_instance_valid(_follow):
			global_position = _follow.global_position + _rel
		else:
			_follow = null
	queue_redraw()


func _draw() -> void:
	if _d.is_empty():
		return
	SkillFx.draw_frame(self, _d, _t * _speed, _angle, _flip, _fit_w, _length, _tint)
