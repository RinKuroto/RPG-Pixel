// Sương mù trôi: nhiễu fbm không cần ảnh, bám theo vị trí camera để sương "đứng yên" trong thế giới.
// Tham số do EnvironmentFX gán mỗi khung hình (cam, zoom, view_size) và theo env.fog của map.
shader_type canvas_item;
render_mode unshaded;

uniform vec4 fog_color : source_color = vec4(0.8, 0.84, 0.88, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.3;
uniform vec2 drift = vec2(0.02, 0.006);
uniform float cell = 480.0;
uniform vec2 cam = vec2(0.0);
uniform float zoom = 1.0;
uniform vec2 view_size = vec2(960.0, 540.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 world = cam + (UV - vec2(0.5)) * view_size / max(zoom, 0.01);
	vec2 p = world / cell + drift * TIME;
	float n = fbm(p);
	float m = smoothstep(0.28, 0.82, n);
	float a = clamp(m * density * 1.6, 0.0, 0.92);
	COLOR = vec4(fog_color.rgb, a * fog_color.a);
}
