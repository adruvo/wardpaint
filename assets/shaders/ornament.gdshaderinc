// Shared by every surface that can carry limewash: the ornament atlas lookup, the hand
// painted edge, and the player's wards (up to 3 live plus the placement preview) read from
// the global ward_data texture that WardRenderer writes every frame.
//
// ward_data rows: one per ward. Column 0: position.xyz, size (0 = empty row).
// Column 1: normal.xyz, atlas cell. Column 2: tangent.xyz, stroke progress 0..1.
// Column 3: wet 0..1, glow 0..1, opacity 0..1, mode (0 painted, 1 preview, 2 refused).

global uniform sampler2D ornament_atlas : filter_linear_mipmap, repeat_disable;
global uniform sampler2D ward_data : filter_nearest, repeat_disable;

const float ATLAS_GRID = 8.0;
const int WARD_ROWS = 4;

vec3 ornament_cell(float cell, vec2 uv) {
	vec2 slot = vec2(mod(cell, ATLAS_GRID), floor(cell / ATLAS_GRID));
	vec2 inner = clamp(uv, vec2(0.003), vec2(0.997));
	return texture(ornament_atlas, (slot + inner) / ATLAS_GRID).rgb;
}

// Cheap value noise for hand-made wobble and flaking.
// A hash without sin: sin of large world coordinates loses its precision on the GPU and
// turned the noise into blocks (dark square holes in the roof snow).
float orn_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float orn_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(orn_hash(i), orn_hash(i + vec2(1.0, 0.0)), u.x),
		mix(orn_hash(i + vec2(0.0, 1.0)), orn_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Coverage of paint from a distance sample: a soft hand-painted edge with a wobble.
float paint_edge(float sdf, float wobble) {
	float width = max(fwidth(sdf), 0.004);
	return smoothstep(0.5 - width, 0.5 + width, sdf + wobble);
}

// x: paint coverage, y: wetness, z: glow, w: preview line (negative = refused).
vec4 ward_paint(vec3 world_position, vec3 world_normal) {
	vec4 result = vec4(0.0);
	for (int row = 0; row < WARD_ROWS; row++) {
		vec4 place = texelFetch(ward_data, ivec2(0, row), 0);
		if (place.w <= 0.0) {
			continue;
		}
		vec4 facing = texelFetch(ward_data, ivec2(1, row), 0);
		vec4 along = texelFetch(ward_data, ivec2(2, row), 0);
		vec4 state = texelFetch(ward_data, ivec2(3, row), 0);
		vec3 offset = world_position - place.xyz;
		if (abs(dot(offset, facing.xyz)) > 0.7 || dot(world_normal, facing.xyz) < 0.25) {
			continue;
		}
		vec3 side = cross(facing.xyz, along.xyz);
		vec2 uv = vec2(dot(offset, along.xyz), dot(offset, side)) / place.w + 0.5;
		if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
			continue;
		}
		vec3 cell = ornament_cell(facing.w, uv);
		float wobble = (orn_noise(uv * 40.0) - 0.5) * 0.03;
		if (state.w > 0.5) {
			float line = 1.0 - smoothstep(0.0, 0.035, abs(cell.r - 0.5));
			float refused = 0.0;
			if (state.w > 1.5) {
				vec2 centred = uv - 0.5;
				float diagonal = min(abs(centred.x - centred.y), abs(centred.x + centred.y));
				refused = (1.0 - smoothstep(0.012, 0.03, diagonal)) * step(length(centred), 0.45);
			}
			result.w = state.w > 1.5 ? -max(line, refused) : max(result.w, line);
			continue;
		}
		float reveal = smoothstep(along.w - 0.04, along.w, cell.g);
		float paint = paint_edge(cell.r, wobble) * (1.0 - reveal) * state.z;
		result.x = max(result.x, paint);
		result.y = max(result.y, paint * state.x * (0.6 + cell.b * 0.4));
		result.z = max(result.z, paint * state.y);
	}
	return result;
}
