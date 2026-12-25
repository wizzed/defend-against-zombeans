shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// The boss that waits behind the enemy's end of the land (BossOmen): a flat dark shape with a thin edge of moonlight, its feet
// lost in the mist. With glow it is an eye or a weak spot instead.
uniform vec3 night = vec3(0.01, 0.01, 0.03);
uniform vec3 mist = vec3(0.1, 0.1, 0.3);
uniform vec3 tint = vec3(1.0);
uniform float foot = 0.0;
uniform float tall = 60.0;
uniform float glow = 0.0;
varying float up;
void vertex() { up = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - foot) / tall; }
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	ALBEDO = glow > 0.0 ? tint * glow : mix(mist, night, smoothstep(-0.05, 0.38, up)) + tint * rim * 0.45 * smoothstep(0.2, 0.7, up);
}
