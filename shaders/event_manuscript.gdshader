shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D engraving : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D signature : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D quill : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 paper : source_color = vec4(0.8, 0.74, 0.6, 1.0);
uniform float page_side = 0.0;
uniform float vow_selected = 0.0;
uniform float vow_hover = 0.0;

float grain(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float wash(vec2 p) {
	vec2 a = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(a), grain(a + vec2(1.0, 0.0)), f.x),
		mix(grain(a + vec2(0.0, 1.0)), grain(a + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * vec2(900.0, 952.0);
	float fibre = wash(p * vec2(0.23, 0.78));
	float cloud = wash(p * 0.014 + vec2(page_side * 13.0, 0.0));
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float tide = (1.0 - smoothstep(0.0, 0.13 + cloud * 0.035, edge)) * 0.17;
	float foxing = smoothstep(0.79, 0.93, wash(p * 0.043)) * (0.25 + tide) * 0.18;
	vec3 vellum = paper.rgb * (0.96 + fibre * 0.045 + cloud * 0.025);
	vellum = mix(vellum, vec3(0.40, 0.26, 0.13), tide + foxing);
	vec4 face = texture(engraving, vec2((UV.x + page_side) * 0.5, UV.y));
	vec3 colour = mix(vellum, face.rgb, face.a);
	vec4 stroke = texture(signature, UV);
	vec4 hover = texture(quill, UV);
	colour = mix(colour, stroke.rgb, stroke.a * vow_selected);
	colour = mix(colour, hover.rgb, hover.a * vow_hover);
	ALBEDO = colour;
	ROUGHNESS = 0.97;
}
