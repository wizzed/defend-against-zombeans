shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled;
// Orbital strike column. Unit cylinder: y 0..1 up, radius 1. `power` 0 = targeting laser, 1 = full slam.
uniform float power = 0.0;
uniform float now = 0.0;
uniform float shell = 0.0;     // 0 white core, 1 swirling mantle, 2 thin outer wall
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying float hgt;
void vertex() { hgt = VERTEX.y; float w = shell > 0.5 ? 1.0 + 0.05 * sin(now * 16.0 + VERTEX.y * 60.0) * power : 1.0; VERTEX.xz *= w * (1.0 + smoothstep(0.05, 0.0, VERTEX.y) * 0.5 * power); }
void fragment() {
	float f = abs(dot(normalize(NORMAL), VIEW));
	vec3 c; float a;
	if (shell < 0.5) { c = vec3(1.0, 0.86, 0.62) * 1.6; a = smoothstep(0.05, 0.7, f); }
	else {
		float n = texture(noise_tex, vec2(UV.x * 2.0 + now * 0.25 * shell + hgt * 2.5, hgt * 5.0 + now * 3.2)).r;
		float m = texture(noise_tex, vec2(UV.x * 3.0 - now * 0.4, hgt * 9.0 + now * 5.0)).g;
		c = mix(vec3(1.0, 0.16, 0.05), vec3(1.0, 0.62, 0.18), n) * (shell > 1.5 ? 0.9 : 1.3);
		a = (0.25 + 0.75 * smoothstep(0.35, 0.75, n * 0.6 + m * 0.5)) * (shell > 1.5 ? 0.55 : 0.9) + pow(1.0 - f, 2.0) * 0.5;
		a *= smoothstep(0.0, 0.25, f);
	}
	ALBEDO = c * power * a * (shell < 0.5 ? 0.1 : 0.2); ALPHA = clamp(a * power, 0.0, 1.0) * 0.16;
}
