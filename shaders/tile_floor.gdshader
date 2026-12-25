shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Warm mottled sandstone tiles. World-space, so MultiMesh tiles and a plain
// quad look the same. An optional baked tile texture adds painted detail.

uniform float tile_size = 0.5;
uniform vec3 clay : source_color = vec3(0.700, 0.525, 0.385);
uniform vec3 sand : source_color = vec3(0.815, 0.660, 0.505);
uniform vec3 rust : source_color = vec3(0.610, 0.405, 0.285);
uniform vec3 grout : source_color = vec3(0.520, 0.420, 0.335);
uniform float grout_width = 0.011;
uniform float tile_variation = 0.55;
uniform sampler2D baked_tile : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform float baked_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_position;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), local.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), local.x),
		local.y);
}

float fbm(vec2 p) {
	float total = 0.0;
	float weight = 0.5;
	for (int octave = 0; octave < 4; octave++) {
		total += value_noise(p) * weight;
		p = p * 2.07 + 17.3;
		weight *= 0.5;
	}
	return total;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 grid = world_position.xz / tile_size;
	vec2 tile = floor(grid);
	vec2 local = fract(grid);
	float seed = hash(tile * 1.7 + 3.1);
	float seed_b = hash(tile * 2.3 + 11.9);

	// Each tile samples its own patch of noise, like stone cut from a slab.
	vec2 stone = local * 2.4 + vec2(seed, seed_b) * 41.0;
	float cloud = fbm(stone);
	float vein = fbm(stone * 2.6 + 9.0);
	vec3 color = mix(clay, sand, smoothstep(0.28, 0.72, cloud));
	color = mix(color, rust, smoothstep(0.52, 0.80, vein) * 0.42);
	color *= 1.0 + (seed - 0.5) * 0.30 * tile_variation;
	color = mix(color, color * vec3(1.05, 0.97, 0.90), seed_b * tile_variation);

	vec3 baked = texture(baked_tile, UV).rgb;
	float baked_light = dot(baked, vec3(0.333));
	color *= mix(1.0, clamp(baked_light / 0.62, 0.75, 1.2), baked_amount);

	// Slightly wobbly grout with a soft worn edge.
	float wobble = (value_noise(world_position.xz * 14.0) - 0.5) * 0.006;
	vec2 edge = min(local, 1.0 - local) * tile_size;
	float distance_to_edge = min(edge.x, edge.y) + wobble;
	float width = fwidth(world_position.x) + fwidth(world_position.z);
	float line = 1.0 - smoothstep(grout_width * 0.5, grout_width * 0.5 + max(width, 0.004), distance_to_edge);
	float worn = 1.0 - smoothstep(0.0, 0.045, distance_to_edge);
	color = mix(color, color * 0.86, worn * 0.6);
	ALBEDO = mix(color, grout, line);
	ROUGHNESS = mix(0.46 + cloud * 0.28, 0.95, line);
	SPECULAR = 0.35;
	AO = 1.0 - line * 0.25;
}
