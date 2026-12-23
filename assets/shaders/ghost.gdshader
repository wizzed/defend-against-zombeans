shader_type spatial;
// Placement hologram: the real model as tinted light, with a scan line and a bright rim.
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled;
uniform vec3 good : source_color = vec3(0.42, 0.95, 0.45);
uniform vec3 bad : source_color = vec3(1.0, 0.25, 0.2);
uniform float ok = 1.0;
uniform float fade = 1.0;
varying float height;
void vertex() { height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	vec3 c = mix(bad, good, ok);
	float shade = 0.55 + 0.45 * dot(COLOR.rgb, vec3(0.3, 0.6, 0.1));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float scan = smoothstep(0.86, 1.0, fract(height * 0.22 - TIME * 0.45));
	float lines = 0.92 + 0.08 * sin(height * 26.0);
	float lit = 0.62 + 0.38 * clamp(dot(NORMAL, normalize((VIEW_MATRIX * vec4(0.35, 1.0, 0.25, 0.0)).xyz)), 0.0, 1.0);
	float nope = (1.0 - ok) * (0.5 + 0.5 * sin(TIME * 9.0)) * 0.12;
	ALBEDO = c * shade * lit * lines * 1.1 + mix(c, vec3(1.0), 0.55) * rim * 0.9 + vec3(1.0) * scan * 0.3;
	ALPHA = clamp(0.60 + rim * 0.35 + scan * 0.2 + nope, 0.0, 0.95) * fade;
}
