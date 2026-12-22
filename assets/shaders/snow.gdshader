// Snow under the moon: blue shade, a soft lit crust, glints that answer the light, wind
// ripples, and the player's wards painted into it.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://assets/shaders/ornament.gdshaderinc"

uniform vec3 snow_lit : source_color = vec3(0.86, 0.9, 0.95);
uniform vec3 snow_shade : source_color = vec3(0.62, 0.68, 0.78);
uniform vec3 limewash : source_color = vec3(0.95, 0.93, 0.89);
uniform vec3 trodden : source_color = vec3(0.55, 0.58, 0.66);
uniform float glint_density = 0.6;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_position.xz;
	float broad = orn_noise(p * 0.12) * 0.6 + orn_noise(p * 0.5) * 0.4;
	float ripple = orn_noise(vec2(p.x * 1.6 + p.y * 0.4, p.y * 0.35) * 2.0);
	float path = COLOR.r;
	vec3 base = mix(snow_shade, snow_lit, 0.55 + broad * 0.35 + ripple * 0.1);
	base = mix(base, trodden, path * 0.55);
	vec4 ward = ward_paint(world_position, world_normal);
	ALBEDO = mix(base, limewash, ward.x);
	ALBEDO = mix(ALBEDO, vec3(1.0), max(ward.w, 0.0) * 0.8);
	ALBEDO = mix(ALBEDO, vec3(0.9, 0.25, 0.2), max(-ward.w, 0.0) * 0.8);
	// Glints are tiny mirror facets: they flash only where the moon or a lantern catches
	// them at the right angle, never in shadow.
	float cell = orn_hash(floor(p * 70.0));
	float glint = step(1.0 - glint_density * 0.03, cell) * (1.0 - path);
	ROUGHNESS = mix(mix(0.82 - ripple * 0.12, 0.08, glint), 0.35, ward.y);
	SPECULAR = mix(0.35, 1.0, glint) + ward.y * 0.3;
	EMISSION = vec3(1.0, 0.72, 0.3) * ward.z * 2.2;
	EMISSION += vec3(1.0) * max(abs(ward.w), 0.0) * 0.25;
	vec3 bump = vec3((ripple - 0.5) * 0.25, (broad - 0.5) * 0.15, 1.0);
	NORMAL_MAP = normalize(bump) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.6 * (1.0 - path);
}
