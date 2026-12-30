shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform vec4 ring_color : source_color = vec4(0.39, 0.87, 0.87, 0.85);
uniform vec4 accent_color : source_color = vec4(1.0, 0.82, 0.40, 0.85);
uniform float spin_speed = 0.8;
uniform float energy = 1.6;
uniform float segments = 8.0;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float a = atan(uv.y, uv.x);

	float rot1 = a + TIME * spin_speed;
	float rot2 = a - TIME * spin_speed * 0.65;

	float outer_ring = smoothstep(0.035, 0.012, abs(r - 0.88));
	float inner_ring = smoothstep(0.028, 0.008, abs(r - 0.62));
	float core_ring = smoothstep(0.025, 0.008, abs(r - 0.28));

	// Rotating star polygon notches
	float star_wave = abs(sin(rot1 * (segments * 0.5)));
	float dashes = smoothstep(0.35, 0.55, sin(rot2 * segments * 2.0));
	float outer_dashes = smoothstep(0.03, 0.008, abs(r - 0.75)) * dashes;
	float star_pts = smoothstep(0.032, 0.009, abs(r - (0.45 + 0.14 * star_wave)));

	float mask = clamp(outer_ring + inner_ring * 0.85 + core_ring * 0.65 + outer_dashes * 0.8 + star_pts * 0.9, 0.0, 1.0);
	float soft_fill = smoothstep(0.95, 0.0, r) * 0.12;
	float cutoff = smoothstep(1.0, 0.92, r);

	vec3 col = mix(ring_color.rgb, accent_color.rgb, clamp(star_pts + inner_ring * 0.4, 0.0, 1.0));
	ALBEDO = col * energy;
	ALPHA = (mask * 0.82 + soft_fill) * cutoff * ring_color.a;
}
