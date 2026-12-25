shader_type canvas_item;
// The glowing laser dot on the score badge.

uniform float pulse : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float radius = length(UV - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.10, 0.20 + pulse * 0.06, radius);
	float body = 1.0 - smoothstep(0.24, 0.46 + pulse * 0.10, radius);
	float glow = pow(max(1.0 - radius, 0.0), 2.0);
	vec3 color = mix(vec3(0.96, 0.16, 0.20), vec3(1.0, 0.95, 0.92), core);
	COLOR = vec4(color, clamp(body + glow * (0.55 + pulse * 0.3), 0.0, 1.0) * COLOR.a);
}
