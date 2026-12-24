shader_type spatial;

uniform int chapter = 1;
uniform vec3 tint : source_color = vec3(0.38, 0.33, 0.24);
uniform float shade = 1.0;
uniform bool recessed = false;
varying vec3 carved_position;

float grain_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float grain_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain_hash(i), grain_hash(i + vec2(1.0, 0.0)), u.x),
		mix(grain_hash(i + vec2(0.0, 1.0)), grain_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	carved_position = VERTEX;
}

void fragment() {
	vec2 p = carved_position.xz;
	float broad = grain_noise(p * 7.0) * 0.6 + grain_noise(p * 23.0) * 0.4;
	float speckle = grain_noise(p * 350.0);
	vec3 color = tint;
	if (chapter == 1) {
		float board = floor((p.y + 0.86) / 0.245);
		vec2 knot = vec2(grain_hash(vec2(board, 17.0)) * 2.25 - 1.125,
			-0.86 + (board + 0.5) * 0.245);
		vec2 delta = (p - knot) * vec2(0.7, 4.8);
		float knot_weight = exp(-dot(delta, delta) * 38.0);
		float bend = grain_noise(vec2(p.x * 2.4, p.y * 23.0)) * 7.0 + knot_weight * 19.0;
		float footprint = max(length(dFdx(p)), length(dFdy(p)));
		float fine_weight = 1.0 - smoothstep(0.001, 0.005, footprint);
		float latewood = smoothstep(0.65, 0.98, sin(p.y * 740.0 + bend)) * fine_weight;
		float growth = pow(0.5 + 0.5 * sin(p.y * 113.0 + bend * 0.43), 5.0);
		float fine = smoothstep(0.82, 0.99, sin(p.y * 1460.0 + bend * 1.7)) * fine_weight;
		float knot_rings = pow(0.5 + 0.5 * sin(length(delta) * 146.0), 8.0) * knot_weight;
		float rot = smoothstep(0.43, 0.76, grain_noise(p * vec2(3.1, 6.7)));
		float split_line = abs(sin(p.y * 87.0 + grain_noise(vec2(p.x * 6.0, board)) * 0.7));
		float split = (1.0 - smoothstep(0.012, 0.060, split_line))
			* smoothstep(0.48, 0.76, grain_noise(p * vec2(4.0, 19.0)));
		float moss = rot * smoothstep(0.53, 0.80, grain_noise(p * 34.0));
		float board_tone = grain_hash(vec2(board, 37.0));
		color *= 1.01 + board_tone * 0.12 + broad * 0.12 + speckle * 0.035
			- latewood * 0.20 - growth * 0.09 - fine * 0.055 - knot_rings * 0.12 - split * 0.43;
		color = mix(color, vec3(0.19, 0.22, 0.11), moss * 0.30);
		color *= 1.0 - rot * 0.15;
		ROUGHNESS = 0.91 + moss * 0.07;
		CLEARCOAT = 0.0;
		CLEARCOAT_ROUGHNESS = 1.0;
	} else if (chapter == 2) {
		float veins = smoothstep(0.84, 0.97, sin(p.x * 39.0 + p.y * 11.0 + broad * 11.0));
		color *= 0.86 + broad * 0.18 + speckle * 0.16 - veins * 0.13;
		ROUGHNESS = 0.90;
		CLEARCOAT = 0.0;
		CLEARCOAT_ROUGHNESS = 1.0;
	} else {
		float marble = grain_noise(p * vec2(5.1, 8.4))
			+ grain_noise(p * vec2(19.0, 27.0)) * 0.15;
		float filament = 1.0 - smoothstep(0.007, 0.023, abs(marble - 0.55));
		filament *= smoothstep(0.52, 0.82, grain_noise(p * 2.4 + vec2(3.0, 7.0)));
		color *= 1.0 + broad * 0.08 + speckle * 0.035 - filament * 0.035;
		color += vec3(0.005, 0.0015, 0.0007) * filament;
		ROUGHNESS = 0.78 + broad * 0.11;
		CLEARCOAT = 0.025;
		CLEARCOAT_ROUGHNESS = 0.90;
	}
	if (recessed) {
		vec2 socket = vec2(mod(p.x + 0.52, 0.26) - 0.13, abs(p.y) - 0.18);
		vec2 edge = abs(socket) / vec2(0.1175, 0.1625);
		float inset = smoothstep(0.43, 1.0, max(edge.x, edge.y));
		float tool_marks = smoothstep(0.87, 0.99,
			sin(socket.x * 920.0 + socket.y * 480.0 + broad * 1.5));
		// The actual heraldic relief is batched geometry, safely below the cards.
		color *= 0.98 - inset * 0.08 - tool_marks * 0.015;
		ROUGHNESS = 0.96;
		CLEARCOAT = 0.0;
	} else if (chapter == 1) {
		// Moss follows the edge offerings, leaving the playing field matte.
		float t = (abs(p.x) - 1.13) * 13.0;
		float side = exp(-(t * t));
		float moss = side * smoothstep(0.39, 0.68, broad);
		color = mix(color, vec3(0.18, 0.21, 0.10), moss * 0.30);
		ROUGHNESS = mix(ROUGHNESS, 0.98, moss);
	}
	ALBEDO = color * shade;
	METALLIC = 0.0;
	SPECULAR = 0.20;
}
