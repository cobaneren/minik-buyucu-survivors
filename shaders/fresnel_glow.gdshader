shader_type spatial;
render_mode blend_mix, cull_back;

uniform vec4 base_color : source_color = vec4(0.18, 0.55, 0.95, 1.0);
uniform vec4 rim_color : source_color = vec4(0.55, 0.95, 1.0, 1.0);
uniform float rim_power = 2.6;
uniform float rim_strength = 1.9;
uniform float pulse_speed = 2.0;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float pulse = 0.78 + 0.22 * sin(TIME * pulse_speed);
	ALBEDO = base_color.rgb;
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
	EMISSION = mix(base_color.rgb * 0.35, rim_color.rgb * rim_strength, fresnel) * pulse;
}
