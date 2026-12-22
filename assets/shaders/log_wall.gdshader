// Dark log walls with the village's white limewash ornaments. Each house carries its own
// placements (from OrnamentLayout) in a small data texture; the paint follows the round
// logs because the mesh is real logs. UV is metres along and up the wall, UV2.x the wall row,
// UV2.y 1 on the outward half of a log (interiors stay plain).
//
// placements: width = 2 x MAX_PLACEMENTS, one row per wall, sorted by left edge. Pixel 2i:
// centre u, centre v, width, height (0 = unused). Pixel 2i+1: atlas cell, rotation (radians),
// band (1) or motif (0), left edge u of the turned figure.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://assets/shaders/ornament.gdshaderinc"

uniform sampler2D placements : filter_nearest, repeat_disable;
uniform int max_placements = 48;
uniform vec3 timber_dark : source_color = vec3(0.118, 0.086, 0.071);
uniform vec3 timber : source_color = vec3(0.227, 0.165, 0.122);
uniform vec3 limewash : source_color = vec3(0.949, 0.933, 0.890);
// Limewash catches the moonlit sky even in shadow: a small cool lift keeps it reading as
// white chalk (art bible "Limewash shade") instead of a tan smear under a warm lantern.
uniform vec3 lime_lift : source_color = vec3(0.16, 0.19, 0.25);
uniform float weathering = 0.35;
uniform float house_seed = 0.0;

varying vec3 world_position;
varying vec3 world_normal;
varying float outside;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	outside = UV2.y;
}

// x: paint coverage, y: paint thickness (thicker in the middle of strokes).
vec2 house_paint(vec2 uv, int row) {
	vec2 paint = vec2(0.0);
	float wobble = (orn_noise(uv * 30.0 + house_seed) - 0.5) * 0.05;
	for (int index = 0; index < max_placements; index++) {
		vec4 place = texelFetch(placements, ivec2(index * 2, row), 0);
		if (place.z <= 0.0) {
			break;
		}
		vec4 info = texelFetch(placements, ivec2(index * 2 + 1, row), 0);
		if (info.w > uv.x) {
			break;
		}
		vec2 offset = uv - place.xy;
		float reach = 0.5 * (place.z + place.w);
		if (abs(offset.x) > reach || abs(offset.y) > reach) {
			continue;
		}
		float c = cos(info.y);
		float s = sin(info.y);
		vec2 local = vec2(c * offset.x + s * offset.y, c * offset.y - s * offset.x) / place.zw + 0.5;
		if (local.x < 0.0 || local.y < 0.0 || local.x > 1.0 || local.y > 1.0) {
			continue;
		}
		vec2 cell_uv = vec2(local.x, 1.0 - local.y);
		if (info.z > 0.5) {
			// Whole tiles from the middle out, as a painter spaces a band by eye.
			if (place.z >= place.w) {
				cell_uv.x = fract((local.x - 0.5) * place.z / place.w + 0.5);
			} else {
				cell_uv = vec2(fract((local.y - 0.5) * place.w / place.z + 0.5), local.x);
			}
		}
		vec3 cell = ornament_cell(info.x, cell_uv);
		float coverage = paint_edge(cell.r, wobble);
		paint = max(paint, vec2(coverage, coverage * cell.b));
	}
	return paint;
}

void fragment() {
	vec2 uv = UV;
	int row = int(UV2.x + 0.5);
	float grain = orn_noise(vec2(uv.x * 1.5, uv.y * 22.0) + house_seed);
	float knots = smoothstep(0.82, 0.95, orn_noise(uv * 3.0 + house_seed * 7.0));
	vec3 wood = mix(timber_dark, timber, grain * 0.8 + 0.1);
	wood *= 1.0 - knots * 0.35;
	vec2 house = house_paint(uv, row);
	float paint = house.x * smoothstep(0.3, 0.7, outside);
	// Limewash falls off in small whole flakes: holes show bare timber, never a tan glaze.
	float flaking = orn_noise(uv * 13.0 + house_seed * 3.0) * 0.65 + orn_noise(uv * 41.0) * 0.35;
	float threshold = 1.0 - weathering * 0.45;
	paint *= 1.0 - smoothstep(threshold, threshold + 0.02, flaking);
	vec4 ward = ward_paint(world_position, world_normal);
	float limed = max(paint, ward.x);
	vec3 lime = limewash * (0.9 + 0.1 * house.y) * (0.94 + grain * 0.06);
	ALBEDO = mix(wood, lime, limed);
	ALBEDO = mix(ALBEDO, vec3(1.0), max(ward.w, 0.0) * 0.8);
	ALBEDO = mix(ALBEDO, vec3(0.9, 0.25, 0.2), max(-ward.w, 0.0) * 0.8);
	ROUGHNESS = mix(0.86 - grain * 0.1, 0.95, limed);
	ROUGHNESS = mix(ROUGHNESS, 0.3, ward.y);
	EMISSION = vec3(1.0, 0.72, 0.3) * ward.z * 2.2 + vec3(1.0) * abs(ward.w) * 0.25;
	EMISSION += lime_lift * paint * (0.9 + 0.1 * house.y);
	vec3 bump = vec3((grain - 0.5) * 0.5, (orn_noise(vec2(uv.x * 0.7, uv.y * 40.0)) - 0.5) * 0.6, 1.0);
	NORMAL_MAP = normalize(bump) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0 - limed * 0.6;
}
