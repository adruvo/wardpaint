// Plain worn wood for planks, fences, doors, roofs and props. Grain runs along the UV u axis;
// floors can carry wards.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://assets/shaders/ornament.gdshaderinc"

uniform vec3 color_dark : source_color = vec3(0.16, 0.115, 0.085);
uniform vec3 color_light : source_color = vec3(0.32, 0.235, 0.17);
uniform vec3 limewash : source_color = vec3(0.95, 0.93, 0.89);
uniform float grain_scale = 1.0;
uniform float snow_on_top = 0.0;
uniform vec3 snow : source_color = vec3(0.84, 0.88, 0.94);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV * grain_scale;
	float grain = orn_noise(vec2(uv.x * 1.2, uv.y * 26.0));
	float streak = orn_noise(vec2(uv.x * 0.3, uv.y * 4.0));
	vec3 wood = mix(color_dark, color_light, grain * 0.7 + streak * 0.3);
	float up = smoothstep(0.45, 0.75, world_normal.y) * snow_on_top;
	// Snow lies everywhere that looks up; where the wind thinned it the wood shows through
	// as a grey shadow under a thin crust, in soft streaks that run down the slope, never
	// as bare holes.
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * world_position.xz;
	float drift = orn_noise(q * vec2(0.9, 0.3)) * 0.6 + orn_noise(q * 2.3) * 0.4;
	float thin = 1.0 - smoothstep(0.18, 0.42, drift);
	float cover = up * (1.0 - thin * 0.3);
	vec3 crust = mix(snow, snow * vec3(0.78, 0.8, 0.86), thin);
	vec4 ward = ward_paint(world_position, world_normal);
	ALBEDO = mix(wood, crust, cover);
	ALBEDO = mix(ALBEDO, limewash, ward.x);
	ALBEDO = mix(ALBEDO, vec3(1.0), max(ward.w, 0.0) * 0.8);
	ALBEDO = mix(ALBEDO, vec3(0.9, 0.25, 0.2), max(-ward.w, 0.0) * 0.8);
	ROUGHNESS = mix(0.82, 0.9, cover);
	ROUGHNESS = mix(ROUGHNESS, 0.3, ward.y);
	EMISSION = vec3(1.0, 0.72, 0.3) * ward.z * 2.2 + vec3(1.0) * abs(ward.w) * 0.25;
	vec3 bump = vec3((grain - 0.5) * 0.4, (orn_noise(vec2(uv.x * 0.5, uv.y * 50.0)) - 0.5) * 0.5, 1.0);
	NORMAL_MAP = normalize(bump) * 0.5 + 0.5;
}
