shader_type canvas_item;

uniform float contrast = 1.25;
uniform float brightness = 0.0;

void fragment() {
	vec3 adjusted = (COLOR.rgb - vec3(0.5)) * contrast + vec3(0.5 + brightness);
	COLOR.rgb = clamp(adjusted, vec3(0.0), vec3(1.0));
}
