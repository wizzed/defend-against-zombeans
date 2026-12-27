shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Hugs the terrain. Mesh: UV.x angle 0..1, UV.y radius 0..1. Basis x.x radius.
uniform bool ring = true;   // shockwave ring, else scorch mark
uniform bool steady = false; // a ring that hurts: even speed, its crest where the blow is, as wide and bright at the end as at the start
varying vec4 tone;
varying vec2 q;
varying float rr;
varying float seed;
varying float air;          // 1: hangs in the air, high enough to pass through somebody's eyes
void vertex() {
	float t = now - INSTANCE_CUSTOM.x; float age = t / INSTANCE_CUSTOM.z; vec3 o = MODEL_MATRIX[3].xyz; float R = MODEL_MATRIX[0].x;
	float a = UV.x * 6.2831; vec2 d = vec2(cos(a), sin(a)); float r; float lift = 0.05;
	seed = INSTANCE_CUSTOM.y; rr = UV.y;
	if (ring) {
		float e = 1.0 - pow(1.0 - clamp(age, 0.0, 1.0), 2.2); float w = min(R * 0.22, 3.2) * (1.0 - age * 0.6);
		if (steady) {
			w = min(2.6, R * age); r = max(0.0, R * age + 0.35 - w * (1.0 - UV.y));
			lift += sin(UV.y * 3.1416) * 0.65;
			tone = vec4(COLOR.rgb, smoothstep(0.0, 0.05, age));
		} else {
			r = max(0.0, R * e - w * (1.0 - UV.y));
			lift += sin(UV.y * 3.1416) * w * 0.32 * (1.0 - age);
			tone = vec4(COLOR.rgb, (1.0 - age) * smoothstep(0.0, 0.06, age));
		}
	} else {
		r = R * UV.y * (0.9 + 0.1 * smoothstep(0.0, 0.02, age));
		tone = vec4(COLOR.rgb, (1.0 - smoothstep(0.55, 1.0, age))); lift = 0.03 + 0.02 * seed;
	}
	if (age < 0.0 || age >= 1.0) r = 0.0;
	vec2 p = o.xz + d * r; float g = ground_h(p);
	// Pulses fired from a rooftop stay in the air, everything else follows the land.
	VERTEX = (VIEW_MATRIX * vec4(vec3(p.x, (ring ? max(g, o.y - 1.2) : g) + lift, p.y), 1.0)).xyz;
	air = ring && !steady ? smoothstep(1.4, 2.6, max(g, o.y - 1.2) - g) : 0.0;
	q = d * UV.y; UV2 = vec2(t, 0.0);
}
void fragment() {
	if (ring) {
		// The Siren's waves go right through the camera. Close up they thin out to nothing, or the whole screen turns yellow.
		float near = mix(1.0, smoothstep(7.0, 26.0, length(VERTEX)) * 0.6, air);
		float band = smoothstep(0.0, 0.75, rr) * smoothstep(1.0, 0.90, rr);
		float crest = smoothstep(0.62, 0.86, rr) * smoothstep(1.0, 0.92, rr);
		ALBEDO = tone.rgb * (1.0 + crest * 1.1) + vec3(crest * 0.12); ALPHA = clamp((band * 0.55 + crest * 0.45) * tone.a, 0.0, 1.0) * near;
	} else {
		float a = atan(q.y, q.x);
		float edge = 0.72 + 0.12 * sin(a * 5.0 + seed * 40.0) + 0.09 * sin(a * 9.0 - seed * 70.0) + 0.05 * sin(a * 17.0 + seed * 20.0);
		float m = smoothstep(edge, edge - 0.32, rr);
		float heat = exp(-UV2.x * 1.8) * smoothstep(0.55, 0.0, rr);
		// Only on ground one could stand on: over a ledge the mark would hang down the rock like a black curtain.
		float level = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
		ALBEDO = mix(vec3(0.085, 0.055, 0.040), tone.rgb, heat) + tone.rgb * heat * 1.6;
		ALPHA = m * tone.a * mix(0.26, 0.72, heat) * smoothstep(0.70, 0.88, level);
	}
}
