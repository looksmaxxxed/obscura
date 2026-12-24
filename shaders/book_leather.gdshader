shader_type spatial;
varying vec3 leather_point;
varying vec3 leather_normal;
uniform int chapter = 3;

void vertex() {
	leather_point = VERTEX;
	leather_normal = NORMAL;
}

float hide_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)),
			dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7)),
			dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7)),
			dot(cell + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

float frame_groove(vec2 p, vec2 extent) {
	float border = max(abs(p.x) - extent.x, abs(p.y) - extent.y);
	return 1.0 - smoothstep(0.00025, 0.00085, abs(border));
}

float twig_segment(vec2 p, vec2 a, vec2 b) {
	vec2 direction = b - a;
	return length(p - a - direction * clamp(dot(p - a, direction) / dot(direction, direction), 0.0, 1.0));
}

void fragment() {
	// Baked cover coordinates, not UVs: both boards keep their tooling after _bake.
	vec2 p = vec2(abs(leather_point.x) - 0.094, leather_point.y);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float fine = 1.0 - smoothstep(0.00025, 0.0013, footprint);
	float grain = mix(0.5, hide_noise(p * 2700.0), fine);
	float hide = hide_noise(p * 490.0);
	float crease = pow(abs(sin(p.x * 183.0 + sin(p.y * 97.0) * 1.4)), 19.0);
	float face = smoothstep(0.65, 0.95, abs(leather_normal.z));
	float edging = max(frame_groove(p, vec2(0.080, 0.109)), frame_groove(p, vec2(0.074, 0.103)));
	float oval = abs(length((p - vec2(0.0, 0.008)) / vec2(0.056, 0.074)) - 1.0) * 0.056;
	float halo = 1.0 - smoothstep(0.0003, 0.0009, oval);
	float diamond = abs(abs(p.x) * 0.60 + abs(p.y) - 0.099);
	float stamp = (1.0 - smoothstep(0.00025, 0.0008, diamond))
			* (1.0 - smoothstep(0.067, 0.073, abs(p.x)));
	float tooling = max(edging, max(halo, stamp)) * face;
	if (chapter == 1) {
		vec2 branch = vec2(abs(p.x), abs(p.y));
		float stem = twig_segment(branch, vec2(0.004, 0.094), vec2(0.070, 0.098));
		for (int tine = 0; tine < 4; tine++) {
			float x = 0.015 + float(tine) * 0.015;
			vec2 root = vec2(x, 0.094 + (x - 0.004) * 0.0606);
			stem = min(stem, twig_segment(branch, root, root + vec2(-0.004, 0.008)));
			stem = min(stem, twig_segment(branch, root + vec2(-0.002, 0.005),
					root + vec2(0.005, 0.008)));
		}
		float twigs = 1.0 - smoothstep(0.0004, 0.0011, stem);
		tooling = max(edging, twigs) * face;
	} else if (chapter == 2) {
		float bands = 1.0 - smoothstep(0.0006, 0.0016, abs(abs(p.x) - 0.064));
		float joints = 1.0 - smoothstep(0.0004, 0.0010,
				abs(mod(p.y + 0.018, 0.036) - 0.018));
		tooling = max(edging, bands * (0.50 + joints * 0.50)) * face;
	} else {
		float stem = abs(abs(p.x) - 0.066 - sin(p.y * 150.0) * 0.002);
		float vine = 1.0 - smoothstep(0.0004, 0.0011, stem);
		tooling = max(tooling, vine * face);
	}
	float worn = hide_noise(p * 370.0 + vec2(12.0, 7.0));
	float gilt = tooling * (0.22 + 0.78 * smoothstep(0.22, 0.67, worn));
	float edge = max(smoothstep(0.104, 0.123, abs(p.y)), smoothstep(0.076, 0.094, abs(p.x)));
	vec3 hide_color = mix(vec3(0.039, 0.022, 0.015), vec3(0.116, 0.068, 0.036), edge * (0.35 + hide * 0.65));
	vec3 metal_color = vec3(0.31, 0.19, 0.074);
	if (chapter == 1) {
		float wet_grain = sin(p.y * 490.0 + hide_noise(p * 110.0) * 8.0) * 0.5 + 0.5;
		hide_color = mix(vec3(0.018, 0.029, 0.023), vec3(0.068, 0.053, 0.030),
				wet_grain * 0.5 + hide * 0.5);
		metal_color = mix(vec3(0.30, 0.15, 0.068), vec3(0.050, 0.19, 0.13), worn);
	} else if (chapter == 2) {
		hide_color = mix(vec3(0.035, 0.039, 0.033), vec3(0.10, 0.105, 0.090), hide);
		hide_color *= 0.85 + hide_noise(p * vec2(180.0, 1300.0)) * 0.22;
		metal_color = vec3(0.31, 0.29, 0.23);
	} else {
		hide_color = mix(vec3(0.012, 0.008, 0.011), vec3(0.075, 0.013, 0.016), edge * 0.6);
	}
	hide_color *= 0.84 + grain * 0.20 + hide * 0.11 - crease * 0.16;
	ALBEDO = mix(hide_color * (1.0 - tooling * 0.28), metal_color, gilt);
	METALLIC = gilt * 0.72;
	ROUGHNESS = clamp(0.84 + grain * 0.07 - gilt * 0.34, 0.46, 0.96);
	if (chapter == 1) {
		ROUGHNESS = mix(0.60, 0.82, hide);
	} else if (chapter == 3) {
		ROUGHNESS = mix(0.31, 0.55, hide) - gilt * 0.10;
	}
	SPECULAR = mix(0.20, 0.40, gilt);
	// Surface-gradient bump works without tangents/UVs on the joined procedural mesh.
	float height = (grain - 0.5) * 0.000018 - crease * 0.000025 - tooling * 0.00012;
	vec3 n = normalize(NORMAL);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float area_det = dot(dx, r1);
	vec3 gradient = sign(area_det) * (dFdx(height) * r1 + dFdy(height) * r2)
			/ max(abs(area_det), 0.000000000001);
	NORMAL = normalize(n - gradient);
}
