shader_type spatial;
// "Shoot here": four chunky corners around a weak point, drawn over smoke, beams and the giant itself.
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float power = 1.0;
uniform float size = 2.0;      // metres
uniform float beat = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float d = distance(CAMERA_POSITION_WORLD, o);
	// At least a thumbnail wide, however far it is.
	float s = max(size, d * 0.030) * (1.0 + 0.10 * beat);
	VERTEX = (VIEW_MATRIX * vec4(o, 1.0)).xyz + vec3(VERTEX.xy * 2.0 * s, 0.0);
	MODELVIEW_MATRIX = mat4(1.0);
}
void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0; float m = max(p.x, p.y); float n = min(p.x, p.y);
	// Distance to a square frame that is open in the middle of each side, rounded at the corners.
	float r = length(max(p - 0.55, 0.0)) - 0.27; float frame = max(abs(r) - 0.075, 0.44 - n);
	float ink = smoothstep(0.075, 0.045, frame); float fill = smoothstep(0.02, -0.01, frame);
	// Not across the gun in your own hands.
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float mine = step(-v.z / v.w, 1.6);
	ALBEDO = mix(vec3(0.018, 0.011, 0.016), tint.rgb * 1.5, fill);
	ALPHA = ink * power * mix(1.0, 0.25, mine);
	if (m > 1.0) discard;
}
