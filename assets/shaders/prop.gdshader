shader_type spatial;
render_mode diffuse_lambert_wrap;
// vcol look for scattered scenery, plus wind, per-instance tone and the mood tint.
uniform float sway = 0.0;
uniform float vary = 0.10;
uniform float roughness = 0.85;
uniform float metallic = 0.0;
uniform vec3 mood_tint = vec3(1.0);
uniform float mood_sat = 1.0;
// Banner cloth in the colour the player picked. PropLib marks the cloth with vertex alpha 0.
uniform float dyed = 0.0;
uniform vec3 dye : source_color = vec3(1.0);
uniform float cloth_max = 1.0;
varying float tone;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	tone = fract(sin(dot(o.xz, vec2(12.99, 78.23))) * 43758.5) - 0.5;
	if (sway > 0.0) {
		vec3 up = vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y);
		float h = max(0.0, VERTEX.y) * 0.2;
		float a = TIME * 1.3 + o.x * 0.11 + o.z * 0.07;
		VERTEX.x += (sin(a) + sin(a * 2.3 + VERTEX.y) * 0.35) * h * h * sway;
		VERTEX.z += cos(a * 0.9 + 1.0) * h * h * sway * 0.6;
	}
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (dyed > 0.5 && COLOR.a < 0.5) c = dye * max(c.r, max(c.g, c.b)) / cloth_max;
	c *= 1.0 + tone * vary * 2.0;
	c = mix(c, c.grb * vec3(1.15, 0.95, 0.8), max(0.0, tone) * vary);
	c = max(vec3(0.0), mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, mood_sat)) * mood_tint;
	ALBEDO = c;
	ROUGHNESS = roughness; METALLIC = metallic;
	RIM = 0.25; RIM_TINT = 0.6;
}
