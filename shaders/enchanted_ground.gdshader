shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_grass : source_color = vec3(0.11, 0.21, 0.23);
uniform vec3 stone_color : source_color = vec3(0.20, 0.26, 0.34);
uniform vec3 moss_color : source_color = vec3(0.14, 0.30, 0.27);
uniform vec3 ley_color : source_color = vec3(0.32, 0.88, 0.90);
uniform vec2 player_xz = vec2(0.0, 0.0);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float n1 = value_noise(wp * 0.22);
	float n2 = value_noise(wp * 0.65 + vec2(11.3, 4.7));
	float n3 = value_noise(wp * 1.9);

	// Soft cozy mossy flagstones blended organically into meadow
	vec2 warp = wp + vec2(n2 - 0.5, n1 - 0.5) * 0.45;
	vec2 tile_uv = warp * 0.38;
	vec2 tile_id = floor(tile_uv);
	vec2 tile_f = fract(tile_uv);
	float jitter = hash21(tile_id);
	vec2 edge_d = min(tile_f, 1.0 - tile_f);
	float grout = smoothstep(0.02, 0.14, min(edge_d.x, edge_d.y));

	float patch_mask = smoothstep(0.42, 0.72, n1 + n2 * 0.22);
	vec3 meadow = mix(base_grass, moss_color, smoothstep(0.22, 0.80, n2));
	vec3 tile_tint = mix(stone_color * 0.88, stone_color * 1.14, jitter);
	vec3 cobbled = mix(meadow * 0.78, tile_tint, grout);
	vec3 col = mix(meadow, cobbled, patch_mask * 0.58);

	// Fine sparkle pebbles & subtle variation
	col += vec3(0.02, 0.035, 0.04) * (n3 - 0.5);

	// Faint glowing arcane ley-line ring intersections across the world
	vec2 rune_cell = abs(fract(wp * 0.08 + 0.5) - 0.5);
	float grid_line = 1.0 - smoothstep(0.008, 0.026, min(rune_cell.x, rune_cell.y));
	float pulse = 0.55 + 0.45 * sin(TIME * 1.4 + wp.x * 0.25 + wp.y * 0.25);
	float ring_dist = length(wp - player_xz);
	float rune_fade = smoothstep(32.0, 6.0, ring_dist);
	float ley = grid_line * smoothstep(0.58, 0.82, n1) * 0.35 * pulse * rune_fade;

	// Tiny starlight moss speckles
	float speck = smoothstep(0.92, 0.99, value_noise(wp * 2.8 + vec2(3.1, 7.9))) * smoothstep(0.5, 0.8, n2);

	ALBEDO = col * (0.94 + 0.08 * n2);
	ROUGHNESS = mix(0.88, 0.64, patch_mask * grout);
	SPECULAR = 0.25;
	EMISSION = ley_color * (ley + speck * 0.35 * (0.6 + 0.4 * sin(TIME * 2.5 + jitter * 12.0)));
}
