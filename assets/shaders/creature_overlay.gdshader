// Drawn over a creature's own materials: the hit glint and the fire of a burn. Additive, so
// the creature's silhouette and colours stay readable under it. A hit is a short warm glow
// round the point that was struck plus a thin rim, never a white body (art bible "VFX").
// On a cloth with holes cut by alpha (the bubák's rag face) it reads the same alpha, so the
// holes stay open under the glint.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hit_point = vec3(0.0);
uniform float hit_radius = 0.3;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform bool use_cutout = false;
uniform sampler2D cutout : hint_default_white, filter_linear_mipmap;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (use_cutout && texture(cutout, UV).a < 0.5) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float flicker = 0.65 + 0.35 * sin(TIME * 23.0 + seed) * sin(TIME * 7.3 + seed * 2.0);
	vec3 fire = vec3(1.0, 0.42, 0.1) * burn * (0.25 + rim * 1.4) * flicker;
	float reach = distance(world_position, hit_point) / hit_radius;
	float struck = exp(-reach * reach);
	vec3 glint = vec3(1.0, 0.6, 0.28) * flash * (struck * 0.85 + rim * rim * 0.3);
	ALBEDO = fire + glint;
}
