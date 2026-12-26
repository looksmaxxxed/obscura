shader_type spatial;
render_mode cull_disabled;

uniform sampler2D illustration : source_color, filter_linear_mipmap_anisotropic;
uniform int chapter = 1;
uniform bool card_back = false;
uniform bool soul_back = false;
uniform float attention : hint_range(0.0, 1.0) = 0.0;
uniform vec4 mark_color : source_color = vec4(0.65, 0.31, 0.07, 1.0);
uniform sampler2D health_digit : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D attack_digit : source_color, filter_linear_mipmap_anisotropic;
uniform bool use_health_digit = false;
uniform bool use_attack_digit = false;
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

float chapter_line(float distance, float width) {
	return 1.0 - smoothstep(width, width + 0.0025, abs(distance));
}

float chapter_pixel_line(float distance, float width) {
	return 1.0 - smoothstep(width, width + 1.3, abs(distance));
}

float chapter_segment(vec2 p, vec2 a, vec2 b) {
	vec2 direction = b - a;
	return length(p - a - direction * clamp(dot(p - a, direction) / dot(direction, direction), 0.0, 1.0));
}

float chapter_paper_mask(vec3 paper, vec2 uv) {
	vec2 pixel = uv * vec2(640.0, 928.0);
	float art = step(64.0, pixel.x) * step(pixel.x, 576.0)
			* step(218.0, pixel.y) * step(pixel.y, 730.0);
	float luminance = dot(paper, vec3(0.2126, 0.7152, 0.0722));
	return smoothstep(0.35, 0.65, luminance) * (1.0 - art)
			* (1.0 - smoothstep(746.0, 770.0, pixel.y));
}

