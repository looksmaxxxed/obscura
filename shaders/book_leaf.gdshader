shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D front_texture : source_color, filter_linear, repeat_disable;
uniform sampler2D back_texture : source_color, filter_linear, repeat_disable;
uniform bool turning = false;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float direction = 1.0;
uniform float page_width = 0.182;
uniform float paper_z = 0.0142;

const float LIFT_SCALE = 0.20;

void vertex() {
	if (turning) {
		float angle = 3.14159265359 * (direction > 0.0 ? progress : 1.0 - progress);
		float bend = sin(progress * 3.14159265359) * 0.85 * direction;
		float start = angle - bend * 0.5;
		float end = start + bend * UV.x;
		vec2 point;
		if (abs(bend) < 0.0001) {
			point = vec2(cos(angle), sin(angle)) * UV.x * page_width;
		} else {
			// Cylindrical fold with restrained camera-side relief below.
			point = vec2(sin(end) - sin(start), cos(start) - cos(end)) * page_width / bend;
		}
		VERTEX.x = point.x;
		VERTEX.z = paper_z + 0.0007 + point.y * LIFT_SCALE;
		NORMAL = normalize(vec3(-sin(end) * LIFT_SCALE, 0.0, cos(end)));
	}
}

void fragment() {
	vec3 paper;
	if (!turning || FRONT_FACING) {
		paper = texture(front_texture, UV).rgb;
	} else {
		paper = texture(back_texture, vec2(1.0 - UV.x, UV.y)).rgb;
	}
	float fold = turning ? 0.06 * sin(progress * 3.14159265359) * sin(UV.x * 3.14159265359) : 0.0;
	ALBEDO = paper * (1.0 - fold);
}
