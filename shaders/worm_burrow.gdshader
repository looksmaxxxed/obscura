shader_type spatial;
render_mode cull_disabled;

uniform sampler2D illustration : source_color, filter_linear_mipmap_anisotropic;
uniform float burrow : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
uniform float phase = 0.0;

float seam(float x) {
	return sin(x * 17.0 + phase) * 0.018 + sin(x * 43.0) * 0.009;
}

float opening(float x) {
	return (0.105 - abs(x) * 0.065) * smoothstep(0.01, 0.52, burrow);
}

void vertex() {
	vec2 p = (UV - vec2(0.5)) * vec2(1.0, 1.35);
	float lip = 1.0 - smoothstep(0.0, 0.035, abs(abs(p.y - seam(p.x)) - opening(p.x)));
	float swell = (0.5 + 0.5 * sin(p.x * 36.0 + clock * 3.2 + phase));
	VERTEX.y += smoothstep(0.01, 0.52, burrow) * (0.003 + lip * 0.014 + swell * 0.004);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(1.0, 1.35);
	float aperture = opening(p.x);
	float across = abs(p.y - seam(p.x));
	float splinter = sin(p.x * 113.0 + phase) * 0.008 + sin(p.x * 229.0) * 0.004;
	float end = 1.0 - smoothstep(0.34, 0.445, abs(p.x));
	if (burrow <= 0.01 || abs(p.x) > 0.445 || across > (aperture + 0.036 + splinter) * end) {
		discard;
	}
	float inside = 1.0 - smoothstep(aperture - 0.006, aperture + 0.003, across);
	float grain = sin(p.x * 487.0 + p.y * 41.0) * sin(p.x * 71.0 - p.y * 91.0);
	vec3 rim = mix(vec3(0.39, 0.25, 0.12), vec3(0.83, 0.67, 0.43),
			0.65 + grain * 0.20);
	float cut = 1.0 - smoothstep(0.001, 0.005, abs(across - aperture));
	rim = mix(rim, vec3(0.23, 0.15, 0.09), cut * 0.75);
	vec3 paper = mix(rim, vec3(0.22, 0.14, 0.085), inside);
	// Nine interlocking pale rings, with the original plate's cut hatching on their shells.
	for (int i = 0; i < 9; i++) {
		float x = -0.31 + float(i) * 0.071;
		float bend = seam(x) + sin(clock * 3.2 + phase - float(i) * 0.74) * 0.027;
		vec2 local = (p - vec2(x, bend)) / vec2(0.045, 0.070);
		float shell = length(local);
		float body = (1.0 - smoothstep(0.86, 1.0, shell)) * inside;
		vec2 source = (vec2(64.0, 218.0) + vec2(256.0 + p.x * 300.0,
				370.0 + (p.y - bend) * 270.0)) / vec2(640.0, 928.0);
		vec3 engraving = texture(illustration, source).rgb;
		float hatch = 1.0 - smoothstep(0.12, 0.50, dot(engraving, vec3(0.2126, 0.7152, 0.0722)));
		float ridge = 1.0 - smoothstep(0.035, 0.13, abs(local.x + 0.36 + local.y * local.y * 0.22));
		vec3 ivory = mix(vec3(0.48, 0.33, 0.17), vec3(0.90, 0.78, 0.56),
				clamp(1.0 - shell * 0.55 - local.y * 0.18, 0.0, 1.0));
		ivory *= 1.0 - hatch * 0.22 - ridge * 0.52;
		paper = mix(paper, ivory, body);
	}
	// The toothed mouth is sampled from the actual original engraving, not a new symbol.
	vec2 head = (p - vec2(0.29, seam(0.29) + sin(clock * 3.2 + phase - 5.92) * 0.027))
			/ vec2(0.056, 0.078);
	float mouth = (1.0 - smoothstep(0.80, 1.0, length(head))) * inside;
	vec2 mouth_uv = (vec2(64.0, 218.0) + vec2(292.0, 125.0) + head * vec2(54.0, 64.0))
			/ vec2(640.0, 928.0);
	paper = mix(paper, texture(illustration, mouth_uv).rgb, mouth);
	ALBEDO = paper;
	ROUGHNESS = 0.92;
	SPECULAR = 0.10;
}
