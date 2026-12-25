shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// The light round the eyes of the boss that waits (BossOmen): a soft wide glow that always faces the camera.
uniform vec3 tint = vec3(1.0);
uniform float power = 0.4;
uniform float lift = 8.0;
void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz; at -= normalize(at) * lift;
	POSITION = PROJECTION_MATRIX * vec4(at + vec3(VERTEX.xy * size, 0.0), 1.0);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tint * pow(max(0.0, 1.0 - d), 2.4) * power;
}
