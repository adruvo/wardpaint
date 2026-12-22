// Drawn over a creature's own materials: the white hit flash and the fire of a burn.
// Additive, so the creature's silhouette and colours stay readable under it.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, depth_test_disabled;

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float flicker = 0.65 + 0.35 * sin(TIME * 23.0 + seed) * sin(TIME * 7.3 + seed * 2.0);
	vec3 fire = vec3(1.0, 0.42, 0.1) * burn * (0.25 + rim * 1.4) * flicker;
	vec3 white = vec3(1.0, 0.96, 0.88) * flash * (0.45 + rim * 0.8);
	ALBEDO = fire + white;
}
