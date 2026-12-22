// The night over the village: indigo zenith to a lighter horizon (palette "Night sky" and
// "Night horizon"), a field of small stars that twinkle, a pale moon with a soft halo.
shader_type sky;

uniform vec3 zenith : source_color = vec3(0.043, 0.059, 0.102);
uniform vec3 horizon : source_color = vec3(0.102, 0.145, 0.251);
uniform vec3 moon_color : source_color = vec3(0.86, 0.9, 0.98);
uniform float moon_size = 0.012;
uniform float star_density = 0.35;

float sky_hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 dir = EYEDIR;
	float up = clamp(dir.y, -0.2, 1.0);
	vec3 color = mix(horizon, zenith, smoothstep(-0.05, 0.6, up));
	if (dir.y < 0.0) {
		color = mix(horizon, horizon * 0.6, smoothstep(0.0, -0.2, dir.y));
	}
	vec3 cell = floor(dir * 260.0);
	float star = step(1.0 - star_density * 0.012, sky_hash(cell));
	float twinkle = 0.6 + 0.4 * sin(TIME * (1.0 + sky_hash(cell + 3.0) * 3.0) + sky_hash(cell) * 40.0);
	vec3 local = fract(dir * 260.0) - 0.5;
	float point = smoothstep(0.35, 0.0, length(local));
	color += vec3(0.8, 0.86, 1.0) * star * point * twinkle * smoothstep(0.02, 0.25, dir.y) * 1.4;
	if (LIGHT0_ENABLED) {
		float facing = dot(dir, LIGHT0_DIRECTION);
		float disc = smoothstep(1.0 - moon_size * 0.06, 1.0 - moon_size * 0.05, facing);
		float halo = pow(max(facing, 0.0), 220.0) * 0.5 + pow(max(facing, 0.0), 18.0) * 0.06;
		color += moon_color * (disc * 4.0 + halo);
	}
	COLOR = color;
}
