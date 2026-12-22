class_name MessageLog
extends Control
## Nhật ký thông báo ngắn (nhặt đồ, lên cấp, nhiệm vụ...) tự mờ dần.

const MAX_LINES := 6
const LIFE := 6.0

var lines: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func add(text: String, color: Color = Color.WHITE) -> void:
	lines.append({"text": text, "color": color, "t": 0.0})
	if lines.size() > MAX_LINES:
		lines.pop_front()
	queue_redraw()


func _process(delta: float) -> void:
	if lines.is_empty():
		return
	for l in lines:
		l["t"] = float(l["t"]) + delta
	while not lines.is_empty() and float(lines[0]["t"]) > LIFE:
		lines.pop_front()
	queue_redraw()


func _draw() -> void:
	var font := Assets.font()
	var y := size.y - 4.0
	for i in range(lines.size() - 1, -1, -1):
		var l: Dictionary = lines[i]
		var a := clampf((LIFE - float(l["t"])) / 1.2, 0.0, 1.0)
		var col: Color = l["color"]
		var p := Vector2(4, y)
		draw_string(font, p + Vector2(1, 1), str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, size.x, 13, Color(0, 0, 0, 0.85 * a))
		draw_string(font, p, str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, size.x, 13, Color(col, a))
		y -= 18.0
		if y < 10.0:
			break
