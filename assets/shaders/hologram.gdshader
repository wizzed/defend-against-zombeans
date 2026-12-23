shader_type spatial;
// The little building that floats over your palm in build mode.
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled;
uniform float view_fov = 60.0;
uniform vec3 color : source_color = vec3(0.35, 0.85, 1.0);
varying float wy;
void vertex() {
	float f = 1.0 / tan(view_fov * PI / 360.0);
	float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
	PROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * f;
	PROJECTION_MATRIX[0][0] = f / aspect;
	Z_CLIP_SCALE = 0.2;
	wy = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float line = 0.75 + 0.25 * sin(wy * 900.0 - TIME * 7.0);
	float sweep = smoothstep(0.985, 1.0, sin(wy * 14.0 - TIME * 2.4));
	vec3 c = mix(color, COLOR.rgb, 0.4);
	ALBEDO = (c * (0.55 + 0.35 * NORMAL.y) + color * (edge * 1.3 + sweep * 0.9)) * line * 1.25;
	ALPHA = clamp(0.62 + edge * 0.4 + sweep * 0.3, 0.0, 0.95);
}
