shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform float clock = 0.0;

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 source = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	// Native framebuffer samples: no virtual pixel grid or color quantization.
	vec2 pixel = FRAGCOORD.xy;
	float dither = (noise(pixel) - 0.5) * 0.0012;
	float grain = (noise(pixel + floor(clock * 5.0) * 17.0) - 0.5) * 0.0007;
	vec3 color = source + dither + grain;
	vec2 uv = SCREEN_UV * 2.0 - 1.0;
	float vignette = 1.0 - 0.08 * smoothstep(0.25, 1.85, dot(uv, uv));
	COLOR = vec4(max(color * vignette, vec3(0.0)), 1.0);
}
