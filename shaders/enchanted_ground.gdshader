shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 meadow_dark : source_color = vec3(0.09, 0.24, 0.23);
uniform vec3 meadow_bright : source_color = vec3(0.15, 0.36, 0.29);
uniform vec3 stone_dark : source_color = vec3(0.24, 0.28, 0.36);
uniform vec3 stone_light : source_color = vec3(0.36, 0.40, 0.48);
uniform vec3 gold_seam : source_color = vec3(0.95, 0.78, 0.36);
uniform vec3 ley_color : source_color = vec3(0.36, 0.94, 0.95);
uniform vec2 player_xz = vec2(0.0, 0.0);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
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
	float n1 = value_noise(wp * 0.16);
	float n2 = value_noise(wp * 0.52 + vec2(11.3, 4.7));
	float n3 = value_noise(wp * 1.65 + vec2(-3.2, 8.1));
	float n4 = value_noise(wp * 3.8);

	// Lush storybook meadow base with dappled moonlight variation
	vec3 grass = mix(meadow_dark, meadow_bright, smoothstep(0.18, 0.85, n2 * 0.7 + n3 * 0.3));
	// Tiny wildflowers & clover sparkles
	float flower_seed = hash21(floor(wp * 2.1));
	float flower_cell = length(fract(wp * 2.1) - 0.5);
	float flower_mask = step(0.92, flower_seed) * smoothstep(0.18, 0.06, flower_cell);
	vec3 flower_col = mix(vec3(0.45, 0.95, 0.92), vec3(1.0, 0.86, 0.45), fract(flower_seed * 17.3));
	grass = mix(grass, flower_col, flower_mask * 0.55);

	// Curved ancient flagstone courtyard paths winding through the forest
	vec2 warp = wp + vec2(n2 - 0.5, n1 - 0.5) * 0.65;
	vec2 cell_uv = warp * 0.44;
	vec2 cid = floor(cell_uv);
	vec2 cf = fract(cell_uv) - 0.5;
	float j = hash21(cid);
	float stone_d = max(abs(cf.x), abs(cf.y)) + length(cf) * 0.28;
	float stone_mask = smoothstep(0.62, 0.48, stone_d);
	vec3 stone_col = mix(stone_dark, stone_light, j) * (0.90 + 0.18 * n3);

	// Blend winding stone plazas softly into meadow
	float path_mask = smoothstep(0.44, 0.66, n1 + 0.12 * sin(wp.x * 0.14) * cos(wp.y * 0.14));
	vec3 col = mix(grass, mix(grass * 0.72, stone_col, stone_mask), path_mask * 0.78);

	// Subtle sunlit sparkle grain
	col += vec3(0.025, 0.038, 0.035) * (n4 - 0.5);

	// Soft glowing arcane ring around plaza centers & Leo
	float dist_p = length(wp - player_xz);
	float rune_fade = smoothstep(30.0, 4.0, dist_p);
	vec2 rcell = fract(wp * 0.065) - 0.5;
	float rd = length(rcell);
	float rune_ring = smoothstep(0.022, 0.007, abs(rd - 0.34)) * smoothstep(0.45, 0.78, n1);
	float pulse = 0.6 + 0.4 * sin(TIME * 1.6 + wp.x * 0.18 - wp.y * 0.22);

	// Gentle glowing dust near flowers and ley-lines
	vec3 em = ley_color * rune_ring * 0.45 * pulse * rune_fade;
	em += flower_col * flower_mask * 0.42 * (0.65 + 0.35 * sin(TIME * 2.8 + j * 12.0));
	em += gold_seam * smoothstep(0.56, 0.50, stone_d) * smoothstep(0.46, 0.50, stone_d) * path_mask * 0.22 * rune_fade;

	ALBEDO = col;
	ROUGHNESS = mix(0.86, 0.52, path_mask * stone_mask);
	SPECULAR = 0.32;
	EMISSION = em;
}
