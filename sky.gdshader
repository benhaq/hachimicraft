shader_type sky;

uniform bool daylight = true;

float hash_cell(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 fraction = fract(point);
	vec2 weight = fraction * fraction * (3.0 - 2.0 * fraction);
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), weight.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0)), weight.x),
		weight.y
	);
}

float cloud_form(vec2 point) {
	return soft_noise(point) * 0.72 + soft_noise(point * 2.12) * 0.23
		+ soft_noise(point * 4.36) * 0.05;
}

vec3 daylight_sky(vec3 direction) {
	float altitude = direction.y;
	vec3 horizon = vec3(0.62, 0.84, 0.83);
	vec3 zenith = vec3(0.21, 0.54, 0.77);
	vec3 color = mix(horizon, zenith, pow(max(altitude, 0.0), 0.54));
	color = mix(color, vec3(0.57, 0.75, 0.74), smoothstep(0.0, 0.53, -altitude));

	vec3 sun_direction = normalize(vec3(-0.54, 0.60, 0.63));
	float sun_distance = distance(sun_direction, direction);
	color += vec3(0.26, 0.19, 0.09) * exp(-sun_distance * 4.8);
	float sun_disc = 1.0 - smoothstep(0.045, 0.048, sun_distance);
	color = mix(color, vec3(1.0, 0.96, 0.78), sun_disc);

	vec2 sky_plot = direction.xz / max(0.23, abs(altitude)) * vec2(2.55, 3.7);
	float cloud_field = cloud_form(sky_plot + vec2(10.5, 2.8));
	float cloud_bank = smoothstep(0.46, 0.69, cloud_field);
	float high_bank = smoothstep(0.09, 0.30, altitude) * 0.61;
	float low_bank = smoothstep(0.08, 0.38, -altitude) * 0.79;
	vec3 cloud_color = mix(vec3(0.77, 0.90, 0.86), vec3(0.99, 0.96, 0.85), cloud_bank);
	return mix(color, cloud_color, cloud_bank * (high_bank + low_bank));
}

vec3 moonlit_sky(vec3 direction) {
	float altitude = direction.y;
	vec3 horizon = vec3(0.27, 0.27, 0.49);
	vec3 zenith = vec3(0.023, 0.041, 0.12);
	vec3 color = mix(horizon, zenith, pow(clamp(altitude + 0.025, 0.0, 1.0), 0.55));
	color = mix(color, vec3(0.044, 0.066, 0.19), smoothstep(0.0, 0.58, -altitude));

	vec2 field = vec2(atan(direction.x, -direction.z) * 174.0, altitude * 174.0);
	vec2 cell = floor(field);
	float star_seed = hash_cell(cell);
	vec2 star_position = vec2(hash_cell(cell + 13.0), hash_cell(cell + 27.0));
	float star_distance = length(fract(field) - mix(vec2(0.22), vec2(0.78), star_position));
	float star_size = mix(0.095, 0.19, hash_cell(cell + 41.0));
	float star = (1.0 - smoothstep(0.018, star_size, star_distance)) * step(0.983, star_seed);
	color += vec3(0.75, 0.83, 1.0) * star * smoothstep(0.03, 0.28, altitude);

	float cloud_field = cloud_form(direction.xz * 7.0 + vec2(16.0, altitude * 9.0));
	float cloud_band = smoothstep(0.64, 0.86, cloud_field) * (1.0 - smoothstep(0.06, 0.25, abs(altitude)));
	color += vec3(0.15, 0.14, 0.26) * cloud_band;

	vec3 moon_direction = normalize(vec3(0.32, 0.44, -1.0));
	float moon_distance = distance(moon_direction, direction);
	float moon_disc = 1.0 - smoothstep(0.052, 0.054, moon_distance);
	color += vec3(0.47, 0.53, 0.82) * exp(-moon_distance * 12.0) * 0.58;
	float moon_shade = 0.80 + 0.20 * soft_noise(direction.xz * 155.0);
	return mix(color, vec3(0.96, 0.94, 1.0) * moon_shade, moon_disc);
}

void sky() {
	COLOR = daylight ? daylight_sky(EYEDIR) : moonlit_sky(EYEDIR);
}
