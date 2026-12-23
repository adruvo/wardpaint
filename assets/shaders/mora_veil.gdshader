// The mora outside light (art bible: "a dark distortion and long pale hair, only visible in
// light"). Unrevealed she is a shadow that bends what is behind her: the screen behind is
// pulled along her surface and darkened, with a faint cold edge. Light reveals her: the
// same surface then shows her own pale skin and hair, lit like everything else. The view
// sets `reveal` from the lights round her (MoraVeil); the hair cuts its strands by alpha.
shader_type spatial;
render_mode cull_disabled, depth_draw_always;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal = false;
uniform bool cutout = false;
uniform float roughness = 0.8;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	if (cutout && tex.a < 0.5) {
		discard;
	}
	float hidden = 1.0 - reveal;
	vec2 bend = NORMAL.xy * 0.06 * hidden;
	vec3 behind = textureLod(screen, SCREEN_UV - bend, 1.5).rgb;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = tex.rgb * reveal;
	ROUGHNESS = roughness;
	SPECULAR = 0.5 * reveal;
	if (use_normal) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
	}
	EMISSION = (behind * 0.72 + vec3(0.55, 0.62, 0.75) * rim * 0.04) * hidden;
}
