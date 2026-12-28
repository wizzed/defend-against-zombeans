shader_type spatial;
// Covers a little of what is behind it: a pile of flashes ends up as bright as one, in its own colour, instead of white.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Camera-facing star pops and glints. INSTANCE_CUSTOM.w: 0 star flash, 1 slow twinkle, 2 soft glow.
varying vec4 tone;
varying vec3 world;
varying flat vec3 info;
void vertex() {
	float age = (now - INSTANCE_CUSTOM.x) / INSTANCE_CUSTOM.z; float s = MODEL_MATRIX[0].x; vec3 o = MODEL_MATRIX[3].xyz;
	// However big or near the blast, its flash covers no more of the view than this. One right before you used to paint all of it.
	s = min(s, length(CAMERA_POSITION_WORLD - o) * 0.16);
	float mode = INSTANCE_CUSTOM.w;
	float env = mode > 0.5 && mode < 1.5 ? sin(clamp(age, 0.0, 1.0) * 3.1416) : smoothstep(-0.15, 0.12, age) * (1.0 - smoothstep(0.25, 1.0, age));
	if (age < 0.0 || age >= 1.0) env = 0.0;
	float a = INSTANCE_CUSTOM.y * 6.28 + (mode > 0.5 ? age * 1.2 : age * 0.5);
	vec2 q = (UV - 0.5) * 2.0; q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q * s * (mode > 1.5 ? 0.6 + 0.4 * env : env);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - o);
	VERTEX = (VIEW_MATRIX * vec4(o + to_eye * min(s * (mode > 1.5 ? 0.9 : 0.4), length(CAMERA_POSITION_WORLD - o) * 0.4), 1.0)).xyz + vec3(q, 0.0);
	world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tone = vec4(COLOR.rgb, env); info = vec3(mode, INSTANCE_CUSTOM.y, s / max(0.1, length(CAMERA_POSITION_WORLD - o)));
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p); float a = atan(p.y, p.x);
	float points = info.x > 0.5 ? 2.0 : 4.0 + floor(info.y * 3.0);
	// Straight-edged toy star: 1 at a tip, 0 in the notch between two tips.
	float ray = abs(fract(a / 6.28318 * points) * 2.0 - 1.0);
	float star = info.x > 0.5 ? smoothstep(0.10, 0.0, abs(p.x) * abs(p.y) * 6.0 + r * 0.09 - 0.02) * (1.0 - r) : smoothstep(0.04, 0.0, r - 0.94 * 0.36 / mix(1.0, 0.36, pow(ray, 1.35)));
	float core = smoothstep(0.42, 0.10, r * (1.0 + 0.4 * (1.0 - ray)));
	float halo = pow(max(0.0, 1.0 - r), 2.5);
	vec3 c = tone.rgb * star * 1.25 + mix(tone.rgb, vec3(1.0), 0.22) * core * 0.8 + tone.rgb * halo * 0.3;
	float cover = max(star, core) * 0.75 + halo * 0.2;
	if (info.x > 1.5) { c = tone.rgb * halo * 1.1; cover = halo * 0.5; }
	// Melt into the ground instead of being cut by it.
	float k = smoothstep(0.0, info.x > 1.5 ? 1.2 : 0.35, world.y - ground_h(world.xz)) * tone.a * lane(SCREEN_UV, VIEWPORT_SIZE, info.z);
	ALBEDO = c * k; ALPHA = clamp(cover * k, 0.0, 1.0);
}
