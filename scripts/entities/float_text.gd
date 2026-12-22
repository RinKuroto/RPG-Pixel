class_name FloatText
extends Node2D
## Chữ bay lên rồi mờ dần (số sát thương, +vàng, v.v.)

var text: String = ""
var color: Color = Color.WHITE
var font_size: int = 14
var life: float = 0.9
var rise: float = 28.0
var _t: float = 0.0


func setup(p_text: String, p_color: Color, p_size: int = 14) -> void:
	text = p_text
	color = p_color
	font_size = p_size
	z_index = 100


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a := 1.0 - clampf((_t - life * 0.5) / (life * 0.5), 0.0, 1.0)
	var y := -rise * (_t / life)
	var font := Assets.font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var p := Vector2(-w * 0.5, y)
	draw_string(font, p + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, a * 0.85))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, a))
