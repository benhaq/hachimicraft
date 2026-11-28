shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

void fragment() {
	float distance_to_center = abs(UV.x - 0.5);
	float strength = smoothstep(0.0, 0.33, UV.y);
	float halo = (1.0 - smoothstep(0.0, 0.46, distance_to_center)) * 0.34;
	float edge = 1.0 - smoothstep(0.13, 0.24, distance_to_center);
	float core = 1.0 - smoothstep(0.045, 0.12, distance_to_center);
	vec3 rose = vec3(0.64, 0.22, 0.37);
	vec3 gold = vec3(1.0, 0.79, 0.44);
	ALBEDO = mix(rose, gold, core);
	ALPHA = strength * max(halo, max(edge * 0.63, core * 0.84));
}
