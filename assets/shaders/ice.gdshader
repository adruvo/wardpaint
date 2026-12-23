// Frozen stream and pond ice: dark blue depth with a lighter rim, white crack lines, wind-blown
// snow dusting in patches, a sharp moon and lantern glint. World-space, so long strips of ice
// show no seams.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.06, 0.12, 0.21);
uniform vec3 shallow : source_color = vec3(0.2, 0.33, 0.48);
uniform vec3 crack : source_color = vec3(0.78, 0.86, 0.95);
uniform vec3 dust : source_color = vec3(0.82, 0.87, 0.94);

varying vec3 world_position;

// No sin: it loses precision at world coordinates and draws the noise as blocks.
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Distance to the nearest cell border of a jittered grid: thin lines where two cells meet.
float cracks(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	float first = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 centre = offset + vec2(hash(cell + offset), hash(cell + offset + 17.0));
			float d = length(centre - local);
			if (d < first) {
				second = first;
				first = d;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return second - first;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float depth_variation = noise(p * 0.18) * 0.7 + noise(p * 0.9) * 0.3;
	vec3 colour = mix(deep, shallow, depth_variation * 0.6);
	float big = 1.0 - smoothstep(0.0, 0.035, cracks(p * 0.35));
	float small = 1.0 - smoothstep(0.0, 0.025, cracks(p * 1.3 + 4.0));
	float line = max(big, small * 0.4) * smoothstep(0.45, 0.8, noise(p * 0.5 + 3.0));
	colour = mix(colour, crack, line * 0.5);
	float dusting = smoothstep(0.52, 0.78, noise(p * 0.32 + vec2(9.0, 2.0)) * 0.75 + noise(p * 2.6) * 0.25);
	colour = mix(colour, dust, dusting);
	ALBEDO = colour;
	ROUGHNESS = mix(0.06, 0.85, max(dusting, line * 0.5));
	SPECULAR = 0.7;
	METALLIC = 0.0;
	vec3 bump = vec3((noise(p * 3.0) - 0.5) * 0.08, (noise(p * 3.0 + 7.0) - 0.5) * 0.08, 1.0);
	NORMAL_MAP = normalize(bump) * 0.5 + 0.5;
}
