shader_type spatial;
varying vec3 leather_point;
varying vec3 leather_normal;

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
	float worn = hide_noise(p * 370.0 + vec2(12.0, 7.0));
	float gilt = tooling * (0.22 + 0.78 * smoothstep(0.22, 0.67, worn));
	float edge = max(smoothstep(0.104, 0.123, abs(p.y)), smoothstep(0.076, 0.094, abs(p.x)));
	vec3 hide_color = mix(vec3(0.039, 0.022, 0.015), vec3(0.116, 0.068, 0.036), edge * (0.35 + hide * 0.65));
	hide_color *= 0.84 + grain * 0.20 + hide * 0.11 - crease * 0.16;
	ALBEDO = mix(hide_color * (1.0 - tooling * 0.28), vec3(0.31, 0.19, 0.074), gilt);
	METALLIC = gilt * 0.72;
	ROUGHNESS = clamp(0.84 + grain * 0.07 - gilt * 0.34, 0.46, 0.96);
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
