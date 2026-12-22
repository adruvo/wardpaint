// Lantern glass (art bible "Lighting"): warm panes that glow most around the flame and fall
// off to the pane edges, with the candle and its flame seen through the glass from any side.
// The iron bars in front of the panes cut the glow; the flame core is the only near-white
// spot, a few pixels wide, so the lantern stays inside the tone mapper's range.
shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 glass_color : source_color = vec3(1.0, 0.70, 0.36);
uniform vec3 flame_color : source_color = vec3(1.0, 0.88, 0.54);
uniform vec3 candle_color : source_color = vec3(0.55, 0.38, 0.22);
// Flame and candle in the lantern's own space (metres).
uniform vec3 flame_at = vec3(0.0, -0.33, 0.0);
uniform float candle_top = -0.35;
uniform float candle_bottom = -0.47;
uniform float candle_radius = 0.022;
uniform float glow = 1.0;
instance uniform float flicker_seed = 0.0;

varying vec3 flame_view;
varying vec3 lantern_up;
varying vec3 candle_top_view;
varying vec3 candle_bottom_view;

void vertex() {
	flame_view = (MODELVIEW_MATRIX * vec4(flame_at, 1.0)).xyz;
	lantern_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	candle_top_view = (MODELVIEW_MATRIX * vec4(0.0, candle_top, 0.0, 1.0)).xyz;
	candle_bottom_view = (MODELVIEW_MATRIX * vec4(0.0, candle_bottom, 0.0, 1.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(VERTEX);
	float flicker = 0.92 + 0.05 * sin(TIME * 9.1 + flicker_seed) + 0.03 * sin(TIME * 23.7 + flicker_seed * 1.7);
	// The flame: a small teardrop, taller than wide, with a soft warm halo.
	vec3 to_flame = flame_view - ray * dot(ray, flame_view);
	vec3 up = normalize(lantern_up);
	float rise = dot(to_flame, up);
	float across = length(to_flame - up * rise);
	float stretch = rise < 0.0 ? 0.42 : 0.8;
	float flame_shape = across * across + (rise * stretch) * (rise * stretch);
	float core = exp(-flame_shape / (0.016 * 0.016));
	float halo = exp(-flame_shape / (0.07 * 0.07));
	// The candle: a pale stick under the flame, darker than the glowing glass behind it.
	vec3 axis = candle_top_view - candle_bottom_view;
	vec3 closest = cross(ray, axis);
	float candle_gap = abs(dot(candle_bottom_view, normalize(closest)));
	vec3 hit = ray * dot(ray, mix(candle_bottom_view, candle_top_view, 0.5));
	float along = dot(hit - candle_bottom_view, normalize(axis)) / length(axis);
	float candle = (1.0 - smoothstep(candle_radius * 0.8, candle_radius, candle_gap)) * step(0.0, along) * step(along, 1.0);
	// The pane: brightest at the flame's height and middle, dimmer to its edges.
	float edge = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float height = 1.0 - abs(UV.y - 0.52) * 1.2;
	vec3 pane = glass_color * (0.28 + 0.5 * edge * height);
	vec3 light = pane + glass_color * halo * 1.6;
	light = mix(light, candle_color * (0.5 + halo), candle * 0.85);
	light += flame_color * core * 3.2;
	ALBEDO = light * flicker * glow;
}
