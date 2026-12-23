// Drawn over a creature's own materials: the hit glint and the fire of a burn. Additive, so
// the creature's silhouette and colours stay readable under it. A hit is a short warm glow
// round the point that was struck plus a thin rim, never a white body (art bible "VFX").
// On a cloth with holes cut by alpha (the bubák's rag face) it reads the same alpha, so the
// holes stay open under the glint. A creature held by a knot ward gets a cold blue rim
// that crawls up its body in bands, the binding (art bible: cold blue is the knot's). A
// creature inside a bludička's shield gets a soft rim of the wisp's light that breathes.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hit_point = vec3(0.0);
uniform float hit_radius = 0.3;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform float bind : hint_range(0.0, 1.0) = 0.0;
uniform float shield : hint_range(0.0, 1.0) = 0.0;
uniform vec3 shield_color = vec3(0.5, 0.95, 0.82);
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
	float bands = 0.5 + 0.5 * sin(world_position.y * 9.0 - TIME * 3.2 + seed);
	vec3 held = vec3(0.56, 0.78, 1.0) * bind * (rim * 1.1 + 0.08) * (0.55 + 0.45 * bands);
	float breathe = 0.7 + 0.3 * sin(TIME * 2.4 + seed);
	vec3 guarded = shield_color * shield * (rim * 0.9 + 0.04) * breathe;
	ALBEDO = fire + glint + held + guarded;
}
