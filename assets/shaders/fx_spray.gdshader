shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, skip_vertex_transform, blend_mix, depth_draw_never;
// A jet is a hundred balls behind one another. Every pixel takes one of them and no more, so it never gets denser than `cover`.
stencil_mode read, write, compare_not_equal, 7;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Volume jets. Each instance is a handful of balls flying down the cone together.
// Basis: x.x cone width, z full reach vector. INSTANCE_CUSTOM.w: 0 fire, 1 frost, 2 acid.
varying vec3 tone;
varying vec3 glow;
varying float see;
// How much of a jet covers what is behind it: fire, frost, acid.
uniform vec3 cover = vec3(0.42, 0.34, 0.42);
void vertex() {
	float t = now - INSTANCE_CUSTOM.x; float seed = INSTANCE_CUSTOM.y; vec3 h = hash3(UV.x, seed); vec3 k = hash3(seed + 0.61, UV.x);
	float age = t / INSTANCE_CUSTOM.z * (0.8 + 0.4 * h.z) ;
	vec3 o = MODEL_MATRIX[3].xyz; vec3 span = MODEL_MATRIX[2].xyz; float len = length(span); vec3 d = span / max(len, 0.01);
	vec3 p1 = normalize(cross(d, abs(d.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0))); vec3 p2 = cross(d, p1);
	vec3 v = VERTEX; vec3 n = NORMAL;
	int kind = int(INSTANCE_CUSTOM.w + 0.5);
	float u = 1.0 - pow(1.0 - clamp(age, 0.0, 1.0), 1.7); float cone = MODEL_MATRIX[0].x * u;
	float a = h.x * 6.2831; float r = sqrt(h.y);
	vec3 pos = d * len * (u * (0.82 + 0.25 * k.x)) + (p1 * cos(a) + p2 * sin(a)) * r * cone;
	float size = mix(0.10, 0.17 * len * 0.45 + 0.12, u) * (0.7 + 0.6 * k.y) * (1.0 - smoothstep(0.55, 1.0, age)) * smoothstep(0.0, 0.06, age);
	if (kind == 0) {
		pos.y += u * u * len * 0.06;
		tone = mix(vec3(1.0, 0.44, 0.05), vec3(1.0, 0.20, 0.02), smoothstep(0.1, 0.5, age + k.z * 0.15)); tone = mix(tone, vec3(0.20, 0.07, 0.06), smoothstep(0.6, 0.95, age));
		glow = tone * mix(1.7, 0.5, smoothstep(0.05, 0.85, age));
	} else if (kind == 1) {
		tone = mix(vec3(1.0), vec3(0.50, 0.85, 1.0), k.z * 0.8 + age * 0.3); glow = tone * 0.35; size *= 0.9;
	} else {
		pos.y -= u * u * len * 0.10; size *= 0.62;
		tone = mix(vec3(0.75, 1.0, 0.20), vec3(0.28, 0.70, 0.06), k.z); glow = tone * 0.55;
	}
	// Wobble keeps the balls from looking like marbles.
	v *= 1.0 + 0.07 * sin(v.x * 5.0 + v.y * 7.0 + t * 18.0 + h.x * 9.0);
	if (age < 0.0 || age >= 1.0) size = 0.0;
	vec3 w = o + pos + v * size; w.y = max(w.y, ground_h(w.xz) + 0.03);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	// Thinner still right in front of the eyes, and thinning out towards its end.
	see = cover[kind] * mix(0.55, 1.0, smoothstep(1.0, 5.0, length(VERTEX))) * (1.0 - 0.6 * smoothstep(0.5, 1.0, age)); NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.6);
	ALBEDO = tone; EMISSION = glow * (1.0 - 0.45 * f); ROUGHNESS = 0.9; ALPHA = see * (0.75 + 0.5 * f);
}
