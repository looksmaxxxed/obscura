shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	float distance_from_base = length((UV - vec2(0.5)) * 0.11);
	ALBEDO = vec3(0.0);
	ALPHA = 0.45 * (1.0 - smoothstep(0.018, 0.055, distance_from_base));
}
