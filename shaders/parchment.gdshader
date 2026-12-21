shader_type spatial;
render_mode cull_disabled;

uniform sampler2D illustration : source_color, filter_linear_mipmap_anisotropic;
uniform float attention : hint_range(0.0, 1.0) = 0.0;
uniform vec4 mark_color : source_color = vec4(0.65, 0.31, 0.07, 1.0);
uniform sampler2D health_plate : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D attack_plate : source_color, filter_linear_mipmap_anisotropic;
uniform bool replace_health = false;
uniform bool replace_attack = false;
uniform float wounded : hint_range(0.0, 1.0) = 0.0;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float readiness : hint_range(0.0, 1.0) = 1.0;
uniform float life_clock = 0.0;
uniform float life_phase = 0.0;
uniform int life_kind = 0;
uniform float action : hint_range(0.0, 1.0) = 0.0;
uniform float healing : hint_range(0.0, 1.0) = 0.0;
uniform float feeding : hint_range(0.0, 1.0) = 0.0;
uniform float ritual : hint_range(0.0, 1.0) = 0.0;
uniform float chalice : hint_range(0.0, 1.0) = 1.0;
uniform float cocoon : hint_range(0.0, 1.0) = 0.0;
uniform float attack_shift = 0.0;
uniform float death_ink = 0.0;
uniform float death_cut = 0.0;
uniform float death_flow = 0.0;
uniform float death_erosion = 0.0;
uniform float death_seed = 0.0;
uniform bool offering = false;
uniform float burrow : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	if (life_kind == 5 && burrow > 0.0) {
		float curl = sin(burrow * PI) * 0.028;
		float fold = abs(UV.y - 0.5) * 2.0;
		float squeeze = mix(1.0, 0.22, burrow);
		VERTEX.y += sin(fold * PI) * curl + burrow * 0.004;
		VERTEX.x *= mix(1.0, 0.82, burrow);
		NORMAL = normalize(vec3(0.0, 1.0,
				-cos(fold * PI) * sign(VERTEX.z) * curl * PI / (0.145 * squeeze)));
		VERTEX.z *= squeeze;
	}
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(91.7, 217.1))) * 43758.5453);
}

float paper_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = fract(p);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), blend.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), blend.x), blend.y);
}

float erosion_limit(vec2 uv) {
	float grain = paper_noise(uv * vec2(4.0, 6.0) + vec2(death_seed));
	float fiber = paper_noise(uv * vec2(15.0, 21.0) + vec2(death_seed));
	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)) * 2.0;
	float limit = 0.025 + edge * 0.78 + grain * 0.15 + fiber * 0.035;
	for (int i = 0; i < 6; i++) {
		vec2 key = vec2(float(i) * 7.13 + death_seed, float(i) * 3.71);
		vec2 center = vec2(0.14 + hash(key) * 0.72, 0.14 + hash(key + vec2(4.0, 9.0)) * 0.72);
		float distance = length((uv - center) * vec2(1.0, 1.45));
		float hole = 0.26 + hash(key + vec2(8.0, 2.0)) * 0.16 + distance * 2.8 + fiber * 0.045;
		limit = min(limit, hole);
	}
	return clamp(limit, 0.025, 0.98);
}

float ellipse(vec2 point, vec2 center, vec2 radius) {
	return 1.0 - smoothstep(0.84, 1.0, length((point - center) / radius));
}

