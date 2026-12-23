shader_type spatial;
render_mode unshaded, fog_disabled;
// Toy clouds: two-tone cotton lit by hand, because real lighting makes their bellies muddy.
uniform vec3 lit = vec3(1.0);
uniform vec3 shade = vec3(0.7, 0.8, 0.95);
uniform vec3 sun_dir = vec3(0.4, 0.6, -0.6);
uniform vec3 air = vec3(0.7, 0.9, 1.0);
uniform vec3 flash = vec3(0.0);
varying vec3 n;
varying float far;
void vertex() { n = normalize(mat3(MODEL_MATRIX) * NORMAL); far = length((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD); }
void fragment() {
	vec3 w = normalize(n);
	float l = smoothstep(-0.55, 0.75, dot(w, normalize(sun_dir)) * 0.6 + w.y * 0.55);
	vec3 c = mix(shade, lit, l);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(c + lit * rim * 0.15, air, smoothstep(120.0, 460.0, far) * 0.55) + flash * (0.4 + 0.6 * l);
}
