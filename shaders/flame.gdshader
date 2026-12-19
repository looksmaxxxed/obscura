shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform float clock = 0.0;
uniform float phase = 0.0;

void fragment() {
	float h = 1.0 - UV.y;
	float sway = sin(clock * 2.8 + phase + h * 5.0) * 0.03 * h;
	float x = abs(UV.x - 0.5 - sway);
	float width = 0.18 * pow(max(sin(h * 3.141593), 0.0), 0.8) * (1.0 - h * 0.52);
	float body = 1.0 - smoothstep(width * 0.6, width + 0.015, x);
	body *= smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.87, 0.99, h));
	float heart = (1.0 - smoothstep(width * 0.1, width * 0.65 + 0.004, x));
	heart *= 1.0 - smoothstep(0.35, 0.73, h);
	vec2 halo_uv = (UV - vec2(0.5, 0.55)) * vec2(3.0, 2.0);
	float halo = exp(-dot(halo_uv, halo_uv) * 4.0) * 0.035;
	vec3 fire = mix(vec3(2.8, 0.65, 0.08), vec3(7.0, 4.9, 2.1), heart);
	ALBEDO = fire;
	ALPHA = body * 0.91 + halo;
}
