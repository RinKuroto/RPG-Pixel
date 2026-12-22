// Hậu kỳ toàn màn hình (đặt dưới HUD): mờ rìa kiểu tilt-shift, phát sáng giả (bloom), chỉnh màu, tối góc.
// Đọc ảnh màn hình nên khá nặng trên máy yếu: EnvironmentFX chỉ bật khi có tham số khác mặc định và chất lượng từ "medium" trở lên.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette : hint_range(0.0, 1.0) = 0.0;
uniform float blur : hint_range(0.0, 1.0) = 0.0;
uniform float bloom : hint_range(0.0, 2.0) = 0.0;
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform float contrast : hint_range(0.5, 1.5) = 1.0;
uniform float brightness : hint_range(-0.5, 0.5) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);
	float edge = smoothstep(0.16, 0.7, length(c * vec2(0.9, 1.25)));
	vec3 col = textureLod(screen_tex, uv, blur * edge * 3.0).rgb;
	if (bloom > 0.0) {
		vec3 glow = textureLod(screen_tex, uv, 3.0).rgb;
		float lum = dot(glow, vec3(0.299, 0.587, 0.114));
		col += glow * smoothstep(0.5, 0.95, lum) * bloom * 0.6;
	}
	float g = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(g), col, saturation);
	col = (col - vec3(0.5)) * contrast + vec3(0.5) + vec3(brightness);
	col = mix(col, col * tint.rgb, tint_amount);
	col *= 1.0 - vignette * smoothstep(0.3, 0.95, length(c * vec2(1.2, 1.35)));
	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
