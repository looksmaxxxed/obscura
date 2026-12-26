shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D ink_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 paper_tint : source_color = vec4(1.0);
uniform vec4 paper_edge_tint : source_color = vec4(1.0);
uniform vec4 paper_focus = vec4(0.5, 0.65, 1.7, 1.05);
uniform vec2 paper_margin = vec2(0.24, 0.88);
uniform vec2 paper_gain = vec2(0.82, 0.38);
uniform vec3 paper_far = vec3(0.08, 0.42, 0.27);
uniform float paper_fill_gain : hint_range(0.0, 0.2) = 0.0;
uniform bool relief_piece = false;
uniform float relief_visibility : hint_range(0.0, 1.0) = 1.0;
uniform bool clip_sheet = false;
uniform vec2 sheet_size = vec2(1.18, 1.30);
uniform vec4 relief_tint : source_color = vec4(1.0);
uniform bool relief_vertex_color = false;
uniform float relief_metallic = 0.0;
uniform float relief_roughness = 0.94;
uniform float relief_specular = 0.5;
uniform vec3 clip_origin = vec3(0.0);
uniform vec3 clip_axis = vec3(0.0, 0.0, -1.0);
uniform vec3 clip_normal = vec3(0.0, 1.0, 0.0);
uniform float roll_front = -4.0;
uniform float roll_radius = 0.018;
uniform float roll_open = 1.0;
varying vec3 world_point;
varying float relief_lift;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	relief_lift = 1.0;
	if (relief_piece) {
		float behind = dot(world_point - clip_origin, clip_axis) - roll_front;
		float band = 0.08 * (1.0 - smoothstep(0.80, 1.0, roll_open)) + 0.001;
		relief_lift = smoothstep(roll_radius + 0.0015, roll_radius + 0.0015 + band, behind);
		float height = dot(world_point - clip_origin, clip_normal);
		// Clamping every vertex also protects the connecting triangles.
		// Height-only flattening could cut a sloping face through the cylinder.
		vec3 collapse = clip_normal * height * (1.0 - relief_lift)
				- clip_axis * max(0.0, roll_radius + 0.0015 - behind);
		VERTEX -= inverse(mat3(MODEL_MATRIX)) * collapse;
		vec3 flat_normal = normalize(transpose(mat3(MODEL_MATRIX)) * clip_normal);
		NORMAL = normalize(mix(flat_normal, NORMAL, relief_lift));
	}
	if (!relief_piece) {
		float across = UV.x * 39.0 + sin(UV.y * 13.0) * 0.4;
		float along = UV.y * 28.0;
		VERTEX.z += 0.0006 * sin(across) + 0.0004 * sin(along);
		vec2 slope = vec2(0.0006 * 39.0 / 1.18 * cos(across),
				-(0.0006 * 5.2 * cos(across) * cos(UV.y * 13.0)
				+ 0.0004 * 28.0 * cos(along)) / 1.30);
		NORMAL = normalize(NORMAL + vec3(-slope, 0.0));
	}
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// One fixed pixel mask for every overlapping face keeps opaque depth ordering.
	// Instance fading did not remove shadow casters; retain the authored light ramp.
	if (relief_piece && !IN_SHADOW_PASS) {
		if (relief_visibility <= 0.0) {
			discard;
		}
		if (relief_visibility < 1.0) {
			vec2 pixel = floor(FRAGCOORD.xy);
			float threshold = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
			if (relief_visibility < threshold) {
				discard;
			}
		}
	}
	if (relief_piece && clip_sheet) {
		vec3 relative = world_point - clip_origin;
		vec3 across_axis = normalize(cross(clip_axis, clip_normal));
		if (abs(dot(relative, across_axis)) > sheet_size.x * 0.5
				|| abs(dot(relative, clip_axis)) > sheet_size.y * 0.5) {
			discard;
		}
	}
	float along = dot(world_point - clip_origin, clip_axis);
	if (along < roll_front || (relief_piece && (relief_lift < 0.0001 || along < roll_front + roll_radius + 0.0014))) {
		discard;
	}
	vec3 paper = texture(ink_texture, UV).rgb;
	if (relief_piece) {
		ALBEDO = relief_tint.rgb * (relief_vertex_color ? COLOR.rgb : vec3(1.0));
		METALLIC = relief_metallic;
		ROUGHNESS = relief_roughness;
		SPECULAR = relief_specular;
	} else {
		// All chapters share the same linear-space paper grade; source
		// brightness protects dark stamps and the warm-red selection ink.
		float focus_distance = length((UV - paper_focus.xy) * paper_focus.zw);
		float margin = smoothstep(paper_margin.x, paper_margin.y, focus_distance);
		float far_edge = 1.0 - smoothstep(paper_far.x, paper_far.y, UV.y);
		float pulp = smoothstep(0.06, 0.32, dot(paper, vec3(0.2126, 0.7152, 0.0722)));
		vec3 tint = mix(paper_tint.rgb, paper_edge_tint.rgb, margin);
		vec3 dyed_paper = paper * mix(vec3(1.0), tint, pulp);
		ALBEDO = dyed_paper * mix(paper_gain.x, paper_gain.y, margin) * (1.0 - paper_far.z * far_edge);
		// A low, non-directional paper floor survives shadow/cone falloff.
		// No added light/spot, no white wash of the ink, no lift of relief.
		EMISSION = dyed_paper * paper_fill_gain * pulp;
		ROUGHNESS = 0.96;
		SPECULAR = 0.12;
	}
}
