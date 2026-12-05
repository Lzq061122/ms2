shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D optical_feed : source_color, filter_linear, repeat_disable;

void fragment() {
	ALBEDO = texture(optical_feed, SCREEN_UV).rgb;
}
