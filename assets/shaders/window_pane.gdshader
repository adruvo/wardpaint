// A cottage window seen from outside: old glass with a cold sheen and frost creeping in from
// the corners, and behind it the room. A lived-in house glows warm: the light is brightest
// low in the middle where the lamp stands and falls off towards the frame, folk curtains
// hang at both sides lit through from behind, a ceiling beam darkens the top. An empty
// house shows only dark glass, the moon in it and the frost. UV is in metres on the pane.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec2 pane_size = vec2(0.7, 0.62);
uniform float lit = 0.0;
uniform float seed = 0.0;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.62, 0.3);
uniform vec3 room_color : source_color = vec3(0.34, 0.13, 0.05);
uniform vec3 curtain_red : source_color = vec3(0.62, 0.1, 0.09);
uniform float glow_energy = 2.2;

float pane_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float pane_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(pane_hash(i), pane_hash(i + vec2(1.0, 0.0)), u.x),
		mix(pane_hash(i + vec2(0.0, 1.0)), pane_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = clamp(UV / pane_size, 0.0, 1.0);
	// Each of the four panes vignettes on its own: the mullions shade the glass next to them.
	vec2 cell = fract(uv * 2.0);
	float inner = smoothstep(0.0, 0.18, min(min(cell.x, 1.0 - cell.x), min(cell.y, 1.0 - cell.y)));
	// The lamp: a soft pool low in the middle, a little flicker.
	float flicker = 0.92 + 0.08 * sin(TIME * 7.0 + seed * 5.0) * sin(TIME * 2.3 + seed);
	float lamp = exp(-pow(length((uv - vec2(0.5, 0.3)) * vec2(1.3, 1.6)), 2.0) * 3.2) * flicker;
	vec3 room = mix(room_color, lamp_color, lamp);
	float beam = smoothstep(0.86, 0.9, uv.y) * (1.0 - smoothstep(0.96, 1.0, uv.y));
	room *= 1.0 - beam * 0.6;
	// Curtains at both sides: folds, lit through, a white embroidered hem.
	float side = min(uv.x, 1.0 - uv.x);
	float curtain = 1.0 - smoothstep(0.17, 0.21, side + (pane_noise(vec2(uv.y * 6.0, seed)) - 0.5) * 0.03);
	float folds = 0.55 + 0.45 * sin(uv.x * 70.0 + pane_noise(uv * vec2(3.0, 8.0)) * 3.0);
	float hem = step(0.08, uv.y) * (1.0 - step(0.13, uv.y));
	vec3 cloth = mix(curtain_red, vec3(0.95, 0.9, 0.8), hem) * mix(lamp_color, vec3(1.0), 0.35);
	room = mix(room, cloth * (0.35 + 0.45 * folds), curtain);
	// Frost from the corners of every pane and the bottom of the window.
	float frost_edge = 1.0 - smoothstep(0.0, 0.32, min(min(cell.x, 1.0 - cell.x) + cell.y * 0.6, 1.0));
	float crystals = pane_noise(uv * 46.0 + seed) * 0.6 + pane_noise(uv * 120.0) * 0.4;
	float frost = clamp(frost_edge * 1.3 - crystals * 0.5, 0.0, 1.0) * 0.85;
	float sheen = smoothstep(0.55, 0.0, abs(uv.x - uv.y * 0.6 - 0.15)) * 0.12;
	vec3 glass = vec3(0.03, 0.035, 0.05) + vec3(0.25, 0.3, 0.4) * sheen;
	vec3 frosted = vec3(0.72, 0.78, 0.86);
	ALBEDO = mix(glass, frosted, frost);
	ROUGHNESS = mix(0.06, 0.7, frost);
	SPECULAR = 0.7;
	float shine = lit * glow_energy * mix(0.25, 1.0, inner);
	EMISSION = room * shine * (1.0 - frost * 0.55) + lamp_color * frost * lit * lamp * 0.35;
}
