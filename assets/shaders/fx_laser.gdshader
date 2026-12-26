shader_type spatial;
// The Laser Chain Gun's own beam. It is seen through the bodies it goes through: that is what the gun is about.
// Thin and mostly light, so a held trigger never hides what is being shot at.
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_common.gdshaderinc"
varying vec3 tone;
varying vec3 uvw;
void vertex() {
	float age = (now - INSTANCE_CUSTOM.x) / INSTANCE_CUSTOM.z; float w = MODEL_MATRIX[0].x;
	vec3 o = MODEL_MATRIX[3].xyz; vec3 span = MODEL_MATRIX[2].xyz; float u = UV.y; float side = UV.x * 2.0 - 1.0;
	vec3 c = o + span * u; vec3 eye = CAMERA_POSITION_WORLD - c; float far = length(eye);
	w = max(w * (1.0 - age * 0.6), far * 0.0022);
	if (age < 0.0 || age >= 1.0) w = 0.0;
	VERTEX = (VIEW_MATRIX * vec4(c + normalize(cross(normalize(span + 0.0001), eye) + 0.0001) * side * w, 1.0)).xyz;
	tone = COLOR.rgb; uvw = vec3(side, u, pow(1.0 - clamp(age, 0.0, 1.0), 1.2));
}
void fragment() {
	float x = abs(uvw.x); float core = smoothstep(0.42, 0.12, x); float edge = pow(max(0.0, 1.0 - x), 1.8);
	float k = uvw.z * smoothstep(0.0, 0.02, uvw.y);
	ALBEDO = (tone * edge * 0.8 + mix(tone, vec3(1.0), 0.55) * core * 0.95) * k; ALPHA = clamp((edge * 0.16 + core * 0.5) * k, 0.0, 1.0);
}
