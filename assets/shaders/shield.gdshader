shader_type spatial;
// Aegis dome: barely there until something hits it, then ripples spread from the impact.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 color : source_color = vec3(0.30, 0.72, 1.0);
uniform vec4 hits[8];          // xyz = direction from the dome center, w = clock at impact
uniform float now = 0.0;
uniform float power = 1.0;     // charge 0..1
uniform float up = 1.0;        // 0 while broken
varying vec3 dir;

float hex(vec2 p) {
	p.x *= 1.1547; p.y += mod(floor(p.x), 2.0) * 0.5;
	p = abs(mod(p, 1.0) - 0.5);
	return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0);
}
void vertex() { dir = normalize(VERTEX); }
void fragment() {
	vec3 d = normalize(dir);
	float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float fres = pow(edge, 3.0);
	vec2 uv = vec2(atan(d.z, d.x) * 9.5493, asin(clamp(d.y, -1.0, 1.0)) * 11.0);
	float cell = smoothstep(0.10, 0.0, hex(uv)) * smoothstep(0.98, 0.8, d.y);
	float wave = 0.0;
	for (int i = 0; i < 8; i++) {
		float age = now - hits[i].w;
		if (age < 0.0 || age > 1.1) continue;
		float ang = acos(clamp(dot(d, hits[i].xyz), -1.0, 1.0));
		float ring = exp(-pow((ang - age * 0.75) * 11.0, 2.0));
		float spot = exp(-ang * ang * 60.0) * 1.4;
		wave += (ring + spot) * (1.0 - age / 1.1);
	}
	// Bright seam where the dome meets the ground and buildings.
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float gap = abs(VERTEX.z - vp.z / vp.w);
	float seam = smoothstep(0.9, 0.0, gap);
	float low = mix(1.6, 1.0, power);
	float a = fres * 0.26 + cell * (0.035 + fres * 0.22 + wave * 0.9) + wave * 0.30 + seam * 0.35;
	ALBEDO = mix(vec3(1.0, 0.45, 0.3), color, smoothstep(0.0, 0.35, power)) * low;
	ALPHA = clamp(a * up, 0.0, 0.9);
}
