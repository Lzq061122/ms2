shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D optical_feed : source_color, filter_linear, repeat_disable;
uniform bool panorama_active = false;
uniform mat3 sensor_in_cabin;
uniform float tan_half_fov = 1.0;
uniform float source_aspect = 1.777778;
varying vec3 panel_ray;

void vertex() {
	panel_ray = VERTEX;
}

void fragment() {
	vec2 pixel = SCREEN_UV;
	bool signal_valid = true;
	if (panorama_active) {
		vec3 ray = transpose(sensor_in_cabin) * normalize(panel_ray);
		vec2 plane = ray.xy / (max(-ray.z, 0.0001) * tan_half_fov);
		pixel = vec2(0.5 + 0.5 * plane.x / source_aspect, 0.5 - 0.5 * plane.y);
		signal_valid = ray.z < 0.0 && all(greaterThanEqual(pixel, vec2(0.0))) && all(lessThanEqual(pixel, vec2(1.0)));
	}
	ALBEDO = signal_valid ? texture(optical_feed, pixel).rgb : vec3(0.013, 0.021, 0.028);
}
