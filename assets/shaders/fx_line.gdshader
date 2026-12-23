shader_type spatial;
// Covers a little of what is behind it: a hundred beams on one giant stay a sheaf of coloured lines, not a white wall.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Camera-facing ribbons between two points: tracers, beams, rail spirals and lightning.
// Mesh: UV.x side 0..1, UV.y along 0..1, UV2.x layer. Instance basis: x.x width, z the full span vector.
uniform int style = 0;   // 0 tracer, 1 beam, 2 lightning
varying vec4 tone;
varying vec2 uvw;
varying flat float layer;
vec3 jag(float cell, float seed, vec3 a, vec3 b) { vec3 h = hash3(cell, seed) * 2.0 - 1.0; return a * h.x + b * h.y; }
void vertex() {
	float t = now - INSTANCE_CUSTOM.x; float age = t / INSTANCE_CUSTOM.z; float w = MODEL_MATRIX[0].x;
	vec3 o = MODEL_MATRIX[3].xyz; vec3 span = MODEL_MATRIX[2].xyz; float len = max(length(span), 0.01); vec3 d = span / len;
	float u = UV.y; float side = UV.x * 2.0 - 1.0; layer = UV2.x; float fade = 1.0;
	vec3 p1 = normalize(cross(d, abs(d.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0))); vec3 p2 = cross(d, p1);
	vec3 c;
	if (style == 0) {
		float streak = min(1.0, 7.0 / len); float head = age * (1.0 + streak);
		c = o + span * clamp(mix(head - streak, head, u), 0.0, 1.0);
		w *= mix(0.35, 1.0, u);
	} else if (style == 1) {
		c = o + span * u; fade = pow(1.0 - clamp(age, 0.0, 1.0), 1.5);
		if (layer > 0.5) {
			// Rail spiral: unwinds outward while it fades.
			float a = u * len * 3.6 + INSTANCE_CUSTOM.y * 6.28 - t * 9.0; float R = (0.16 + age * 0.55) * INSTANCE_CUSTOM.w;
			c += (p1 * cos(a) + p2 * sin(a)) * R; w = 0.07 * INSTANCE_CUSTOM.w; if (INSTANCE_CUSTOM.w < 0.01) w = 0.0;
		} else w *= 1.0 + 0.5 * exp(-age * 9.0) - age * 0.45;
	} else {
		// It jumps to a new shape once or twice and fades evenly. No flicker: hundreds of these are in the air at once.
		fade = 1.0 - smoothstep(0.35, 1.0, age);
		float frame = floor(t * 9.0); float env = sin(u * 3.1416);
		float amp = min(len * 0.13, 1.1) * (layer > 0.5 ? 1.7 : 1.0);
		c = o + span * u + jag(floor(u * 11.0 + 0.5) + layer * 31.0, INSTANCE_CUSTOM.y + frame * 0.173, p1, p2) * env * amp;
		if (layer > 0.5) { w *= 0.45; fade *= 0.7; }
	}
	vec3 eye = CAMERA_POSITION_WORLD - c;
	// Never thinner than about a pixel and a half, so distant fire still reads.
	w = w > 0.0 ? max(w, length(eye) * 0.0014) : 0.0;
	if (age < 0.0 || age >= 1.0) w = 0.0;
	VERTEX = (VIEW_MATRIX * vec4(c + normalize(cross(d, eye) + 0.0001) * side * w, 1.0)).xyz;
	// Fire from behind passes right by the camera: there it only covers what you are looking at. In a big fight all of it is thinner.
	fade *= mix(0.12, 1.0, smoothstep(3.0, 20.0, length(eye))) * (1.0 - 0.4 * aim);
	tone = vec4(COLOR.rgb, fade); uvw = vec2(side, u);
}
void fragment() {
	float x = abs(uvw.x); float core = smoothstep(0.45, 0.1, x); float edge = pow(max(0.0, 1.0 - x), 1.4);
	vec3 c = tone.rgb * edge * 0.9 + mix(tone.rgb, vec3(1.0), 0.45) * core * 1.15;
	float k = tone.a * lane(SCREEN_UV, VIEWPORT_SIZE, 1.0);
	if (style == 0) k *= smoothstep(0.0, 0.7, uvw.y);
	ALBEDO = c * k; ALPHA = clamp((edge * 0.3 + core * 0.5) * k, 0.0, 1.0);
}
