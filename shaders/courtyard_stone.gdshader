shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 sandstone_light : source_color = vec3(0.69, 0.61, 0.48);
uniform vec3 sandstone_warm : source_color = vec3(0.61, 0.53, 0.41);
uniform vec3 grout_ink : source_color = vec3(0.43, 0.37, 0.29);
uniform vec3 mosaic_ochre : source_color = vec3(0.68, 0.48, 0.18);
uniform vec3 mosaic_terracotta : source_color = vec3(0.65, 0.26, 0.18);
uniform vec3 outer_sage : source_color = vec3(0.32, 0.44, 0.28);
uniform float arena_radius = 23.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float r = length(wp);
	float ang = atan(wp.y, wp.x);

	// Radial & concentric courtyard masonry blocks inside the circular arena
	float radial_band = floor(r / 2.2);
	float seg_count = max(8.0, floor(radial_band * 6.0));
	float seg_id = floor((ang + PI) / TAU * seg_count + mod(radial_band, 2.0) * 0.5);
	float tile_hash = hash21(vec2(radial_band, seg_id));

	float r_fract = fract(r / 2.2);
	float a_fract = fract((ang + PI) / TAU * seg_count + mod(radial_band, 2.0) * 0.5);
	float seam_r = smoothstep(0.025, 0.065, min(r_fract, 1.0 - r_fract));
	float arc_len = max(r * TAU / seg_count, 0.5);
	float seam_a = smoothstep(0.04 / arc_len, 0.11 / arc_len, min(a_fract, 1.0 - a_fract));
	float seam = min(seam_r, seam_a);

	vec3 stone = mix(sandstone_warm, sandstone_light, 0.25 + 0.75 * tile_hash);
	stone = mix(grout_ink, stone, seam);

	// Center Sun-Dial inlay rings (r = 3.2m, 8.8m, 15.4m) for instant spatial orientation
	float ring1 = 1.0 - smoothstep(0.10, 0.18, abs(r - 3.2));
	float ring2 = 1.0 - smoothstep(0.12, 0.20, abs(r - 11.0));
	float ring3 = 1.0 - smoothstep(0.16, 0.26, abs(r - (arena_radius - 0.55)));
	float compass_spoke = (1.0 - smoothstep(0.08, 0.16, abs(sin(ang * 4.0)) * r)) * step(r, 11.0) * step(3.2, r);

	stone = mix(stone, mosaic_ochre, clamp(ring1 + ring2 * 0.7 + compass_spoke * 0.55, 0.0, 1.0) * 0.65);
	stone = mix(stone, mosaic_terracotta, ring3 * 0.75);

	// Outside arena_radius: calm sunlit sage-grass terrace
	float inside = 1.0 - smoothstep(arena_radius - 0.15, arena_radius + 0.25, r);
	float grass_var = hash21(floor(wp * 0.8));
	vec3 grass = mix(outer_sage * 0.92, outer_sage * 1.08, grass_var);

	ALBEDO = mix(grass, stone, inside);
	ROUGHNESS = mix(0.90, 0.78, inside);
	SPECULAR = 0.12;
}
