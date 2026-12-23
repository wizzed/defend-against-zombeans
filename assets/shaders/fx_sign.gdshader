shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Small signs over heads. INSTANCE_CUSTOM.w: 0 "!" just woke up, 1 "z" sleeps. Instance basis: x.x size, y velocity.
varying vec4 tone;
varying flat float kind;
float seg(vec2 p, vec2 a, vec2 b, float w) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - w; }
void vertex() {
	float t = now - INSTANCE_CUSTOM.x; float age = t / INSTANCE_CUSTOM.z; vec3 o = MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * t; kind = INSTANCE_CUSTOM.w;
	float dist = distance(CAMERA_POSITION_WORLD, o);
	// Never smaller than a finger's width at arm's length, or nobody at 60 m would have one.
	float s = max(MODEL_MATRIX[0].x, dist * (kind < 0.5 ? 0.020 : 0.008));
	float pop = kind < 0.5 ? min(1.0, t / 0.09) * (1.0 + 0.6 * exp(-t * 9.0)) : smoothstep(0.0, 0.25, age);
	if (age < 0.0 || age >= 1.0) pop = 0.0;
	vec2 q = (UV - 0.5) * vec2(1.0, -1.0) * s * 2.0 * pop;
	if (kind > 0.5) { float a = 0.3 * sin(t * 2.0 + INSTANCE_CUSTOM.y * 6.0); q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q; o.x += 0.2 * sin(t * 1.7 + INSTANCE_CUSTOM.y * 6.0); }
	VERTEX = (VIEW_MATRIX * vec4(o, 1.0)).xyz + vec3(q.x, q.y + (kind < 0.5 ? s * 0.8 : 0.0), 0.0);
	tone = vec4(COLOR.rgb, 1.0 - smoothstep(0.7, 1.0, age));
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0); float d;
	if (kind < 0.5) d = min(seg(p, vec2(0.0, 0.62), vec2(0.0, -0.08), mix(0.10, 0.20, smoothstep(-0.2, 0.7, p.y))), length(p - vec2(0.0, -0.56)) - 0.17);
	else d = min(min(seg(p, vec2(-0.4, 0.42), vec2(0.4, 0.42), 0.11), seg(p, vec2(0.4, 0.42), vec2(-0.4, -0.42), 0.11)), seg(p, vec2(-0.4, -0.42), vec2(0.4, -0.42), 0.11));
	ALBEDO = mix(tone.rgb, vec3(0.018, 0.011, 0.016), smoothstep(0.0, 0.05, d));
	ALPHA = smoothstep(0.17, 0.12, d) * tone.a * (kind < 0.5 ? 1.0 : 0.75);
}
