shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.35, 0.30, 0.24, 1.0);
uniform int material_kind = 0;
varying vec3 sculpt_point;

void vertex() {
	sculpt_point = VERTEX;
}

float grain_hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float grain_noise(vec3 p) {
	vec3 a = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(grain_hash(a), grain_hash(a + vec3(1, 0, 0)), f.x),
			mix(grain_hash(a + vec3(0, 1, 0)), grain_hash(a + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(grain_hash(a + vec3(0, 0, 1)), grain_hash(a + vec3(1, 0, 1)), f.x),
			mix(grain_hash(a + vec3(0, 1, 1)), grain_hash(a + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 p = sculpt_point;
	float broad = grain_noise(p * 23.0);
	float grain = grain_noise(p * 270.0);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float fine = 1.0 - smoothstep(0.0007, 0.0025, footprint);
	vec3 pigment = base_color.rgb;
	float height = 0.0;
	ROUGHNESS = 0.88;
	SPECULAR = 0.24;
	if (material_kind == 0 || material_kind == 1 || material_kind == 15) {
		float warp = sin(p.y * 2300.0 + grain * 2.0);
		float weft = sin((p.x + p.z * 0.35) * 2050.0);
		float weave = warp * weft * fine;
		float worn = smoothstep(0.47, 0.80, grain_noise(p * 75.0));
		pigment *= 0.83 + broad * 0.27 + worn * 0.10 + weave * 0.055;
		if (material_kind == 0) {
			pigment = mix(pigment, pigment * vec3(0.66, 0.76, 0.63), smoothstep(0.55, 0.9, broad) * 0.4);
			height = weave * 0.000065 + grain * 0.00008;
			ROUGHNESS = 0.93;
		} else {
			float scar = pow(abs(sin(p.x * 91.0 + p.y * 44.0 + broad * 7.0)), 30.0);
			pigment *= 1.0 - scar * 0.22;
			height = grain * 0.00009 - scar * 0.00016;
			ROUGHNESS = 0.73 + broad * 0.16;
			if (material_kind == 15) {
				float grime = smoothstep(0.42, 0.77, grain_noise(p * 31.0));
				pigment *= 1.0 - grime * 0.28;
				ROUGHNESS = mix(0.78, 0.55, smoothstep(0.68, 0.88, broad));
			}
		}
	} else if (material_kind == 2 || material_kind == 3 || material_kind == 10) {
		float fissure = 1.0 - smoothstep(0.025, 0.085,
				abs(sin(p.x * 63.0 + p.y * 37.0 + grain_noise(p * 51.0) * 5.5)));
		pigment *= 0.91 + broad * 0.16 + grain * 0.055;
		if (material_kind == 3) {
			pigment = mix(pigment, vec3(0.11, 0.16, 0.12), smoothstep(0.66, 0.87, broad) * 0.38);
			pigment *= 1.0 - fissure * 0.26;
			height = grain * 0.00010 - fissure * 0.00016;
			ROUGHNESS = 0.79 + grain * 0.10;
		} else {
			pigment = mix(pigment, pigment * vec3(0.83, 0.79, 0.75), broad * 0.20);
			height = (grain - 0.5) * 0.000055;
			ROUGHNESS = 0.84 + grain * 0.08;
		}
	} else if (material_kind == 5 || material_kind == 6 || material_kind == 12) {
		METALLIC = material_kind == 12 ? 0.35 : 0.72;
		float oxide = smoothstep(0.53, 0.80, broad);
		pigment = mix(pigment, material_kind == 6 ? vec3(0.055, 0.045, 0.032) : vec3(0.035, 0.105, 0.078),
				oxide * (material_kind == 12 ? 0.75 : 0.42));
		pigment *= 0.92 + grain * 0.14;
		ROUGHNESS = 0.48 + oxide * 0.35;
		height = grain * 0.00006;
	} else if (material_kind == 8 || material_kind == 9 || material_kind == 11 || material_kind == 14) {
		ROUGHNESS = material_kind == 9 ? 0.12 : 0.25;
		SPECULAR = 0.48;
		pigment *= 0.96 + broad * 0.08;
	} else if (material_kind == 7) {
		pigment *= 0.91 + grain * 0.13;
		height = grain * 0.00004;
	} else if (material_kind == 13) {
		pigment *= 0.82 + grain * 0.22;
		ROUGHNESS = 0.59;
	} else if (material_kind == 16) {
		float tuft = grain_noise(p * vec3(190.0, 55.0, 190.0));
		pigment = mix(pigment * vec3(0.55, 0.67, 0.48), pigment * 1.23, tuft);
		height = tuft * 0.00028;
		ROUGHNESS = 0.98;
		SPECULAR = 0.12;
	} else if (material_kind == 17 || material_kind == 18) {
		float ridge = abs(sin(p.y * 143.0 + grain_noise(p * 34.0) * 5.0));
		pigment *= 0.76 + broad * 0.27 + ridge * 0.12;
		height = ridge * 0.00020 + grain * 0.00007;
		ROUGHNESS = material_kind == 18 ? 0.86 : 0.94;
	} else if (material_kind == 19) {
		pigment *= 0.72 + broad * 0.37 + grain * 0.08;
		ROUGHNESS = 0.29;
		SPECULAR = 0.43;
	}
	ALBEDO = pigment;
	vec3 n = normalize(NORMAL);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float determinant = dot(dx, r1);
	vec3 relief = sign(determinant) * (dFdx(height) * r1 + dFdy(height) * r2)
			/ max(abs(determinant), 0.000000000001);
	NORMAL = normalize(n - clamp(relief, vec3(-0.15), vec3(0.15)));
}
