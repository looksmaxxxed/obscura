shader_type spatial;
render_mode cull_disabled;

uniform vec4 pigment : source_color = vec4(0.3, 0.28, 0.22, 1.0);
uniform int kind = 0;
uniform int chapter = 1;
uniform float clock = 0.0;
varying vec3 room_point;

float room_hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float room_noise(vec3 p) {
	vec3 a = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(room_hash(a), room_hash(a + vec3(1, 0, 0)), f.x),
			mix(room_hash(a + vec3(0, 1, 0)), room_hash(a + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(room_hash(a + vec3(0, 0, 1)), room_hash(a + vec3(1, 0, 1)), f.x),
			mix(room_hash(a + vec3(0, 1, 1)), room_hash(a + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec3 amber_distance(vec3 p) {
	vec2 offset = vec2(p.x * 0.64, (p.y - 1.48) * 0.85);
	float halo = 1.0 - smoothstep(0.025, 1.40, dot(offset, offset));
	float edge = 1.0 - smoothstep(0.75, 2.95, abs(p.x));
	vec3 dusk = mix(vec3(0.37, 0.105, 0.023), vec3(0.075, 0.043, 0.040),
			smoothstep(0.90, 4.25, p.y));
	vec3 sunset = dusk + vec3(0.46, 0.255, 0.052) * halo;
	vec3 sky = mix(vec3(0.012, 0.021, 0.019), sunset,
			edge * smoothstep(0.16, 1.05, p.y));
	return mix(sky, vec3(0.003, 0.006, 0.008), smoothstep(3.20, 6.80, p.y));
}

void vertex() {
	if (kind == 3) {
		float loose = UV.y * UV.y;
		VERTEX.z += loose * sin(clock * 0.43 + VERTEX.x * 3.7 + VERTEX.y * 1.4) * 0.006;
	}
	if (kind == 10) {
		float seed = VERTEX.x * 17.0 + VERTEX.y * 11.0 + VERTEX.z * 7.0;
		VERTEX += vec3(sin(clock * 0.41 + seed) * 0.038,
			sin(clock * 0.63 + seed * 1.7) * 0.025, cos(clock * 0.37 + seed) * 0.028);
	}
	room_point = VERTEX;
}

void fragment() {
	vec3 p = room_point;
	vec3 color = pigment.rgb;
	ROUGHNESS = 0.88;
	SPECULAR = 0.24;
	// Opaque distance layers: no alpha stacks, depth textures, new lights or
	// full material noise evaluation over the large sky/silhouette pixels.
	if (kind == 7 && chapter == 1) {
		color = amber_distance(p);
		EMISSION = color * 0.78;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else if (kind == 6 && chapter == 1) {
		float near_layer = clamp((p.z + 5.20) / 1.72, 0.0, 1.0);
		vec3 far_forest = mix(vec3(0.32, 0.205, 0.105), vec3(0.155, 0.12, 0.070),
				smoothstep(0.0, 0.62, near_layer));
		color = mix(far_forest, vec3(0.028, 0.073, 0.047),
				smoothstep(0.42, 1.0, near_layer));
		color = mix(color * 0.30, color, smoothstep(0.18, 1.35, p.y));
		EMISSION = color * mix(0.38, 0.055, near_layer);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else if (kind == 4 && chapter == 1) {
		// Broad warm material return, not per-pixel bark noise or another light.
		float low_return = 1.0 - smoothstep(0.45, 2.65, p.y);
		color *= mix(vec3(0.80, 0.84, 0.75), vec3(1.12, 0.97, 0.76), low_return);
		EMISSION = color * (0.06 + low_return * 0.10);
		ROUGHNESS = 0.95;
		SPECULAR = 0.12;
	} else if (kind == 2 && chapter == 1) {
		color *= mix(vec3(0.64, 0.86, 0.68), vec3(1.10, 1.08, 0.72),
				smoothstep(1.10, 3.60, p.y));
		EMISSION = color * 0.065;
		ROUGHNESS = 0.98;
		SPECULAR = 0.06;
	} else if (kind == 5 && chapter == 1) {
		color *= vec3(1.0, 0.92, 0.72);
		EMISSION = color * 0.07;
		ROUGHNESS = 0.92;
		SPECULAR = 0.12;
	} else if (kind == 9 && chapter == 1) {
		color *= vec3(1.18, 0.97, 0.70);
		EMISSION = color * 0.12;
		ROUGHNESS = 0.86;
		SPECULAR = 0.18;
	} else if (kind == 10 && chapter == 1) {
		float pulse = 0.65 + 0.35 * sin(clock * 1.3 + p.x * 23.0 + p.y * 13.0);
		color = vec3(1.0, 0.62, 0.12);
		EMISSION = vec3(1.8, 0.85, 0.16) * (1.2 + pulse * 1.6);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else if (kind == 7) {
		float flicker = 0.88 + 0.08 * sin(clock * 4.1 + p.x * 17.0)
				+ 0.04 * sin(clock * 6.7 + p.z * 13.0);
		EMISSION = pigment.rgb * 1.8 * flicker;
		ROUGHNESS = 1.0;
	} else {
		float broad = room_noise(p * 4.3);
		float footprint = max(length(dFdx(p)), length(dFdy(p)));
		float grain = room_hash(floor(p * 160.0));
		grain = mix(grain, 0.5, smoothstep(0.003, 0.012, footprint));
		color *= 0.85 + broad * 0.24 + grain * 0.08;
		if (kind == 0) {
			color *= 1.0 - smoothstep(0.70, 0.91, broad) * 0.17;
			if (chapter == 2) {
				METALLIC = 0.52;
				ROUGHNESS = 0.58;
				color = mix(color, pigment.rgb * vec3(0.60, 0.75, 0.79), broad * 0.24);
			}
		} else if (kind == 1) {
			METALLIC = 0.76;
			ROUGHNESS = 0.39 + broad * 0.20;
			if (chapter == 3) {
				color *= 1.04;
				ROUGHNESS = 0.33 + broad * 0.12;
				// Material response only: the broken halo adds no light/shadow pass.
				EMISSION = color * (p.z < -2.95 ? 0.065 : 0.012);
			} else {
				color = mix(color, pigment.rgb * vec3(0.52, 0.66, 0.64), broad * 0.29);
			}
		} else if (kind == 2 || kind == 8) {
			color *= 0.80 + grain * 0.24;
			ROUGHNESS = 0.98;
		} else if (kind == 3) {
			float crest = 0.5 + 0.5 * cos(UV.x * 37.6991118);
			float weave = sin(p.x * 1350.0) * sin(p.y * 1540.0)
					* (1.0 - smoothstep(0.001, 0.004, footprint));
			color *= mix(0.52, 1.26, crest) * (0.95 + weave * 0.035);
			ROUGHNESS = 0.91;
			SPECULAR = 0.16;
			RIM = 0.12;
			RIM_TINT = 0.8;
			EMISSION = color * 0.015;
		} else if (kind == 4) {
			if (chapter == 2) {
				// Recess backs and socket cups reuse the iron batch without
				// a separate dark material/pass or shiny highlights in the holes.
				METALLIC = p.z < -3.0 ? 0.68 : 0.12;
				ROUGHNESS = p.z < -3.0 ? 0.64 : 0.96;
				color *= 0.83 + grain * 0.12;
				color *= p.z < -3.0 ? 1.0 : 0.40;
			} else {
				float furrow = smoothstep(0.64, 0.95, sin(p.x * 32.0 + p.z * 28.0 + broad * 6.0));
				color *= 1.0 - furrow * 0.24;
				ROUGHNESS = 0.91;
			}
		} else if (kind == 5) {
			color *= 0.94 + grain * 0.08;
			ROUGHNESS = chapter == 3 ? 0.82 : 0.91;
		} else if (kind == 6) {
			color *= 0.72 + broad * 0.20;
			ROUGHNESS = 1.0;
		}
	}
	ALBEDO = color;
}
