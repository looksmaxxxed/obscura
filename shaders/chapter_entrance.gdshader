shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform int chapter = 2;
uniform sampler2D title_mask : filter_linear;
uniform float clock = 0.0;
uniform float settle = 0.0;
uniform float inscription = 1.0;
uniform float departure = 0.0;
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
	if (chapter == 3) {
		float pin = smoothstep(0.0, 0.12, UV.y);
		float q = clamp(UV.y / 0.12, 0.0, 1.0);
		float pin_slope = 6.0 * q * (1.0 - q) / 0.12;
		float drape = sin(UV.x * 47.0) * 0.045 + sin(UV.x * 19.0 + 0.7) * 0.025;
		float phase = clock * 0.6 + UV.y * 6.0;
		float sway = sin(phase) * 0.008 * UV.y;
		VERTEX.z += (drape + sway) * pin;
		// Irregular, frayed lower hem, not a rectangular title card.
		VERTEX.y += pow(UV.y, 12.0) * (0.035 * sin(UV.x * 71.0) + 0.02 * sin(UV.x * 139.0));
		float slope = (2.115 * cos(UV.x * 47.0) + 0.475 * cos(UV.x * 19.0 + 0.7)) / 2.64;
		float vertical_slope = (drape + sway) * pin_slope
				+ (sin(phase) + 6.0 * UV.y * cos(phase)) * 0.008 * pin;
		NORMAL = normalize(vec3(-slope * pin, vertical_slope / 2.35, 1.0));
	}
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// World-anchored fine grain removes the entire vision, including its
	// footing, without moving solid geometry into the eye or through the table.
	float dust = noise(world_point.xy * 86.0 + world_point.z * vec2(23.0, 41.0));
	if (departure > 0.0 && dust < departure) { discard; }
	vec2 p = UV;
	float fine = noise(p * 510.0);
	float broad = noise(p * 24.0) * 0.65 + noise(p * 83.0) * 0.35;
	vec2 mask_uv = p;
	if (chapter == 2) {
		float carved = inscription * COLOR.r;
		float letters = texture(title_mask, mask_uv).r * carved;
		float bevel_x = texture(title_mask, mask_uv + vec2(0.0015, 0.0)).r * carved - letters;
		float bevel_y = texture(title_mask, mask_uv + vec2(0.0, 0.002)).r * carved - letters;
		float pits = smoothstep(0.81, 0.98, fine);
		float crack = 1.0 - smoothstep(0.001, 0.003,
				abs(p.x - 0.12 - 0.045 * sin(p.y * 22.0) - 0.016 * sin(p.y * 63.0)));
		vec3 limestone = mix(vec3(0.15, 0.17, 0.18), vec3(0.43, 0.42, 0.37), broad);
		ALBEDO = limestone * (1.0 - 0.84 * letters) * (1.0 - 0.45 * pits - 0.55 * crack);
		ALBEDO += vec3(max(0.0, bevel_y - bevel_x) * 0.46);
		NORMAL_MAP = normalize(vec3(-bevel_x * 9.0, bevel_y * 9.0, 1.0)) * 0.5 + 0.5;
		NORMAL_MAP_DEPTH = 0.75;
		ROUGHNESS = 0.92;
		SPECULAR = 0.2;
	} else {
		// Put the complete inscription above the host's head, on woven cloth.
		mask_uv.y = p.y * 2.0;
		float letters = texture(title_mask, clamp(mask_uv, vec2(0.0), vec2(1.0))).r;
		letters *= 1.0 - step(0.5, p.y);
		float weave = sin(p.x * 1800.0) * sin(p.y * 1400.0)
				* (1.0 - smoothstep(0.6, 1.2, fwidth(p.x) * 1800.0));
		vec3 burgundy = vec3(0.22, 0.013, 0.027) * (0.65 + 0.45 * broad + 0.045 * weave);
		float worn = 0.78 + 0.22 * fine;
		ALBEDO = mix(burgundy, vec3(0.72, 0.49, 0.25) * worn, letters * settle);
		ROUGHNESS = 0.88;
		SPECULAR = 0.24;
	}
	// A chalky, granular edge precedes the small real dust particles.
	float crumbling = (1.0 - smoothstep(departure, departure + 0.06, dust)) * step(0.001, departure);
	ALBEDO = mix(ALBEDO, vec3(0.43, 0.39, 0.30), crumbling * 0.35);
}
