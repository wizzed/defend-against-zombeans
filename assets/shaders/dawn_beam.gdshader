shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// A bar of daylight. Unit cylinder, y -0.5 (source) to 0.5 (far end). shell 0 white core, 1 streaming gold, 2 soft halo.
uniform float power = 0.0;
uniform float now = 0.0;
uniform float shell = 0.0;
uniform float flow = 1.0;       // 1 for the sweep, small for the quiet pillar over a lit engine
uniform float fade_end = 0.0;   // 1 fades out toward the far end (into the sky)
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying float hgt;
void vertex() { hgt = VERTEX.y + 0.5; VERTEX.xz *= 1.0 + 0.04 * sin(now * 16.0 + hgt * 40.0) * flow * step(0.5, shell); }
void fragment() {
	float f = abs(dot(normalize(NORMAL), VIEW));
	vec3 c; float a;
	if (shell < 0.5) { c = vec3(1.0, 0.84, 0.5) * 0.8; a = smoothstep(0.05, 0.8, f); }
	else {
		float n = texture(noise_tex, vec2(UV.x * 2.0 + now * 0.15, hgt * 3.0 - now * 2.6 * flow)).r;
		c = mix(vec3(1.0, 0.55, 0.12), vec3(1.0, 0.86, 0.42), n) * (shell > 1.5 ? 0.45 : 1.0);
		a = (0.3 + 0.7 * smoothstep(0.35, 0.7, n)) * (shell > 1.5 ? 0.4 : 0.85) * smoothstep(0.0, 0.45, f);
	}
	a *= mix(1.0, pow(clamp(1.0 - hgt, 0.0, 1.0), 1.5), fade_end);
	// Looked along from close by, the bar must not fill the view.
	a *= smoothstep(2.0, 30.0, length(VERTEX)) * 0.55;
	ALBEDO = c * power * a; ALPHA = clamp(a * power, 0.0, 1.0) * 0.6;
}
