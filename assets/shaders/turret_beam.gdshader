shader_type spatial;
// For TurretBeams: sustained beams that keep their colour however many cross. Vertex colour a > 0.9 marks the core.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
#include "res://assets/shaders/fx_common.gdshaderinc"
varying float near;
void vertex() { near = smoothstep(3.0, 20.0, distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD)); }
void fragment() {
	bool core = COLOR.a > 0.9;
	float k = COLOR.a * mix(0.12, 1.0, near) * (core ? 0.5 : 0.7);
	ALBEDO = COLOR.rgb * k; ALPHA = clamp(k * (core ? 0.75 : 0.45), 0.0, 1.0);
}
