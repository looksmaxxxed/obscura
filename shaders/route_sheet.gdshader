shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D ink_texture : source_color, filter_linear_mipmap_anisotropic;
uniform bool ritual_reward = false;
uniform bool relief_piece = false;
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
	if (!ritual_reward && !relief_piece) {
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
	if (ritual_reward) {
		// The authored gold palette is the foil; pale lettering stays matte.
		float foil = smoothstep(0.08, 0.22, paper.r - paper.b) * smoothstep(0.12, 0.40, paper.r);
		vec2 texel = 1.0 / vec2(textureSize(ink_texture, 0));
		float left = length(texture(ink_texture, UV - vec2(texel.x, 0)).rgb);
		float right = length(texture(ink_texture, UV + vec2(texel.x, 0)).rgb);
		float up = length(texture(ink_texture, UV - vec2(0, texel.y)).rgb);
		float down = length(texture(ink_texture, UV + vec2(0, texel.y)).rgb);
		vec2 grain = vec2(sin(UV.x * 740.0 + sin(UV.y * 71.0)), sin(UV.y * 930.0)) * 0.018;
		vec2 emboss = vec2(right - left, down - up) * 0.22 + grain * (1.0 - foil);
		NORMAL = normalize(NORMAL - TANGENT * emboss.x - BINORMAL * emboss.y);
		ALBEDO = paper;
		ROUGHNESS = mix(0.96, 0.49, foil);
		METALLIC = foil * 0.66;
		SPECULAR = 0.22;
		EMISSION = paper * foil * 0.045;
	} else if (relief_piece) {
		ALBEDO = relief_tint.rgb * (relief_vertex_color ? COLOR.rgb : vec3(1.0));
		METALLIC = relief_metallic;
		ROUGHNESS = relief_roughness;
		SPECULAR = relief_specular;
	} else {
		// Broad, quiet falloff around the pawn/fork, not a bright rectangular sheet.
		float focus_distance = length((UV - vec2(0.5, 0.65)) * vec2(1.7, 1.05));
		float margin = smoothstep(0.24, 0.88, focus_distance);
		float far_edge = 1.0 - smoothstep(0.08, 0.42, UV.y);
		ALBEDO = paper * mix(0.82, 0.38, margin) * (1.0 - 0.27 * far_edge);
		ROUGHNESS = 0.96;
		SPECULAR = 0.12;
	}
}
