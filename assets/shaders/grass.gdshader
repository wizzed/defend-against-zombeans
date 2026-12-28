shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// One MultiMesh follows the camera: each blade wraps around it inside a `span` meter tile,
// so the whole valley has dense grass for the price of one patch and no CPU work.
#include "res://assets/shaders/ground_common.gdshaderinc"
uniform float span = 80.0;
uniform vec3 eye = vec3(0.0);
uniform bool flower = false;
varying vec3 tone;
varying float lit;   // By the cracks of boss time

void vertex() {
	vec2 w = INSTANCE_CUSTOM.xy * span;
	w = mod(w - eye.xz + span * 0.5, span) - span * 0.5 + eye.xz;
	if (distance(w, eye.xz) > span * 0.49) VERTEX = vec3(0.0, -50.0, 0.0);
	else {
	float big = textureLod(paint_tex, w / 163.0, 3.0).r;
	vec2 q = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819)) * w;
	vec4 md = textureLod(paint_tex, q / 47.0, 3.0);
	Zones z = zones(w, big, md.r);
	float rnd = INSTANCE_CUSTOM.z;
	float keep = (1.0 - z.path) * (1.0 - smoothstep(0.30, 0.62, z.plaza)) * (1.0 - step(0.12, claimed(w)));
	keep *= step(z.needles * 0.75, rnd) * step(z.rust * 0.86, rnd) * (1.0 - step(0.35, z.scorch));
	keep *= step(z.danger * 0.9 - 0.12, rnd);
	float patchy = smoothstep(0.25, 0.75, md.r * 0.6 + big * 0.4);
	float size = keep;
	if (flower) size *= step(0.56, textureLod(paint_tex, w / 31.0 + 0.6, 2.0).r) * (1.0 - z.pine * 0.8) * step(z.rust, 0.2);
	else size *= mix(0.65, 1.25, patchy) * mix(0.75, 1.25, INSTANCE_CUSTOM.w);
	float dist = distance(w, eye.xz);
	size *= 1.0 - smoothstep(span * 0.36, span * 0.49, dist);
	lit = 0.0; size *= 1.0 - lava_at(w) * step(0.001, lava);
	if (omen > 0.0) {
		// No blade stands in a crack, and those beside it catch its light.
		float crack = textureLod(paint_tex, w / 24.0, 1.0).a; float rip = omen_at(w, big * 0.5 + md.r * 0.5);
		size *= 1.0 - rip * (1.0 - smoothstep(0.06, 0.18, crack)); lit = rip * (1.0 - smoothstep(0.12, 0.42, crack)) * omen_swell(w);
	}
	float tread = trodden(w); size *= 1.0 - tread * step(rnd, 0.7) * 0.8;
	float yaw = rnd * 40.0;
	vec3 v = VERTEX * size;
	v.xz = mat2(vec2(cos(yaw), sin(yaw)), vec2(-sin(yaw), cos(yaw))) * v.xz;
	float gust = textureLod(paint_tex, w / 60.0 + TIME * vec2(0.045, 0.02), 3.0).r;
	float bend = VERTEX.y * VERTEX.y * size;
	v.x += bend * ((gust - 0.35) * 1.9 + sin(TIME * 3.1 + w.x * 0.8 + w.y) * 0.16);
	v.z += bend * ((gust - 0.5) * 0.8 + cos(TIME * 2.6 + w.y * 0.9) * 0.12);
	// Blades part around the viewer's feet.
	v.y *= 1.0 - 0.65 * tread; v.xz *= 1.0 + 0.5 * tread;
	vec2 away = w - eye.xz; float near = 1.0 - smoothstep(0.2, 1.1, length(away));
	v.xz += normalize(away + 0.001) * near * bend * 1.4; v.y *= 1.0 - near * 0.5;
	VERTEX = v + vec3(w.x, ground_h(w) - 0.02, w.y);
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + vec3(v.x, 0.0, v.z) * 0.25);
	vec3 g = grass_color(z);
	g = mix(g, vec3(0.40, 0.30, 0.13), smoothstep(0.3, 0.9, z.rust));
	g = mix(g, vec3(0.30, 0.22, 0.10), tread * 0.6);
	g = mix(g, vec3(0.150, 0.105, 0.075), smoothstep(0.02, 0.75, z.danger) * 0.8);
	float up = clamp(VERTEX.y - ground_h(w), 0.0, 1.0) / 0.42;
	tone = flower ? COLOR.rgb : g * mix(0.86, 1.65, clamp(up, 0.0, 1.0)) * mix(0.9, 1.12, INSTANCE_CUSTOM.w);
	if (size < 0.02) VERTEX = vec3(0.0, -50.0, 0.0);
	}
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = grade(tone);
	ROUGHNESS = 0.95;
	BACKLIGHT = ALBEDO * 0.35;
	EMISSION = omen_col * lit * 0.35;
}
