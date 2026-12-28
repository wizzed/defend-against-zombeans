shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// The ground for weak graphics chips. Same zones and colours as ground.gdshader, but what changes slowly is worked out at the
// corners of the mesh, and a pixel reads two or three textures, not fourteen.
#include "res://assets/shaders/ground_common.gdshaderinc"
uniform sampler2D cobble_tex : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying vec4 za;   // pine, rust, scorch, needles
varying vec4 zb;   // plaza, home, eaten, danger
varying vec4 zc;   // own, upland, steep, soil
varying vec3 green;

void vertex() {
	if (lava > 0.0) { VERTEX.y = ground_h(VERTEX.xz); NORMAL = lava_normal(VERTEX.xz); }
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 p = wp.xz;
	float big = textureLod(paint_tex, p / 163.0, 2.0).r; float mid = textureLod(paint_tex, mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819)) * p / 47.0, 2.0).r;
	Zones z = zones(p, big, mid);
	za = vec4(z.pine, z.rust, z.scorch, z.needles); zb = vec4(z.plaza, z.home, z.eaten, z.danger);
	float upland = smoothstep(2.0, 7.0, cliffs(p));
	zc = vec4(z.own, upland, smoothstep(0.80, 0.66, NORMAL.y), max(trodden(p) * (1.0 - z.scorch) * 0.62, claimed(p) * 0.75) * (1.0 - z.plaza) * (1.0 - upland));
	green = grass_color(z);
}

