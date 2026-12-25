shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Translucent beam. The cylinder is brightest down its middle.

uniform vec3 beam_color : source_color = vec3(1.0, 0.14, 0.20);
uniform vec3 core_color : source_color = vec3(1.0, 0.52, 0.50);
uniform float strength = 0.55;
uniform float fade_start = 0.0;

varying float along_beam;

void vertex() {
	// Unit-height cylinder: 0 at the source, 1 at the tip.
	along_beam = VERTEX.y + 0.5;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(facing, 6.0);
	float body = pow(facing, 1.6);
	float along = mix(fade_start, 1.0, smoothstep(0.0, 0.55, along_beam));
	float shimmer = 0.94 + 0.06 * sin(TIME * 31.0 + along_beam * 40.0);
	ALBEDO = mix(beam_color, core_color, core) * 1.35;
	ALPHA = clamp((body * 0.55 + core * 0.45) * strength * along * shimmer, 0.0, 1.0);
}
