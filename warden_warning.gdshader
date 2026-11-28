shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 warning_color : source_color = vec4(1.0, 0.35, 0.14, 1.0);
uniform bool sweep = false;
uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float release : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float edge = sweep ? max(abs(point.x), abs(point.y)) : length(point);
	float boundary = smoothstep(0.87, 0.91, edge) * (1.0 - smoothstep(0.96, 1.0, edge));
	float fill = 1.0 - smoothstep(0.91, 1.0, edge);
	float front = mix(0.08, 0.92, charge);
	float wave = 1.0 - smoothstep(0.025, 0.065, abs(edge - front));
	float hatch = step(0.63, fract((point.x + point.y) * 8.0 - charge * 1.45));
	float pulse = release * (1.0 - smoothstep(0.75, 1.0, release));
	ALBEDO = warning_color.rgb * (0.77 + 0.40 * boundary + 0.5 * pulse);
	ALPHA = max(boundary * 0.96, fill * (0.16 + hatch * 0.2 + wave * 0.51 + pulse * 0.34));
}
