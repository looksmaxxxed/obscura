shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D illustration : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D outcome : source_color, filter_linear_mipmap_anisotropic;
uniform float outcome_weight = 0.0;
uniform float dimming = 0.0;
uniform float selection = 0.0;
uniform float attention = 0.0;
uniform float burn = 0.0;
uniform vec4 accent : source_color = vec4(0.7, 0.44, 0.15, 1.0);
uniform sampler2D imprint_mask : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 imprint_rect = vec4(0.0);
uniform float imprint_strength = 0.0;

float ash(vec2 p) {
	return fract(sin(dot(floor(p * 94.0), vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 face = mix(texture(illustration, UV), texture(outcome, UV), outcome_weight);
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float frontier = UV.y + (ash(UV) - 0.5) * 0.085;
	if (burn > 0.001 && frontier < burn * 1.15 - 0.08) {
		discard;
	}
	float charred = burn > 0.001 ? 1.0 - smoothstep(burn * 1.15 - 0.06, burn * 1.15 + 0.06, frontier) : 0.0;
	ALBEDO = mix(face.rgb, vec3(0.025, 0.014, 0.008), charred * 0.94);
	float background = 1.0 - clamp(dimming, 0.0, 1.0) * 0.5;
	ALBEDO *= background;
	float selected_frame = (1.0 - smoothstep(0.008, 0.015, edge)) * selection;
	ALBEDO = mix(ALBEDO, accent.rgb, selected_frame * 0.75);
	ROUGHNESS = 0.93;
	float rim = (1.0 - smoothstep(0.004, 0.022, edge)) * attention;
	EMISSION = accent.rgb * rim * 0.38 * (1.0 - dimming) + vec3(1.0, 0.19, 0.015) * charred * (1.0 - charred) * 4.0;
	EMISSION += accent.rgb * selected_frame * 0.95;
	if (imprint_strength > 0.0) {
		vec2 local = (UV - imprint_rect.xy) / imprint_rect.zw;
		if (local.x >= 0.0 && local.y >= 0.0 && local.x <= 1.0 && local.y <= 1.0) {
			float ink = texture(imprint_mask, local).a;
			float ink_edge = 4.0 * ink * (1.0 - ink);
			ALBEDO = mix(ALBEDO, vec3(0.12, 0.008, 0.005), ink * imprint_strength);
			EMISSION += vec3(0.28, 0.11, 0.035) * ink_edge * imprint_strength * background * 0.2;
		}
	}
}
