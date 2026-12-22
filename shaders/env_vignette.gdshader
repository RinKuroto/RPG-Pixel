// Tối góc nhẹ, không đọc ảnh màn hình (dùng cho chất lượng "low").
shader_type canvas_item;
render_mode unshaded;

uniform float vignette : hint_range(0.0, 1.0) = 0.4;
uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec2 c = UV - vec2(0.5);
	float v = smoothstep(0.3, 0.95, length(c * vec2(1.2, 1.35)));
	COLOR = vec4(color.rgb, color.a * v * vignette);
}