vec3 chapter_surface(vec3 paper, vec2 uv, out float relief) {
	relief = 0.0;
	vec2 p = uv - vec2(0.5);
	float border = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	vec3 metal = chapter == 1 ? vec3(0.29, 0.16, 0.075) :
			(chapter == 2 ? vec3(0.20, 0.19, 0.15) : vec3(0.43, 0.28, 0.085));
	if (card_back) {
		float cold = soul_back ? 1.0 : 0.0;
		float grain = paper_noise(uv * vec2(40.0, 70.0));
		float rule = max(chapter_line(abs(p.x) - 0.425, 0.003),
				chapter_line(abs(p.y) - 0.445, 0.003));
		float motif = 0.0;
		vec3 ground;
		if (chapter == 1) {
			ground = mix(mix(vec3(0.055, 0.024, 0.012), vec3(0.16, 0.065, 0.028), grain),
					mix(vec3(0.012, 0.048, 0.043), vec3(0.027, 0.115, 0.11), grain), cold);
			metal = mix(vec3(0.40, 0.22, 0.095), vec3(0.18, 0.37, 0.28), cold);
			// Paired antlers surround, but never replace, the eye or soul flame.
			vec2 branch = vec2(abs(p.x), p.y);
			motif = chapter_line(chapter_segment(branch, vec2(0.06, 0.33), vec2(0.23, 0.13)), 0.004);
			motif = max(motif, chapter_line(chapter_segment(branch,
					vec2(0.23, 0.13), vec2(0.29, -0.16)), 0.004));
			motif = max(motif, chapter_line(chapter_segment(branch,
					vec2(0.29, -0.16), vec2(0.33, -0.36)), 0.003));
			for (int i = 0; i < 3; i++) {
				float t = float(i) / 3.0;
				vec2 root = mix(vec2(0.23, 0.13), vec2(0.29, -0.16), t);
				vec2 fork = root + vec2(-0.09, -0.08);
				motif = max(motif, chapter_line(chapter_segment(branch, root, fork), 0.003));
				motif = max(motif, chapter_line(chapter_segment(branch,
						fork, fork + vec2(-0.015, -0.12)), 0.0025));
			}
		} else if (chapter == 2) {
			ground = mix(mix(vec3(0.050, 0.027, 0.022), vec3(0.12, 0.066, 0.048), grain),
					mix(vec3(0.010, 0.039, 0.043), vec3(0.030, 0.10, 0.12), grain), cold);
			// A recessed crypt door with bone staples, rather than a recoloured eye.
			float door = max(abs(p.x) - 0.35, abs(p.y + 0.01) - 0.34);
			motif = chapter_line(door, 0.006);
			motif = max(motif, chapter_line(abs(p.x) - 0.16, 0.004) * step(abs(p.y), 0.24));
			float staple = chapter_line(abs(p.y) - 0.23, 0.008) * step(0.16, abs(p.x))
					* step(abs(p.x), 0.31);
			motif = max(motif, staple);
			metal = mix(vec3(0.55, 0.45, 0.28), vec3(0.32, 0.52, 0.43), cold);
		} else {
			ground = mix(mix(vec3(0.023, 0.007, 0.012), vec3(0.15, 0.024, 0.028), grain),
					mix(vec3(0.005, 0.021, 0.026), vec3(0.015, 0.083, 0.09), grain), cold);
			metal = mix(vec3(0.43, 0.28, 0.085), vec3(0.19, 0.42, 0.33), cold);
			float oval = length(p / vec2(0.38, 0.35));
			motif = chapter_line(oval - 1.0, 0.024);
			float barbs = abs(sin(atan(p.y, p.x) * 13.0));
			motif = max(motif, chapter_line(oval - 1.09 - barbs * 0.12, 0.020));
			motif = max(motif, chapter_line(abs(p.x) * 0.65 + abs(p.y) - 0.19, 0.006));
		}
		vec3 decorated = mix(ground, metal, max(rule, motif) * 0.88);
		// Retain the authored eye/flame: main and soul decks must stay distinct.
		float keep_mark = 1.0 - smoothstep(0.86, 1.02, length(p / vec2(0.36, 0.27)));
		relief = max(rule, motif) * (1.0 - keep_mark) * 0.00018;
		return mix(decorated, paper, keep_mark);
	}
	vec2 pixel = uv * vec2(640.0, 928.0);
	// Ink, red drops, the whole silhouette panel and the stat plates stay untouched.
	float light_field = chapter_paper_mask(paper, uv);
	vec3 vellum = chapter == 1 ? vec3(0.94, 1.0, 0.88) :
			(chapter == 2 ? vec3(0.94, 0.965, 1.025) : vec3(1.025, 0.94, 0.90));
	float mottle = paper_noise(uv * vec2(7.0, 13.0));
	float fibers = paper_noise(uv * vec2(170.0, 45.0));
	paper *= mix(vec3(1.0), vellum * (0.975 + mottle * 0.035 + fibers * 0.012), light_field);
	// Larger paired impressions in the pale cost-band corners remain visible in hand.
	vec2 q = vec2(min(uv.x, 1.0 - uv.x) * 640.0 - 118.0, pixel.y - 176.0);
	float impression = 0.0;
	if (abs(q.x) < 47.0 && abs(q.y) < 26.0) {
		if (chapter == 1) {
			vec2 branch = vec2(abs(q.x), q.y);
			impression = chapter_pixel_line(chapter_segment(branch, vec2(3.0, 19.0), vec2(23.0, -2.0)), 1.8);
			impression = max(impression, chapter_pixel_line(chapter_segment(branch,
					vec2(23.0, -2.0), vec2(31.0, -21.0)), 1.5));
			for (int tine = 0; tine < 3; tine++) {
				float t = float(tine) / 3.0;
				vec2 root = mix(vec2(7.0, 14.8), vec2(30.0, -12.2), t);
				impression = max(impression, chapter_pixel_line(chapter_segment(branch,
						root, root + vec2(-2.0, -14.0)), 1.4));
			}
		} else if (chapter == 2) {
			float slab = max(abs(q.x) - 35.0, abs(q.y) - 17.0);
			impression = chapter_pixel_line(slab, 2.0);
			for (int pin = -1; pin <= 1; pin++) {
				impression = max(impression, 1.0 - smoothstep(3.0, 4.5,
						length(q - vec2(float(pin) * 27.0, 0.0))));
			}
		} else {
			float stem = q.y - q.x * 0.24 - sin(q.x * 0.11) * 3.0;
			impression = chapter_pixel_line(stem, 1.8);
			float thorn = abs(mod(q.x + 8.0, 16.0) - 8.0) * 0.65 + abs(stem);
			impression = max(impression, chapter_pixel_line(thorn - 6.0, 1.4));
		}
	}
	paper = mix(paper, metal, impression * light_field * 0.42);
	// The narrower outside rule is additional tooling, not the entire chapter treatment.
	if (border > 0.041) {
		return paper;
	}
	float ornament = 0.0;
	if (chapter == 1) {
		ornament = chapter_line(border - 0.022 - sin(uv.y * 86.0 + uv.x * 39.0) * 0.006, 0.002);
	} else if (chapter == 2) {
		ornament = chapter_line(border - 0.020, 0.003);
		float staple = step(0.76, abs(sin(uv.y * 20.0))) * step(abs(p.x), 0.495);
		ornament = max(ornament, staple * step(border, 0.032) * step(0.47, abs(p.x)));
	} else {
		float along = abs(p.y) > abs(p.x) ? uv.x : uv.y;
		float vine = chapter_line(border - 0.025 - sin(along * 37.0) * 0.002, 0.0014);
		float phase = fract(along * 12.0);
		float barb = chapter_line(border - 0.026 - sin(phase * 3.14159265) * 0.005, 0.001);
		barb *= 1.0 - smoothstep(0.11, 0.25, abs(phase - 0.5));
		ornament = max(vine, barb) * smoothstep(0.008, 0.015, border);
	}
	return mix(paper, metal, ornament * 0.90);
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
	float chapter_relief = 0.0;
	vec3 paper = chapter_surface(living_plate(UV), UV, chapter_relief);
	// Only the engraved numerals are exchanged, never the heart, blade or seal.
	vec2 stat_min = vec2(424.0, 770.0) / vec2(640.0, 928.0);
	vec2 stat_max = vec2(514.0, 882.0) / vec2(640.0, 928.0);
	float health_mask = step(stat_min.x, UV.x) * step(UV.x, stat_max.x)
			* step(stat_min.y, UV.y) * step(UV.y, stat_max.y);
	vec2 digit_size = vec2(90.0, 112.0) / vec2(640.0, 928.0);
	if (use_health_digit) {
		vec2 digit_uv = clamp((UV - stat_min) / digit_size, vec2(0.0), vec2(1.0));
		paper = mix(paper, texture(health_digit, digit_uv).rgb, health_mask);
	}
	if (use_attack_digit) {
		float attack_mask = step(121.0 / 640.0, UV.x) * step(UV.x, 211.0 / 640.0)
				* step(stat_min.y, UV.y) * step(UV.y, stat_max.y);
		vec2 digit_uv = clamp((UV - vec2(121.0, 770.0) / vec2(640.0, 928.0))
				/ digit_size, vec2(0.0), vec2(1.0));
		paper = mix(paper, texture(attack_digit, digit_uv).rgb, attack_mask);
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
	if (!card_back) {
		float paper_field = chapter_paper_mask(paper, UV);
		float chapter_roughness = chapter == 1 ? 0.76 + fiber * 0.12 :
				(chapter == 2 ? 0.93 + fiber * 0.05 : 0.84 + fiber * 0.07);
		ROUGHNESS = mix(ROUGHNESS, chapter_roughness, paper_field);
		SPECULAR = mix(SPECULAR, chapter == 2 ? 0.12 : 0.20, paper_field);
	} else {
		// Surface-gradient relief also works on the existing meshes without new tangents.
		vec3 n = normalize(NORMAL);
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, n);
		vec3 r2 = cross(n, dx);
		float area_det = dot(dx, r1);
		vec3 slope = sign(area_det) * (dFdx(chapter_relief) * r1 + dFdy(chapter_relief) * r2)
				/ max(abs(area_det), 0.000000000001);
		NORMAL = normalize(n - clamp(slope, vec3(-0.25), vec3(0.25)));
		METALLIC = clamp(chapter_relief * 1700.0, 0.0, 0.30);
		ROUGHNESS = chapter == 3 ? 0.46 + fiber * 0.10 : 0.78 + fiber * 0.10;
		SPECULAR = 0.26;
	}
	EMISSION = mark_color.rgb * attention * (1.0 - smoothstep(0.005, 0.021, border)) * 0.5;
}
