shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// One faint tapered light shaft from the window.

uniform vec3 light_color : source_color = vec3(1.0, 0.86, 0.60);
uniform float strength = 0.075;

void fragment() {
	float across = smoothstep(0.0, 0.30, UV.x) * (1.0 - smoothstep(0.70, 1.0, UV.x));
	float along = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.4) * smoothstep(0.0, 0.08, UV.y);
	float bands = 0.75 + 0.25 * sin(UV.x * 21.0 + sin(TIME * 0.15) * 0.8);
	ALBEDO = light_color;
	ALPHA = across * along * bands * strength;
}
