// Every pooled effect is one MultiMesh instance written once at birth and animated here.
// INSTANCE_CUSTOM: x birth time, y seed 0..1, z life in seconds, w one free parameter.
uniform float now = 0.0;
// How much the middle of the screen is kept clear, 0..1. FXPool sets it: little in a quiet fight, all of it in a big one.
uniform float aim = 0.0;
// 1 away from the crosshair, down to a third on it. size: how big the thing looks, small sparks stay as they are.
float lane(vec2 uv, vec2 screen, float size) {
	float r = length((uv - 0.5) * vec2(screen.x / screen.y, 1.0));
	return 1.0 - 0.68 * aim * (1.0 - smoothstep(0.05, 0.24, r)) * smoothstep(0.02, 0.09, size);
}
uniform sampler2D height_tex : repeat_disable, filter_linear;
float ground_h(vec2 p) { return textureLod(height_tex, ((p + 256.0) * 0.5 + 0.5) / 257.0, 0.0).r; }
vec3 hash3(float a, float b) { return fract(sin(vec3(a * 127.1 + b * 311.7, a * 269.5 + b * 183.3, a * 419.2 + b * 71.9)) * 43758.5453); }
mat3 spin(vec3 axis, float a) {
	axis = normalize(axis); float s = sin(a), c = cos(a), k = 1.0 - c;
	return mat3(vec3(k * axis.x * axis.x + c, k * axis.x * axis.y + axis.z * s, k * axis.x * axis.z - axis.y * s),
		vec3(k * axis.x * axis.y - axis.z * s, k * axis.y * axis.y + c, k * axis.y * axis.z + axis.x * s),
		vec3(k * axis.x * axis.z + axis.y * s, k * axis.y * axis.z - axis.x * s, k * axis.z * axis.z + c));
}