vec3 living_plate(vec2 uv) {
	vec2 pixel = uv * vec2(640.0, 928.0);
	float time = life_clock + life_phase;
	float body = smoothstep(218.0, 238.0, pixel.y) * (1.0 - smoothstep(706.0, 730.0, pixel.y));
	body *= smoothstep(64.0, 84.0, pixel.x) * (1.0 - smoothstep(556.0, 576.0, pixel.x));
	vec2 offset = vec2(0.0);
	if (life_kind == 1) { // Soul: trembling ink, not the combat flight ability.
		offset = vec2(sin(time * 13.0) * 1.2, sin(time * 2.0) * 2.5);
	} else if (life_kind == 2) {
		offset.x = sin(time * 37.0) * pow(max(0.0, sin(time * 5.3)), 12.0) * 3.0;
	} else if (life_kind == 3) {
		offset.x = sin(time * 42.0) * ritual * 2.6;
	} else if (life_kind == 5 || life_kind == 18) {
		offset = vec2(sin(pixel.y * 0.04 + time * 3.2) * 2.0, sin(pixel.x * 0.035 + time * 2.0) * 1.4);
	} else if (life_kind == 8) {
		offset.y = -action * 4.0 * smoothstep(320.0, 520.0, pixel.x);
	} else if (life_kind == 11) {
		offset.x = sin(time * 0.8 + pixel.y * 0.006) * 2.0;
	} else if (life_kind == 12) {
		offset.y = sin(time * 2.4 + pixel.x * 0.045) * 2.0;
	} else if (life_kind == 14 || life_kind == 15 || life_kind == 19) {
		float rate = life_kind == 14 ? 10.0 : (life_kind == 19 ? 7.0 : 4.0);
		offset.x = (pixel.x - 320.0) * sin(time * rate) * (0.014 + feeding * 0.01);
	} else if (life_kind == 16) {
		offset.y = sin(time * (3.0 + action * 12.0) + pixel.x * 0.04) * (0.8 + action * 2.0);
	} else if (life_kind != 0 && life_kind != 9) {
		offset.y = sin(time * (life_kind == 13 ? 0.9 : 1.4)) * 1.0;
	}
	vec2 ink_uv = uv + offset * body / vec2(640.0, 928.0);
	if (death_flow > 0.0) {
		if (offering) {
			ink_uv = vec2(0.5, 0.52) + (ink_uv - vec2(0.5, 0.52)) / (1.0 - death_flow * body * 0.32);
		} else {
			ink_uv += vec2(sin(uv.y * 19.0 + death_seed) * 0.018, -0.024) * death_flow * body;
		}
	}
	if (life_kind == 3 && ritual > 0.0) {
		float seal = ellipse(pixel, vec2(320.0, 822.0), vec2(62.0));
		vec2 vibration = vec2(sin(time * 42.0) * 1.8, cos(time * 36.0)) / vec2(640.0, 928.0);
		ink_uv += vibration * seal * ritual;
	}
	vec3 paper = texture(illustration, ink_uv).rgb;
	if (death_flow > 0.0) {
		vec2 spread = vec2(0.006 + paper_noise(uv * 7.0 + vec2(death_seed)) * 0.012, 0.009)
				* death_flow * body;
		vec3 bleed = min(texture(illustration, ink_uv + spread).rgb,
				texture(illustration, ink_uv - spread * 0.6).rgb);
		float ink = 1.0 - smoothstep(0.12, 0.48, dot(bleed, vec3(0.2126, 0.7152, 0.0722)));
		paper = mix(paper, min(paper, bleed), ink * body * death_flow * 0.85);
	}
	if (life_kind == 6) {
		for (int eye = 0; eye < 2; eye++) {
			vec2 origin = eye == 0 ? vec2(293.0, 350.0) : vec2(332.0, 352.0);
			float travel = fract(time * 0.28 + float(eye) * 0.42);
			vec2 drop = origin + vec2(sin(time * 1.3 + float(eye)) * 0.8, 8.0 + travel * 53.0);
			float tear = ellipse(pixel, drop, vec2(1.7, 4.0)) * (1.0 - travel);
			paper = mix(paper, vec3(0.018, 0.012, 0.011), tear * 0.72);
		}
	}
	if (life_kind == 10) {
		float cup = ellipse(pixel, vec2(216.5, 407.0), vec2(33.0, 19.0));
		float fill = smoothstep(mix(426.0, 388.0, chalice) - 1.0, mix(426.0, 388.0, chalice) + 1.0, pixel.y);
		paper = mix(paper, vec3(0.12 + healing * 0.06, 0.021, 0.017), cup * fill * 0.72);
	}
	if (life_kind == 17) {
		float thorns = body * hurt * (0.3 + 0.3 * sin(time * 25.0 + pixel.y * 0.12));
		paper *= 1.0 - thorns * 0.18;
	}
	if (life_kind == 9) {
		float ink = 1.0 - smoothstep(0.06, 0.19, dot(paper, vec3(0.2126, 0.7152, 0.0722)));
		paper *= 1.0 - ink * body * (0.025 + 0.025 * sin(time * 0.35));
	}
	float shell = ellipse(pixel, vec2(320.0, 474.0), vec2(215.0, 250.0));
	return mix(paper, vec3(0.018, 0.012, 0.010), shell * cocoon * 0.94);
}

