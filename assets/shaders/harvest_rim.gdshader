shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, skip_vertex_transform;
// A thin line of light around whatever can be harvested, see HarvestRim. The hull is blown up by a share of the screen, so the
// line stays as wide from afar, and it stands a little behind the thing: only the outline shows, never the edges inside.
uniform vec3 tint : source_color = vec3(1.0, 0.85, 0.5);
uniform float wide = 0.0042;    // share of the screen's height
uniform float back = 1.3;       // meters behind
varying float near;
void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL).xy;
	n /= max(length(n), 0.35);
	float d = max(length(v), 0.05);
	near = 1.0 - smoothstep(3.0, 7.0, d);
	// Thinner while it shrinks away, and gone in the distance.
	float w = wide * 2.0 * d / abs(PROJECTION_MATRIX[1][1]) * (1.0 + near * 0.35);
	w *= min(1.0, length(MODEL_MATRIX[0].xyz)) * (1.0 - smoothstep(85.0, 120.0, d));
	v.xy += n * max(w, 0.0);
	VERTEX = v * (1.0 + back / d);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() { ALBEDO = mix(tint * (0.86 + 0.14 * sin(TIME * 2.6)), vec3(1.0, 0.97, 0.88), near * 0.3); }
