shader_type spatial;
render_mode diffuse_lambert_wrap;
// Bean folk. They breathe and look about; `cheer` throws their arms up and makes them hop.
uniform float cheer = 0.0;
uniform float size = 1.0;
uniform vec3 mood_tint = vec3(1.0);
uniform float mood_sat = 1.0;
void vertex() {
	float me = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 43758.5);
	float t = TIME * (6.5 + me * 2.0) + me * 40.0; int part = int(UV.x * 16.0);
	if (part == 1 || part == 2) {
		float side = part == 1 ? -1.0 : 1.0; vec2 hip = vec2(side * 0.42, 0.86) * size;
		float a = side * cheer * (2.3 + 0.45 * sin(t * 1.7 + side)); vec2 q = VERTEX.xy - hip;
		VERTEX.xy = hip + mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
	}
	float hop = abs(sin(t)) * cheer; float breath = sin(TIME * 2.1 + me * 30.0) * 0.025 * (1.0 - cheer);
	VERTEX.y *= 1.0 + breath - 0.10 * cheer * (1.0 - hop); VERTEX.xz *= 1.0 - breath * 0.5;
	float look = sin(TIME * 0.5 + me * 50.0) * 0.5 * (1.0 - cheer);
	VERTEX.xz = mat2(vec2(cos(look), sin(look)), vec2(-sin(look), cos(look))) * VERTEX.xz;
	VERTEX.y += hop * 0.55;
}
void fragment() {
	vec3 c = COLOR.rgb; ALBEDO = max(vec3(0.0), mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, mood_sat)) * mood_tint;
	ROUGHNESS = 0.85; RIM = 0.25; RIM_TINT = 0.6;
}
