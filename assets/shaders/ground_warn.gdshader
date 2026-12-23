shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_common.gdshaderinc"
// "This will hurt here, soon." A lane or a disc that hugs the land. World space: the node's own transform is ignored.
// lane: UV.x along 0..1, UV.y across 0..1. disc: UV.x angle 0..1, UV.y radius 0..1.
uniform bool disc = false;
uniform vec2 a = vec2(0.0);
uniform vec2 b = vec2(0.0);
uniform vec2 arc = vec2(0.0, 3.14159265); // a disc may be a slice: middle and half of its angle
uniform float width = 1.0;   // half width of a lane, radius of a disc
uniform float fill = 0.0;    // 1 = now
uniform float locked = 0.0;  // 1 = it follows you, moving will not help
uniform float power = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.2, 0.3);
varying vec2 q;
varying float along;
void vertex() {
	vec2 p;
	if (disc) { float t = arc.x + (UV.x * 2.0 - 1.0) * arc.y; p = a + vec2(cos(t), sin(t)) * UV.y * width; q = UV; along = 0.0; }
	else { vec2 d = b - a; float l = length(d); d /= max(l, 0.01); q = vec2(UV.x, UV.y * 2.0 - 1.0); p = a + d * l * UV.x + vec2(-d.y, d.x) * q.y * width; along = l * UV.x; }
	// Pulled a touch toward the eye, so slopes never swallow it.
	VERTEX = (VIEW_MATRIX * vec4(p.x, ground_h(p) + 0.12, p.y, 1.0)).xyz * 0.996;
}
void fragment() {
	float al; float hot;
	if (disc) {
		float rim = smoothstep(0.86, 0.91, q.y) * smoothstep(1.0, 0.96, q.y);
		// A slice has two more edges, as wide as the rim.
		if (arc.y < 3.1) rim = max(rim, smoothstep(0.09, 0.05, min(q.x, 1.0 - q.x) * 2.0 * arc.y * q.y));
		float inside = 1.0 - smoothstep(fill - 0.04, fill, q.y);
		float spikes = smoothstep(0.25, 0.4, abs(fract(q.x * 4.0 + TIME * 0.5) - 0.5)) * smoothstep(0.62, 0.68, q.y) * smoothstep(0.86, 0.8, q.y);
		hot = max(rim, spikes * locked); al = 0.16 + inside * 0.34 + hot * 0.75;
	} else {
		float y = abs(q.y); float edge = smoothstep(0.80, 0.92, y);
		float arrow = smoothstep(0.32, 0.42, abs(fract((along - (1.0 - y) * width) / max(width * 2.6, 1.6) - TIME * 1.6) - 0.5));
		float inside = 1.0 - smoothstep(fill - 0.01, fill, q.x);
		hot = max(edge, arrow * 0.65); al = (0.10 + inside * 0.34 + hot * 0.6) * smoothstep(0.0, 0.05, q.x);
	}
	float beat = 0.85 + 0.15 * sin(TIME * mix(9.0, 18.0, fill));
	ALBEDO = mix(tint, vec3(1.0, 0.92, 0.8), hot * 0.35 * fill) * (1.0 + hot * 0.9) * beat;
	ALPHA = clamp(al * power, 0.0, 0.92);
}
