shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
#include "res://assets/shaders/ground_common.gdshaderinc"
uniform sampler2D cobble_tex : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	if (lava > 0.0) { VERTEX.y = ground_h(VERTEX.xz); NORMAL = lava_normal(VERTEX.xz); }
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL;
}

vec4 paint(vec2 uv) { return texture(paint_tex, uv); }

void fragment() {
	vec2 p = wp.xz;
	vec2 q = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819)) * p;
	vec4 a = paint(p / 163.0); vec4 b = paint(q / 47.0); vec4 c = paint(p / 13.0); vec4 d = paint(q / 5.3);
	Zones z = zones(p, a.r, b.r);
	// Two brush sizes, so strokes read up close and from the tower without a visible grid.
	float dab = c.g * 0.55 + b.g * 0.45;
	float fine = d.g;
	vec3 n = wn;
	vec3 em = vec3(0.0);

	vec3 grass = grass_color(z) * (0.72 + 0.42 * dab + 0.14 * fine);
	grass = mix(grass, vec3(0.36, 0.40, 0.10) * mood_grass, (1.0 - z.pine) * smoothstep(0.62, 0.9, dab) * 0.30);
	vec3 needles = mix(vec3(0.170, 0.090, 0.045), vec3(0.290, 0.150, 0.060), dab) * (0.85 + 0.3 * fine);
	vec3 col = mix(grass, needles, z.needles * (0.45 + 0.4 * step(0.38, dab)));

	// Ring 3: rusty yard dirt with oil stains and scrapes.
	vec3 rust = mix(vec3(0.165, 0.092, 0.062), vec3(0.335, 0.180, 0.098), smoothstep(0.2, 0.8, dab * 0.6 + b.r * 0.4));
	rust = mix(rust, vec3(0.30, 0.25, 0.20), smoothstep(0.55, 0.8, a.g) * 0.5);
	float oil = smoothstep(0.74, 0.82, paint(q / 29.0 + 0.37).r) * 0.75;
	rust = mix(rust, vec3(0.055, 0.045, 0.060), oil);
	col = mix(col, rust, smoothstep(0.35, 0.65, z.rust + (dab - 0.5) * 0.5));

	// Ring 4: ash crust with glowing cracks.
	float crack = paint(p / 24.0).a; float crack2 = paint(q / 9.0).a;
	vec3 ash = mix(vec3(0.058, 0.043, 0.056), vec3(0.150, 0.108, 0.118), dab * 0.7 + b.r * 0.3);
	float so = smoothstep(0.35, 0.65, z.scorch + (dab - 0.5) * 0.5);
	ash *= 0.55 + 0.45 * smoothstep(0.0, 0.22, crack2);
	float heat = smoothstep(0.42, 0.75, paint(q / 71.0 + 0.2).r) * so * (1.0 - z.path * 0.7);
	float glow = (1.0 - smoothstep(0.02, 0.15, crack)) * heat;
	float pulse = 0.75 + 0.25 * sin(TIME * 1.3 + a.r * 30.0);
	col = mix(col, ash, so);
	// The blight: bruised soil with sick veins, and a withered brown hem where it is still spreading.
	col = mix(col, vec3(0.150, 0.070, 0.135) * (0.55 + 0.7 * dab), z.eaten * so * 0.55);
	col = mix(col, vec3(0.235, 0.165, 0.060) * (0.6 + 0.8 * dab), smoothstep(0.04, 0.25, z.eaten) * (1.0 - so) * 0.75);
	em += vec3(0.75, 0.05, 0.28) * (1.0 - smoothstep(0.015, 0.09, crack)) * z.eaten * so * (1.0 - z.path) * (0.35 + 0.35 * pulse) * min(ember, 1.2);
	em += (vec3(1.0, 0.16, 0.02) * glow * 1.5 + vec3(0.42, 0.05, 0.01) * (1.0 - smoothstep(0.0, 0.5, crack)) * heat * 0.45) * pulse * ember;

	// The land says how much louder the Siren calls here: a first dark crack or two outside the border, more of the ground
	// open and glowing with every step, and hardly a dark patch left in front of the portal.
	float open = smoothstep(0.0, 0.22, z.danger * 1.12 - 0.10 - (1.0 - z.danger) * b.r * 0.62) * (1.0 - smoothstep(0.0, 1.0, z.home));
	float rift = paint(q / 19.0 + 0.13).a; float line = 1.0 - smoothstep(0.03, 0.05 + 0.13 * z.danger, rift); float gape = 1.0 - smoothstep(0.02, 0.42, rift);
	em *= mix(0.45, 1.1, z.danger);
	col *= 1.0 - z.danger * 0.55; col = mix(col, vec3(0.050, 0.026, 0.040), open * gape * 0.85);
	// Far off the lines run together into pink noise that hides the crowd: there they only glow a little.
	open *= 1.0 - 0.72 * smoothstep(35.0, 100.0, length(VERTEX));
	em += vec3(1.0, 0.07, 0.13) * open * (line * (0.25 + 2.0 * z.danger * z.danger) + gape * gape * 0.65 * z.danger * z.danger) * (0.8 + 0.2 * sin(TIME * 1.1 + a.r * 24.0));

	// A line of new green runs along the border while it moves.
	float seam = (1.0 - smoothstep(0.0, 5.0, abs(z.own))) * own_wave; col = mix(col, vec3(0.45, 0.62, 0.12), seam * 0.7); em += vec3(0.30, 0.48, 0.06) * seam;

	// Roads: packed dirt near home, broken asphalt with faded paint further out.
	float lat = path_lat(p);
	vec3 dirt = mix(vec3(0.270, 0.170, 0.095), vec3(0.430, 0.295, 0.165), dab * 0.7 + fine * 0.3);
	dirt *= 1.0 - 0.18 * smoothstep(0.75, 0.35, abs(abs(lat) - 1.15));
	dirt = mix(dirt, vec3(0.50, 0.42, 0.33) * (0.7 + 0.4 * c.b), smoothstep(0.1, 0.4, c.b) * 0.8);
	float road = smoothstep(54.0, 64.0, z.r - (ring_map ? 10.0 : 0.0) + (b.r - 0.5) * 20.0) * (1.0 - so);
	vec3 asphalt = mix(vec3(0.125, 0.115, 0.125), vec3(0.205, 0.190, 0.195), dab * 0.6 + fine * 0.4);
	asphalt *= 0.55 + 0.45 * smoothstep(0.03, 0.12, paint(p / 17.0).a);
	float along = abs(abs(p.x) > abs(p.y) ? p.x : p.y);
	float dash = smoothstep(0.22, 0.14, abs(lat)) * step(0.45, fract(along / 5.0)) * smoothstep(0.3, 0.5, dab);
	asphalt = mix(asphalt, vec3(0.62, 0.45, 0.13), dash * 0.8);
	vec3 track = mix(dirt, asphalt, road * smoothstep(0.30, 0.42, b.g * 0.5 + b.r * 0.5));
	track = mix(track, ash * 1.7 + 0.015, so);
	col = mix(col, track, smoothstep(0.3, 0.7, z.path + (dab - 0.5) * 0.35) * (1.0 - z.plaza));

	// Plaza cobbles. Whole stones drop out toward the edge instead of fading.
	if (z.plaza > 0.0) {
		vec4 s = texture(cobble_tex, p / 9.0);
		float on = smoothstep(0.0, 0.12, z.plaza * 1.25 - 0.25 - (s.a - 0.1) * 0.55);
		float stone = s.b * on;
		vec3 tone = mix(vec3(0.38, 0.305, 0.245), vec3(0.68, 0.585, 0.47), s.a);
		tone = mix(tone, vec3(0.50, 0.33, 0.25), step(0.86, s.a) * 0.55);
		tone *= 0.88 + 0.2 * fine;
		vec3 gap = mix(vec3(0.20, 0.135, 0.085), grass * 0.8, smoothstep(0.4, 0.62, b.r));
		vec3 soil = mix(grass, dirt, clamp(z.plaza * 1.6, 0.0, 1.0) * smoothstep(0.35, 0.6, dab + z.plaza - 0.3));
		col = mix(mix(soil, gap, on), tone, smoothstep(0.25, 0.7, stone));
		vec2 nn = (s.rg * 2.0 - 1.0) * on;
		n = normalize(n + vec3(nn.x, 0.0, nn.y) * 0.75);
	}

	// Cliffs and steep crater lips. The plateau above the cliffs follows the zones below, without the cracks.
	float upland = smoothstep(2.0, 7.0, cliffs(p));
	vec3 high = mix(vec3(0.075, 0.150, 0.060), vec3(0.175, 0.265, 0.085), dab) * mood_grass;
	if (!ring_map) { high = mix(high, vec3(0.200, 0.150, 0.085) * (0.6 + 0.7 * dab), smoothstep(84.0, 104.0, z.r + (b.r - 0.5) * 24.0)); high = mix(high, ash * 1.15, smoothstep(112.0, 134.0, z.r + (b.r - 0.5) * 30.0)); }
	col = mix(col, high, upland); em *= 1.0 - upland;
	float steep = smoothstep(0.80, 0.66, wn.y);
	vec3 rock = mix(vec3(0.200, 0.150, 0.145), vec3(0.370, 0.290, 0.250), smoothstep(0.35, 0.65, fract(wp.y * 0.16 + b.r * 0.9) * 0.6 + dab * 0.4));
	col = mix(col, rock, steep);
	em *= 1.0 - steep;
	// Boss time: the land splits open from the enemy's side, everywhere but on the cliffs.
	float rip = 0.0;
	if (omen > 0.0) {
		rip = omen_at(p, a.r * 0.5 + b.r * 0.5) * (1.0 - upland) * (1.0 - steep);
		float wide = 1.0 - smoothstep(0.02, 0.34, crack); float hot = 1.0 - smoothstep(0.03, 0.13, crack);
		col = mix(col, vec3(0.020, 0.020, 0.045), wide * rip * 0.8 * (1.0 - z.plaza));
		// Between the stones of the plaza the light seeps through the joints.
		float seep = z.plaza > 0.0 ? mix(hot + wide * wide * 0.30, (1.0 - smoothstep(0.15, 0.6, texture(cobble_tex, p / 9.0).b)) * wide * 1.3, z.plaza) : hot + wide * wide * 0.30;
		em = em * (1.0 - rip * 0.7) + omen_col * seep * rip * omen_swell(p) * 1.45 * (1.0 - 0.6 * smoothstep(40.0, 150.0, length(VERTEX)));
	}
	// A horde came this way.
	col = mix(col, dirt * (0.62 + 0.3 * fine), trodden(p) * (1.0 - so) * (1.0 - z.plaza) * (1.0 - upland) * 0.62);
	// Trampled soil under buildings.
	col = mix(col, dirt * 0.85, claimed(p) * (1.0 - z.plaza) * 0.75);

	if (lava > 0.0) burn(p, a.r, b.r, dab, crack, crack2, lava_at(p) * (1.0 - upland), (1.0 - 0.85 * claimed(p)) * (1.0 - 0.45 * smoothstep(50.0, 160.0, length(VERTEX))), col, em);

	ALBEDO = grade(col);
	EMISSION = em;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.95;
}
