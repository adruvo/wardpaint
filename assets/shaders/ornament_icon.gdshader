// One motif of the ornament atlas drawn as a flat limewash icon (HUD ward slot, menu
// focus sun). Hand-painted edge from the distance field, like on the walls.
shader_type canvas_item;

uniform sampler2D atlas : filter_linear_mipmap;
uniform float cell = 0.0;
uniform vec4 paint : source_color = vec4(0.95, 0.93, 0.89, 1.0);
uniform float reveal : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 slot = vec2(mod(cell, 8.0), floor(cell / 8.0));
	vec3 data = texture(atlas, (slot + clamp(UV, vec2(0.003), vec2(0.997))) / 8.0).rgb;
	float width = max(fwidth(data.r), 0.01);
	float coverage = smoothstep(0.5 - width, 0.5 + width, data.r);
	coverage *= step(data.g, reveal + 0.001);
	COLOR = vec4(paint.rgb, paint.a * coverage);
}
