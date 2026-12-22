// Straw of haystacks, effigies and heaps: strands running along the surface's v axis in a few
// tones of dry gold and grey, darker toward the bottom and in the gaps, a sheen across the
// strands. Snow settles on faces that look up.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 dry : source_color = vec3(0.55, 0.42, 0.22);
uniform vec3 pale : source_color = vec3(0.74, 0.62, 0.38);
uniform vec3 old : source_color = vec3(0.33, 0.29, 0.24);
uniform vec3 snow : source_color = vec3(0.84, 0.88, 0.94);
uniform float snow_on_top = 0.6;

varying vec3 world_normal;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float strand = UV.x * 70.0 + sin(UV.y * 3.0 + UV.x * 5.0) * 1.5;
	float id = floor(strand);
	float across = fract(strand);
	float tone = hash(id);
	vec3 colour = mix(dry, pale, smoothstep(0.35, 0.9, tone));
	colour = mix(colour, old, smoothstep(0.82, 1.0, hash(id + 13.0)) * 0.8);
	float gap = smoothstep(0.0, 0.25, across) * (1.0 - smoothstep(0.75, 1.0, across));
	colour *= mix(0.45, 1.0, gap);
	colour *= mix(0.6, 1.0, smoothstep(0.0, 1.2, UV.y));
	float cover = smoothstep(0.55, 0.85, world_normal.y) * snow_on_top;
	ALBEDO = mix(colour, snow, cover);
	ROUGHNESS = mix(0.7, 0.9, cover);
	SPECULAR = 0.35;
	NORMAL_MAP = normalize(vec3((across - 0.5) * 0.9, 0.0, 1.0)) * 0.5 + 0.5;
}