void fragment() {
	vec2 p = wp.xz; vec2 q = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819)) * p;
	vec4 b = texture(paint_tex, q / 47.0); vec4 c = texture(paint_tex, p / 13.0);
	// The edges of the cobbles and the road are sharper than the mesh is fine: these two per pixel.
	float lat = abs(path_lat(p)); float r = length(p); float reach = 12.0 + village * 3.6;
	float plaza = max(1.0 - smoothstep(reach - 1.5, reach + 3.0, r + (b.r - 0.5) * 7.0), (1.0 - smoothstep(2.6, 4.2, lat + (b.r - 0.5) * 1.5)) * (1.0 - smoothstep(8.0, 11.0, r - village * 9.0)) * smoothstep(0.3, 1.0, village));
	float dab = c.g * 0.55 + b.g * 0.45; vec3 n = vec3(0.0, 1.0, 0.0); vec3 em = vec3(0.0);
	vec3 grass = green * (0.78 + 0.46 * dab);
	vec3 col = mix(grass, mix(vec3(0.170, 0.090, 0.045), vec3(0.290, 0.150, 0.060), dab), za.w * (0.45 + 0.4 * step(0.38, dab)));
	col = mix(col, mix(vec3(0.165, 0.092, 0.062), vec3(0.335, 0.180, 0.098), dab), smoothstep(0.35, 0.65, za.y + (dab - 0.5) * 0.5));
	vec3 ash = mix(vec3(0.052, 0.039, 0.050), vec3(0.140, 0.100, 0.110), dab);
	float so = smoothstep(0.35, 0.65, za.z + (dab - 0.5) * 0.5); col = mix(col, ash, so);
	col = mix(col, vec3(0.150, 0.070, 0.135) * (0.55 + 0.7 * dab), zb.z * so * 0.55);
	col = mix(col, vec3(0.235, 0.165, 0.060) * (0.6 + 0.8 * dab), smoothstep(0.04, 0.25, zb.z) * (1.0 - so) * 0.75);
	// Cracks only where there are any.
	if (zb.w > 0.02) {
		float open = smoothstep(0.0, 0.22, zb.w * 1.12 - 0.10 - (1.0 - zb.w) * b.r * 0.62) * (1.0 - zb.y) * (1.0 - 0.72 * smoothstep(35.0, 100.0, length(VERTEX)));
		float rift = texture(paint_tex, q / 19.0 + 0.13).a; float line = 1.0 - smoothstep(0.03, 0.05 + 0.13 * zb.w, rift); float gape = 1.0 - smoothstep(0.02, 0.42, rift);
		col *= 1.0 - zb.w * 0.55; col = mix(col, vec3(0.050, 0.026, 0.040), open * gape * 0.6);
		em = vec3(1.0, 0.07, 0.13) * open * (line * (0.25 + 2.0 * zb.w * zb.w) + gape * gape * 0.65 * zb.w * zb.w) * 0.8;
	}
	float seam = (1.0 - smoothstep(0.0, 5.0, abs(zc.x))) * own_wave; col = mix(col, vec3(0.45, 0.62, 0.12), seam * 0.7); em += vec3(0.30, 0.48, 0.06) * seam;
	vec3 dirt = mix(vec3(0.270, 0.170, 0.095), vec3(0.430, 0.295, 0.165), dab); dirt = mix(dirt, vec3(0.50, 0.42, 0.33) * (0.7 + 0.4 * c.b), smoothstep(0.1, 0.4, c.b) * 0.8);
	float pw = 2.7 + (b.r - 0.5) * 2.2; float path = 1.0 - smoothstep(pw - 0.5, pw + 0.7, lat);
	col = mix(col, mix(dirt, ash * 1.7 + 0.015, so), smoothstep(0.3, 0.7, path + (dab - 0.5) * 0.35) * (1.0 - plaza));
	if (plaza > 0.0) {
		vec4 s = texture(cobble_tex, p / 9.0); float on = smoothstep(0.0, 0.12, plaza * 1.25 - 0.25 - (s.a - 0.1) * 0.55);
		vec3 tone = mix(vec3(0.38, 0.305, 0.245), vec3(0.68, 0.585, 0.47), s.a); tone = mix(tone, vec3(0.50, 0.33, 0.25), step(0.86, s.a) * 0.55);
		vec3 soil = mix(grass, dirt, clamp(plaza * 1.6, 0.0, 1.0) * smoothstep(0.35, 0.6, dab + plaza - 0.3));
		col = mix(mix(soil, mix(vec3(0.20, 0.135, 0.085), grass * 0.8, smoothstep(0.4, 0.62, b.r)), on), tone, smoothstep(0.25, 0.7, s.b * on));
		vec2 nn = (s.rg * 2.0 - 1.0) * on; n = normalize(vec3(nn.x * 0.75, 1.0, nn.y * 0.75));
	}
	col = mix(col, mix(vec3(0.075, 0.150, 0.060), vec3(0.175, 0.265, 0.085), dab) * mood_grass, zc.y);
	col = mix(col, mix(vec3(0.200, 0.150, 0.145), vec3(0.370, 0.290, 0.250), dab), zc.z); em *= (1.0 - zc.y) * (1.0 - zc.z);
	col = mix(col, dirt * 0.75, zc.w);
	if (omen > 0.0) {
		float crack = texture(paint_tex, p / 24.0).a; float rip = omen_at(p, b.r) * (1.0 - zc.y) * (1.0 - zc.z); float wide = 1.0 - smoothstep(0.02, 0.34, crack);
		col = mix(col, vec3(0.020, 0.020, 0.045), wide * rip * 0.7 * (1.0 - plaza));
		em = em * (1.0 - rip * 0.7) + omen_col * (1.0 - smoothstep(0.03, 0.13, crack) + wide * wide * 0.30) * rip * omen_swell(p) * mix(1.45, 0.55, plaza) * (1.0 - 0.6 * smoothstep(40.0, 150.0, length(VERTEX)));
	}
	if (lava > 0.0) burn(p, b.g, b.r, dab, texture(paint_tex, p / 24.0).a, 0.3, lava_at(p) * (1.0 - zc.y), (1.0 - 0.85 * zc.w) * (1.0 - 0.45 * smoothstep(50.0, 160.0, length(VERTEX))), col, em);
	ALBEDO = grade(col); EMISSION = em; ROUGHNESS = 0.95;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n, 0.0)).xyz, step(0.001, plaza)));
}
