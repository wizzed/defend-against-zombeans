shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Where the last boss notices people. A still, pale light on the land with a soft edge: information, not a warning. Nothing in
// it beats, fills up or runs, and it is neither red nor gold, because those two mean "move" (ground_warn.gdshader).
// World space, the node's own transform is ignored. UV.x angle 0..1, UV.y radius 0..1.
uniform vec2 at = vec2(0.0);
uniform vec2 arc = vec2(0.0, 0.6); // middle and half of its angle
uniform float reach = 50.0;
uniform float power = 0.0;
uniform vec3 tint : source_color = vec3(0.86, 0.80, 1.0);
varying vec2 q;
void vertex() {
	float t = arc.x + (UV.x * 2.0 - 1.0) * arc.y; vec2 p = at + vec2(cos(t), sin(t)) * UV.y * reach; q = UV;
	VERTEX = (VIEW_MATRIX * vec4(p.x, ground_h(p) + 0.10, p.y, 1.0)).xyz * 0.997;
}
void fragment() {
	// Metres to the nearest edge: the far rim, and the two sides as long as it is a slice.
	float edge = (1.0 - q.y) * reach;
	if (arc.y < 3.1) edge = min(edge, min(q.x, 1.0 - q.x) * 2.0 * arc.y * q.y * reach);
	float line = smoothstep(0.0, 0.15, edge) * (1.0 - smoothstep(0.45, 0.75, edge));
	float glow = exp(-edge * 0.28);
	ALBEDO = tint;
	ALPHA = clamp((0.05 + glow * 0.13 + line * 0.34) * smoothstep(0.10, 0.22, q.y) * power, 0.0, 0.6);
}
