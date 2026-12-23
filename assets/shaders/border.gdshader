shader_type spatial;
// Build Border and range rings. UV.x = meters along the line, UV.y = -1..1 across the ground band.
// UV2.y = 1 on the light curtain, UV2.x = its height 0..1.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
uniform float energy = 0.5;
uniform float heat = 0.0;                       // 0 calm green, 0.5 amber, 1 siren red
uniform vec3 tint : source_color = vec3(1.0);   // used when custom_tint is on
uniform bool custom_tint = false;
uniform float cover = 0.0;                      // 0 = pure light, 1 = paint that also reads on bright grass
uniform float dash = 1.0;                       // 0 = solid line
uniform float curtain = 1.0;                    // strength of the light standing on the line: what shows above the grass

vec3 ramp(float h) {
	vec3 calm = vec3(0.62, 0.92, 0.42), warm = vec3(1.0, 0.70, 0.20), hot = vec3(1.0, 0.20, 0.10);
	return h < 0.5 ? mix(calm, warm, h * 2.0) : mix(warm, hot, h * 2.0 - 1.0);
}
void fragment() {
	vec3 c = custom_tint ? tint : ramp(heat);
	float beat = 0.5 + 0.5 * sin(TIME * mix(1.4, 5.5, heat) - UV.x * 0.05);
	float a;
	if (UV2.y > 0.5) {
		float f = 1.0 - UV2.x;
		a = f * f * f * (0.10 + 0.22 * heat) * (0.6 + 0.4 * beat);
		a *= (0.75 + 0.25 * sin(UV.x * 1.7 + TIME * 1.3)) * curtain;
	} else {
		float across = abs(UV.y);
		float core = smoothstep(0.32, 0.12, across);
		float glow = pow(1.0 - across, 2.5) * 0.45;
		// Marching dashes, like a chalk line that breathes.
		float d = smoothstep(0.42, 0.5, abs(fract(UV.x * 0.4 - TIME * 0.12) - 0.5) + 0.22);
		a = core * mix(1.0, 0.45 + 0.55 * d, dash) + glow * (0.6 + 0.4 * beat);
	}
	float dist = length(VERTEX);
	a *= smoothstep(260.0, 60.0, dist);
	a = clamp(a, 0.0, 1.0);
	ALBEDO = c * energy * (0.85 + 0.35 * beat * heat) * a;
	ALPHA = a * cover;
}
