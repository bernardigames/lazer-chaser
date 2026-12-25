shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// White-hot core, magenta-red halo and a thin ivory ring that keeps the dot
// readable on the red tote.

uniform vec3 halo_color : source_color = vec3(1.0, 0.035, 0.10);
uniform vec3 core_color : source_color = vec3(1.0, 0.94, 0.90);
uniform vec3 ring_color : source_color = vec3(1.0, 0.96, 0.88);
uniform float size = 0.70;
uniform float core_radius = 0.045;
uniform float halo_radius = 0.150;
uniform float energy = 1.9;
// The Compatibility look widens these two in place of Forward+ bloom.
uniform float glow_amount = 0.55;
uniform float glow_falloff = 2.6;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float radius = length(UV - 0.5) * size;
	float flicker = 1.0 + 0.05 * sin(TIME * 23.0) + pulse * 0.35;
	float core = 1.0 - smoothstep(core_radius * 0.55, core_radius * 1.05 * flicker, radius);
	float halo = 1.0 - smoothstep(halo_radius * 0.45, halo_radius * flicker, radius);
	float ring = 1.0 - smoothstep(0.0, 0.010, abs(radius - halo_radius * (1.12 + pulse * 0.6)));
	float glow = pow(max(1.0 - radius / (size * 0.5), 0.0), glow_falloff);
	vec3 color = halo_color * energy;
	color = mix(color, ring_color * 1.4, ring * (0.35 + 0.65 * pulse) * (1.0 - halo * 0.6));
	color = mix(color, core_color * energy * 1.7, core);
	ALBEDO = color;
	ALPHA = clamp(core + halo * 0.88 + glow * glow_amount + ring * (0.30 + 0.6 * pulse), 0.0, 1.0) * opacity;
}
