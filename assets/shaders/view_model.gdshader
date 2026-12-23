// First person view models: drawn with their own fixed field of view, so the hands keep
// their size whatever FOV the player picks, and pushed to the front of the depth range so
// they never sink into a wall the player stands against. The vertex colour tints the
// albedo (the cold red of knuckles and finger tips on the hands; white elsewhere).
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D metallic_texture : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform bool use_normal = false;
uniform float normal_scale = 1.0;
uniform vec3 emission : source_color = vec3(0.0);
uniform float vertical_fov = 50.0;
// 1 on skin: light scatters under it (subsurface) and shows warm red at the thin edges and
// against the light, the way fingers glow in front of a lamp.
uniform float skin : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	vec4 view_position = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Scale the camera's own projection, so its signs (the y flip of render targets) and
	// its aspect stay as they are.
	float focal = 1.0 / tan(radians(vertical_fov) * 0.5);
	float zoom = focal / abs(PROJECTION_MATRIX[1][1]);
	mat4 projection = PROJECTION_MATRIX;
	projection[0][0] *= zoom;
	projection[1][1] *= zoom;
	POSITION = projection * view_position;
	POSITION.z = mix(POSITION.w, POSITION.z, 0.02);
}

void fragment() {
	vec4 albedo = texture(albedo_texture, UV) * albedo_color;
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = roughness * texture(roughness_texture, UV).g;
	METALLIC = metallic * texture(metallic_texture, UV).b;
	EMISSION = emission;
	if (skin > 0.0) {
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		SSS_STRENGTH = 0.45 * skin;
		BACKLIGHT = vec3(0.55, 0.18, 0.1) * skin;
		EMISSION += albedo.rgb * vec3(0.5, 0.12, 0.06) * edge * 0.25 * skin;
	}
	if (use_normal) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}
}