void fragment() {
	if (life_kind == 5 && burrow > 0.0) {
		float tooth = sin(UV.x * 91.0) * 0.012 + sin(UV.x * 173.0) * 0.006;
		float remaining = 0.5 * (1.0 - smoothstep(0.08, 0.98, burrow));
		if (burrow >= 0.98 || abs(UV.y - 0.5) > remaining + tooth * sin(burrow * PI)) {
			discard;
		}
	}
	float edge_remaining = 1.0;
	if (death_erosion > 0.0) {
		edge_remaining = erosion_limit(UV) - death_erosion;
		if (edge_remaining <= 0.0) {
			discard;
		}
	}
	vec3 paper = living_plate(UV);
	// Only the engraved numerals are exchanged, never the heart, blade or seal.
	vec2 stat_min = vec2(424.0, 772.0) / vec2(640.0, 928.0);
	vec2 stat_max = vec2(514.0, 885.0) / vec2(640.0, 928.0);
	float health_mask = step(stat_min.x, UV.x) * step(UV.x, stat_max.x)
			* step(stat_min.y, UV.y) * step(UV.y, stat_max.y);
	if (replace_health) {
		paper = mix(paper, texture(health_plate, UV).rgb, health_mask);
	}
	if (replace_attack) {
		float attack_mask = step(121.0 / 640.0, UV.x) * step(UV.x, 211.0 / 640.0)
				* step(stat_min.y, UV.y) * step(UV.y, stat_max.y);
		paper = mix(paper, texture(attack_plate, UV).rgb, attack_mask);
		float ink = attack_mask * (1.0 - smoothstep(0.08, 0.30, dot(paper, vec3(0.2126, 0.7152, 0.0722))));
		vec3 tone = attack_shift < 0.0 ? vec3(0.18, 0.025, 0.02) : vec3(0.12, 0.068, 0.020);
		paper = mix(paper, tone, ink * 0.68);
	}
	float health_ink = health_mask * (1.0 - smoothstep(0.08, 0.30, dot(paper, vec3(0.2126, 0.7152, 0.0722))));
	paper = mix(paper, vec3(0.18, 0.025, 0.02), health_ink * wounded * 0.72);
	if (death_ink > 0.0) {
		float capillary = paper_noise(UV * vec2(9.0, 13.0) + vec2(death_seed)) * 0.12;
		float seep = length((UV - vec2(0.48, 0.51)) * vec2(0.8, 1.1));
		float stain = death_ink * smoothstep(0.0, 0.20, death_ink * 1.35 - seep - capillary);
		paper = mix(paper, vec3(0.012, 0.009, 0.008), stain * 0.97);
	}
	if (death_cut > 0.0) {
		float crack_x = 0.5 + sin(UV.y * 41.0) * 0.025 + sin(UV.y * 117.0) * 0.008;
		float crack = (1.0 - smoothstep(0.001, 0.006, abs(UV.x - crack_x)))
				* (1.0 - smoothstep(death_cut, death_cut + 0.025, UV.y));
		vec3 cut_ink = offering ? vec3(0.24, 0.013, 0.018) : vec3(0.0015, 0.001, 0.001);
		paper = mix(paper, cut_ink, crack);
	}
	if (death_erosion > 0.0) {
		float ash_edge = (1.0 - smoothstep(0.0, 0.025, edge_remaining)) * smoothstep(0.0, 0.15, death_erosion);
		paper = mix(paper, vec3(0.17, 0.15, 0.12), ash_edge * 0.65);
	}
	if (!FRONT_FACING && death_ink > 0.0) {
		paper = mix(paper, vec3(0.012, 0.009, 0.008), death_ink);
	}
	float fiber = hash(floor(UV * vec2(600.0, 850.0)));
	float border = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	ALBEDO = paper * (0.95 + fiber * 0.085) * mix(0.48, 1.0, readiness)
			* mix(vec3(1.0), vec3(1.0, 0.48, 0.38), hurt * 0.42);
	ROUGHNESS = 0.81 + fiber * 0.08;
	SPECULAR = 0.18;
	EMISSION = mark_color.rgb * attention * (1.0 - smoothstep(0.005, 0.021, border)) * 0.5;
}
