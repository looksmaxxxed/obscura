shader_type spatial;
render_mode cull_disabled;

uniform sampler2D illustration : source_color, filter_linear_mipmap_anisotropic;
uniform float attention : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(91.7, 217.1))) * 43758.5453);
}

void fragment() {
	vec3 paper = texture(illustration, UV).rgb;
	float fiber = hash(floor(UV * vec2(600.0, 850.0)));
	float border = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	ALBEDO = paper * (0.95 + fiber * 0.085);
	ROUGHNESS = 0.81 + fiber * 0.08;
	SPECULAR = 0.18;
	EMISSION = vec3(0.65, 0.31, 0.07) * attention * (1.0 - smoothstep(0.005, 0.021, border)) * 0.5;
}
