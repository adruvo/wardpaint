// Shared by every surface that can carry limewash: the ornament atlas lookup, the hand
// painted edge, and the player's wards (up to 3 live plus the placement preview) read from
// the global ward_data texture that WardRenderer writes every frame.
//
// ward_data rows: one per ward. Column 0: position.xyz, size (0 = empty row).
// Column 1: normal.xyz, atlas cell. Column 2: tangent.xyz, stroke progress 0..1.
// Column 3: wet 0..1, glow 0..1, opacity 0..1, mode (0 painted, 1 preview, 2 refused).
// Column 4: glow colour rgb, strip width in metres (0 = a disc; a strip repeats the motif).
// Column 5: erased 0..1 (grey-violet hatching), washed 0..1 (paint running and thinning),
// smeared 0..1 (streaks along the strip), pulse 0..1 (a knot's breathing, a star's push).

global uniform sampler2D ornament_atlas : filter_linear_mipmap, repeat_disable;
global uniform sampler2D ward_data : filter_nearest, repeat_disable;

const float ATLAS_GRID = 8.0;
const int WARD_ROWS = 4;
const vec3 ERASE_TINT = vec3(0.616, 0.482, 0.847);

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

// Where on the ward's square a point falls (outside 0..1 when it misses). A strip stretches
// along its tangent and repeats the motif once per width.
vec2 ward_uv(vec3 offset, vec3 along, vec3 side, float size, float strip) {
	vec2 local = vec2(dot(offset, along), dot(offset, side));
	if (strip <= 0.0) {
		return local / size + 0.5;
	}
	vec2 uv = vec2(local.x / size + 0.5, local.y / strip + 0.5);
	if (uv.x < 0.0 || uv.x > 1.0) {
		return vec2(-1.0);
	}
	float repeats = max(floor(size / strip + 0.5), 1.0);
	return vec2(fract(uv.x * repeats), uv.y);
}

// What the creatures' counters did to the paint at this point: x keeps (coverage factor),
// y grey-violet hatch, z extra wetness. uv is in the ward's square, world for fine noise.
vec3 ward_spoil(vec4 counters, vec2 uv, vec3 world_position) {
	float keep = 1.0;
	float hatch = 0.0;
	float wet = 0.0;
	if (counters.x > 0.0) {
		float lines = abs(fract((uv.x + uv.y) * 14.0 + orn_noise(uv * 9.0) * 0.6) - 0.5);
		float reach = counters.x * 1.15 - orn_noise(uv * 5.0) * 0.3;
		float covered = smoothstep(0.0, 0.08, reach) * (1.0 - smoothstep(0.1, 0.22, lines));
		hatch = max(covered, smoothstep(0.55, 0.95, counters.x) * 0.6);
		keep *= 1.0 - covered * 0.85;
	}
	if (counters.y > 0.0) {
		float runs = orn_noise(vec2(uv.x * 22.0, world_position.y * 3.0 + uv.y * 4.0));
		keep *= 1.0 - smoothstep(0.85 - counters.y, 1.05 - counters.y * 0.6, runs);
		wet = counters.y;
	}
	if (counters.z > 0.0) {
		float streak = orn_noise(vec2(uv.y * 30.0, uv.x * 1.5));
		keep *= 1.0 - counters.z * smoothstep(0.35, 0.75, streak) * 0.7;
	}
	return vec3(keep, hatch, wet);
}

// x: paint coverage, y: wetness, z: glow, w: preview line (negative = refused).
// glow_color is the colour of the strongest glow; hatch the grey-violet erase marks.
vec4 ward_paint(vec3 world_position, vec3 world_normal, out vec3 glow_color, out float hatch) {
	vec4 result = vec4(0.0);
	glow_color = vec3(1.0, 0.72, 0.44);
	hatch = 0.0;
	for (int row = 0; row < WARD_ROWS; row++) {
		vec4 place = texelFetch(ward_data, ivec2(0, row), 0);
		if (place.w <= 0.0) {
			continue;
		}
		vec4 facing = texelFetch(ward_data, ivec2(1, row), 0);
		vec4 along = texelFetch(ward_data, ivec2(2, row), 0);
		vec4 state = texelFetch(ward_data, ivec2(3, row), 0);
		vec4 look = texelFetch(ward_data, ivec2(4, row), 0);
		vec4 counters = texelFetch(ward_data, ivec2(5, row), 0);
		vec3 offset = world_position - place.xyz;
		if (abs(dot(offset, facing.xyz)) > 0.7 || dot(world_normal, facing.xyz) < 0.25) {
			continue;
		}
		vec3 side = cross(facing.xyz, along.xyz);
		if (counters.z > 0.0) {
			offset += along.xyz * (orn_noise(vec2(dot(offset, side) * 9.0, 0.0)) - 0.5) * counters.z * 0.3;
		}
		vec2 uv = ward_uv(offset, along.xyz, side, place.w, look.w);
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
		vec3 spoil = ward_spoil(counters, uv, world_position);
		float kept = paint * spoil.x;
		float glow = kept * max(state.y * (1.0 - counters.x * 0.85), counters.w);
		// The erase wash covers the whole ward, not only its strokes, so it reads from afar.
		float area = 1.0 - smoothstep(0.38, 0.5, look.w > 0.0 ? abs(uv.y - 0.5) : length(uv - 0.5));
		if (glow > result.z) {
			glow_color = look.rgb;
		}
		result.x = max(result.x, kept);
		result.y = max(result.y, max(kept * state.x * (0.6 + cell.b * 0.4), paint * spoil.z));
		result.z = max(result.z, glow);
		hatch = max(hatch, max(paint, area * 0.7) * spoil.y);
	}
	return result;
}

// The surface after the wards: limewash where painted, the preview lines, the erase marks.
vec3 ward_albedo(vec3 base, vec3 limewash, vec4 ward, float hatch) {
	vec3 color = mix(base, limewash, ward.x);
	color = mix(color, ERASE_TINT * 0.8, hatch * 0.75);
	color = mix(color, vec3(1.0), max(ward.w, 0.0) * 0.8);
	return mix(color, vec3(0.9, 0.25, 0.2), max(-ward.w, 0.0) * 0.8);
}

vec3 ward_emission(vec4 ward, vec3 glow_color, float hatch) {
	return glow_color * ward.z * 2.2 + vec3(1.0) * abs(ward.w) * 0.25 + ERASE_TINT * hatch * 0.08;
}
