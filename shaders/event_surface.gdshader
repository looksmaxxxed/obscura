shader_type spatial;
render_mode diffuse_burley;

uniform vec4 pigment : source_color = vec4(0.15, 0.18, 0.12, 1.0);
uniform vec4 wear : source_color = vec4(0.48, 0.39, 0.24, 1.0);
uniform float metalness = 0.0;
uniform float roughness = 0.82;
uniform float grain = 64.0;
uniform float relief = 0.035;
uniform float timber = 0.0;
varying vec3 local_point;

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 a = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(a), hash3(a + vec3(1, 0, 0)), f.x),
		mix(hash3(a + vec3(0, 1, 0)), hash3(a + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(a + vec3(0, 0, 1)), hash3(a + vec3(1, 0, 1)), f.x),
		mix(hash3(a + vec3(0, 1, 1)), hash3(a + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec3 p = local_point * grain;
	float broad = noise3(p * 0.17);
	float pores = noise3(p * 2.6);
	float rings = sin(p.z * 1.2 + sin(p.x * 0.4) * 2.0 + broad * 4.0);
	float surface = mix(broad * 0.7 + pores * 0.3,
		broad * 0.45 + rings * 0.16 + pores * 0.18, timber);
	float scratch = smoothstep(0.93, 1.0, noise3(p * vec3(0.32, 7.0, 11.0)));
	ALBEDO = mix(pigment.rgb, wear.rgb, clamp(surface * 0.48 + scratch * 0.22, 0.0, 1.0));
	METALLIC = metalness;
	ROUGHNESS = clamp(roughness + (pores - 0.5) * 0.2, 0.15, 1.0);
	// Derivatives follow the actual surface, not a screen-aligned fake grain.
	vec3 bump = cross(dFdx(VERTEX), dFdy(VERTEX));
	vec3 gradient = dFdx(VERTEX) * dFdx(surface) + dFdy(VERTEX) * dFdy(surface);
	NORMAL = normalize(NORMAL - gradient * relief / max(length(bump), 0.0001));
}
