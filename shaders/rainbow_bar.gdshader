shader_type canvas_item;
// Glossy cyan to gold to coral meter fill, drawn on one rounded ColorRect.

uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 5.0;
uniform float burst : hint_range(0.0, 1.0) = 0.0;
uniform vec3 empty_color : source_color = vec3(0.86, 0.80, 0.70);
uniform vec3 color_a : source_color = vec3(0.16, 0.75, 0.80);
uniform vec3 color_b : source_color = vec3(0.55, 0.83, 0.62);
uniform vec3 color_c : source_color = vec3(0.98, 0.80, 0.40);
uniform vec3 color_d : source_color = vec3(0.98, 0.42, 0.40);

float capsule(vec2 p, float left, float right, float radius) {
	p.x -= clamp(p.x, left + radius, max(right - radius, left + radius));
	return length(p) - radius;
}

vec3 rainbow(float t) {
	t = clamp(t, 0.0, 1.0) * 3.0;
	if (t < 1.0) { return mix(color_a, color_b, t); }
	if (t < 2.0) { return mix(color_b, color_c, t - 1.0); }
	return mix(color_c, color_d, t - 2.0);
}

void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y - 0.5);
	float soft = fwidth(p.y) * 1.2;
	float track = 1.0 - smoothstep(-soft, soft, capsule(p, 0.0, aspect, 0.5));
	float inset = 0.07;
	float right = mix(inset, aspect - inset, fill);
	float body = capsule(p, inset, right, 0.5 - inset);
	float inside = (1.0 - smoothstep(-soft, soft, body)) * step(0.004, fill);
	float shift = burst * TIME * 0.6;
	vec3 color = rainbow(mix(UV.x, abs(fract(UV.x - shift) * 2.0 - 1.0), burst));
	color = mix(color, vec3(1.0), (1.0 - smoothstep(-0.32, 0.02, p.y)) * 0.34 * smoothstep(-0.44, -0.30, p.y));
	color *= 1.0 - smoothstep(0.10, 0.45, p.y) * 0.16;
	vec3 groove = empty_color * (1.0 - (1.0 - smoothstep(-0.5, 0.15, p.y)) * 0.22);
	COLOR = vec4(mix(groove, color, inside), track);
}
