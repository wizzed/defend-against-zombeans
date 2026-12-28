shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_common.gdshaderinc"
// One smoke ball per instance. Basis: x.x size, y velocity, z.z drag. INSTANCE_CUSTOM.w glow.
varying vec3 tone;
varying float hot;
void vertex() {
	float t = now - INSTANCE_CUSTOM.x; float age = t / INSTANCE_CUSTOM.z; vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v = VERTEX; vec3 n = NORMAL;
	float k = max(MODEL_MATRIX[2].z, 0.01); vec3 vel = MODEL_MATRIX[1].xyz;
	vec3 h = hash3(INSTANCE_CUSTOM.y, 0.2);
	float size = MODEL_MATRIX[0].x * smoothstep(-0.05, 0.22, age) * (1.0 - smoothstep(0.45, 1.0, age)) * (0.8 + age * 0.5);
	v *= 1.0 + 0.05 * sin(v.x * 4.0 + v.y * 5.0 + INSTANCE_CUSTOM.y * 40.0 + t * 1.5);
	if (age < 0.0 || age >= 1.0) size = 0.0;
	// Smoke at the lens hides everything behind it.
	size *= smoothstep(1.5, 8.0, distance(CAMERA_POSITION_WORLD, o));
	vec3 w = o + vel * (1.0 - exp(-k * t)) / k + vec3(sin(t + h.x * 6.0), 0.0, cos(t * 0.8 + h.y * 6.0)) * 0.12 * t + v * size;
	VERTEX = (VIEW_MATRIX * vec4(mix(o + vel * (1.0 - exp(-k * t)) / k, w, clamp((distance(CAMERA_POSITION_WORLD, w) - 0.8) / 1.5, 0.0, 1.0)), 1.0)).xyz; NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	tone = COLOR.rgb * (0.88 + 0.24 * h.z); hot = INSTANCE_CUSTOM.w * (1.0 - age);
}
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	float up = (mat3(INV_VIEW_MATRIX) * normalize(NORMAL)).y * 0.5 + 0.5;
	ALBEDO = tone * mix(0.6, 1.25, up); EMISSION = tone * (hot + f * 0.15); ROUGHNESS = 0.95;
}
