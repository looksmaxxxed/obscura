shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

uniform sampler2D title_mask : filter_linear;
uniform float clock = 0.0;
uniform float settle = 0.0;
uniform float reveal = 0.0;
uniform float roll_front = -4.0;
uniform vec3 clip_origin = vec3(0.0);
uniform vec3 clip_axis = vec3(0.0, 0.0, -1.0);
varying vec3 world_point;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x),
			mix(grain(i + vec2(0.0, 1.0)), grain(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	// Match the native sheet deformation and normals exactly. The native
	// material still draws the actual paper underneath this temporary pass.
	float across = UV.x * 39.0 + sin(UV.y * 13.0) * 0.4;
	float along = UV.y * 28.0;
	VERTEX.z += 0.0006 * sin(across) + 0.0004 * sin(along);
	vec2 slope = vec2(0.0006 * 39.0 / 1.18 * cos(across),
			-(0.0006 * 5.2 * cos(across) * cos(UV.y * 13.0)
			+ 0.0004 * 28.0 * cos(along)) / 1.30);
	NORMAL = normalize(NORMAL + vec3(-slope, 0.0));
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (reveal >= 1.0 || dot(world_point - clip_origin, clip_axis) < roll_front) { discard; }
	vec2 p = UV;
	vec2 drift = vec2(sin(clock * 0.8), cos(clock * 0.61)) * 0.045 * (1.0 - settle);
	vec3 ink = texture(title_mask, p + drift).rgb;
	float letters = ink.r * settle;
	float branches = max(ink.g - ink.r, 0.0);
	float shadow = max(letters, branches * (1.0 - 0.82 * settle));
	float broad = noise(p * 24.0) * 0.65 + noise(p * 83.0) * 0.35;
	vec3 parchment = vec3(0.68, 0.51, 0.30) * (0.76 + 0.21 * broad + 0.03 * noise(p * 510.0));
	float pool = exp(-length((p - vec2(0.36, 0.56)) * vec2(1.0, 0.65)) * 1.5);
	ALBEDO = parchment * (0.65 + 0.55 * pool) * (1.0 - shadow * 0.93);
	ROUGHNESS = 0.96;
	SPECULAR = 0.12 * (1.0 - reveal);
	// At reveal=1 the original graded ink, wave normals and lighting are the
	// only contribution. Removing next_pass afterwards cannot change them.
	ALPHA = 1.0 - reveal;
}
