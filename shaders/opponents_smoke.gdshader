shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float age = 0.0;

void fragment() {
	float h = 1.0 - UV.y;
	float rise = clamp(age * 0.32, 0.0, 1.0);
	float curl = sin(h * 12.0 - age * 2.6) * (0.025 + h * 0.10);
	curl += sin(h * 23.0 + age * 1.5) * 0.022 * h;
	float width = 0.018 + h * 0.065 + age * 0.012;
	float x = (UV.x - 0.5 - curl) / width;
	float thread = exp(-x * x);
	float column = smoothstep(0.0, 0.09, h) * (1.0 - smoothstep(rise, rise + 0.23, h));
	float fade = smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(1.0, 2.6, age));
	ALBEDO = vec3(0.24, 0.26, 0.24);
	ALPHA = thread * column * fade * 0.38;
}
