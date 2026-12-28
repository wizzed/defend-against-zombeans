// Shared by the ground and the grass, so blades always match the soil they stand on.
// Keep path_offset() in step with Terrain.path_dist().
uniform sampler2D paint_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D height_tex : repeat_disable, filter_linear;
uniform sampler2D mask_tex : repeat_disable, filter_linear;   // r: ground claimed by buildings
uniform sampler2D tread_tex : repeat_disable, filter_linear, hint_default_black;   // r: trampled by the horde, from HordeFx
uniform vec4 path_phase = vec4(0.0);                          // +x, -x, +z, -z
uniform vec3 mood_tint = vec3(1.0);
uniform vec3 mood_grass = vec3(1.0);
uniform float mood_sat = 1.0;
uniform float ember = 1.0;
uniform sampler2D own_tex : repeat_disable, filter_linear;    // Metres beyond the border: r before, g after the last change (VillageLife)
uniform float own_mix = 1.0;
uniform float own_wave = 0.0;                                 // 1 while the border slides
uniform float village = 1.0;                                  // Town Hall level - 1, eased
uniform float danger_span = 90.0;                             // Metres from the border to the worst ground (SirenController.danger_at)
uniform float land_half = 256.0;                              // Half the grid in metres, see Land
uniform float longer = 0.0;                                   // Metres this canyon is longer than the small one, see Land.drawn()
uniform float valley = 238.0;                                 // Where the round valley ends
uniform sampler2D edge_tex : repeat_disable, filter_linear;   // The canyon's cliffs by distance north: r west, g east
uniform float omen = 0.0;                                     // Boss time: how far the cracks have come from the enemy's end, see BossOmen
uniform vec3 omen_col = vec3(1.0);
uniform float lava = 0.0;                                     // The last fight: how far south the land has turned to lava, see LavaLand
uniform bool ring_map = false;                                // The round valley, see docs/MAPS.md

float ground_h(vec2 p) { return textureLod(height_tex, ((p + land_half) * 0.5 + 0.5) / (land_half + 1.0), 0.0).r; }
float outside(vec2 p) { vec2 o = textureLod(own_tex, (p + land_half) / (land_half * 2.0), 0.0).rg; return mix(o.r, o.g, own_mix); }
float claimed(vec2 p) { return textureLod(mask_tex, (p + land_half) / (land_half * 2.0), 0.0).r; }
float trodden(vec2 p) { return smoothstep(0.08, 0.75, textureLod(tread_tex, (p + land_half) / (land_half * 2.0), 0.0).r); }
// The round valley was drawn for a rim at 238 m: distances as they were there.
float old_r(float r) { return r <= 60.0 ? r : 60.0 + (r - 60.0) * 178.0 / (valley - 60.0); }
float drawn(float n) { return n <= 30.0 ? n : n >= 118.0 + longer ? n - longer : 30.0 + (n - 30.0) / (1.0 + longer / 88.0); }
// Metres into the cliffs.
float cliffs(vec2 p) {
	if (ring_map) return length(p) - valley;
	vec2 e = textureLod(edge_tex, vec2(0.5, ((p.y + land_half) * 0.5 + 0.5) / (land_half + 1.0)), 0.0).rg;
	return max(max(p.x - e.g, e.r - p.x), max(-200.0 - longer - p.y, p.y - 42.0));
}
float path_offset(float a, float ph) {
	return (sin(a * 0.047 + ph) * 4.0 + sin(a * 0.021 + ph * 2.3) * 9.0) * smoothstep(14.0, 70.0, a);
}
// Signed lateral distance to the one road, which runs north from the plaza.
float path_lat(vec2 p) {
	if (ring_map) {
		float a = p.y - path_offset(abs(p.x), p.x > 0.0 ? path_phase.x : path_phase.y);
		float b = p.x - path_offset(abs(p.y), p.y > 0.0 ? path_phase.z : path_phase.w);
		return abs(a) < abs(b) ? a : b;
	}
	return p.y > 0.0 ? 99.0 : p.x - path_offset(-p.y, path_phase.w);
}
vec3 grade(vec3 c) { return max(vec3(0.0), mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, mood_sat)) * mood_tint; }

// How wide the cracks of boss time gape here, 0..1 (big: the widest paint, so they come in veins and not as a net): they run south from the enemy's end, and a slow swell of light follows them.
float omen_at(vec2 p, float big) {
	float top = ring_map ? valley : 200.0 + longer; float low = ring_map ? -valley : -44.0;
	float line = mix(top + 30.0, low - 30.0, omen);
	return smoothstep(line, line + 26.0, -p.y) * mix(0.55, 1.0, smoothstep(20.0, 120.0, -p.y)) * mix(0.22, 1.0, smoothstep(0.36, 0.56, big));
}
// 1 where the ground is lava. Same road from north to south as LavaLand._when().
float lava_at(vec2 p) {
	float top = ring_map ? valley : 200.0 + longer; float low = ring_map ? -valley : -42.0; float line = mix(top + 14.0, low - 14.0, lava);
	return smoothstep(line, line + 12.0, -p.y);
}
// The mesh keeps its old shape, the height texture has the new one.
vec3 lava_normal(vec2 p) { return normalize(vec3(ground_h(p - vec2(2.0, 0.0)) - ground_h(p + vec2(2.0, 0.0)), 4.0, ground_h(p - vec2(0.0, 2.0)) - ground_h(p + vec2(0.0, 2.0)))); }
// Dark crust and what runs through it. Orange, never red or gold and never bright in between: red circles must stand out on it.
void burn(vec2 p, float big, float mid, float dab, float crack, float crack2, float l, float bare, inout vec3 col, inout vec3 em) {
	vec3 crust = mix(vec3(0.030, 0.022, 0.028), vec3(0.105, 0.070, 0.068), dab) * (0.55 + 0.45 * smoothstep(0.0, 0.25, crack2));
	float hot = smoothstep(0.50, 0.70, big * 0.45 + mid * 0.55);
	float vein = 1.0 - smoothstep(0.02, 0.07 + 0.16 * hot, crack); float seep = 1.0 - smoothstep(0.0, 0.40, crack); float hair = 1.0 - smoothstep(0.01, 0.07, crack2);
	float breath = 0.80 + 0.20 * sin(TIME * 1.1 + big * 26.0 + p.y * 0.05);
	vec3 fire = mix(vec3(0.95, 0.13, 0.01), vec3(1.0, 0.36, 0.05), vein * hot) * (vein * (0.45 + 0.65 * hot) + seep * seep * 0.16 + hair * hot * 0.22) * breath;
	col = mix(col, crust, l); em = mix(em, fire * bare, l);
}
float omen_swell(vec2 p) { return 0.66 + 0.50 * pow(0.5 + 0.5 * sin(-p.y * 0.045 + TIME * 1.1), 5.0); }

struct Zones { float r; float plaza; float path; float pine; float rust; float scorch; float needles; float big; float mid; float own; float home; float eaten; float danger; };
Zones zones(vec2 p, float big, float mid) {
	Zones z; float r = old_r(length(p)); float north = ring_map ? r : drawn(-p.y); z.r = north; z.big = big; z.mid = mid;
	float w = (big - 0.5) * 26.0 + (mid - 0.5) * 9.0;
	float rr = north + w * (ring_map ? 1.0 : 0.6) * smoothstep(30.0, 60.0, north);
	// The plaza grows ring by ring with the Town Hall, then the main street gets its stones.
	float reach = 12.0 + village * 3.6;
	z.plaza = 1.0 - smoothstep(reach - 1.5, reach + 3.0, r + (mid - 0.5) * 7.0);
	float street = (1.0 - smoothstep(2.6, 4.2, abs(path_lat(p)) + (mid - 0.5) * 1.5)) * (1.0 - smoothstep(8.0, 11.0, r - village * 9.0));
	z.plaza = max(z.plaza, street * smoothstep(0.3, 1.0, village));
	float pw = 2.7 + (mid - 0.5) * 2.2;
	z.path = 1.0 - smoothstep(pw - 0.5, pw + 0.7, abs(path_lat(p)));
	z.pine = ring_map ? smoothstep(58.0, 74.0, rr) : smoothstep(50.0, 64.0, rr);
	z.rust = ring_map ? smoothstep(100.0, 117.0, rr) : smoothstep(82.0, 96.0, rr);
	z.scorch = ring_map ? smoothstep(154.0, 172.0, rr) : smoothstep(112.0, 128.0, rr);
	// Taken land heals; land beyond it is eaten by the blight, in fingers that reach for the village.
	z.own = outside(p) + (mid - 0.5) * 7.0; z.home = 1.0 - smoothstep(1.0, 7.0, z.own); z.danger = clamp(z.own / danger_span, 0.0, 1.0);
	float finger = textureLod(paint_tex, ring_map ? p / 90.0 : vec2(p.x / 58.0, p.y / 150.0), 2.0).r * 0.7 + mid * 0.3;
	float depth = ring_map ? smoothstep(34.0, 165.0, r) : smoothstep(24.0, 118.0, north);
	float eaten = smoothstep(-0.03, 0.17, finger - mix(0.63, 0.40, depth)) * step(28.0, r);
	z.eaten = eaten * (1.0 - z.scorch) * (1.0 - z.home); z.scorch = max(z.scorch, eaten * 0.95) * (1.0 - z.home);
	z.rust *= 1.0 - 0.72 * z.home; z.pine *= 1.0 - 0.45 * z.home;
	z.needles = z.pine * (1.0 - z.rust) * smoothstep(0.42, 0.62, big * 0.45 + mid * 0.55);
	return z;
}
vec3 grass_color(Zones z) {
	float t = smoothstep(0.25, 0.75, z.big * 0.6 + z.mid * 0.4);
	vec3 meadow = mix(vec3(0.105, 0.235, 0.060), vec3(0.235, 0.375, 0.085), t);
	vec3 pine = mix(vec3(0.055, 0.150, 0.075), vec3(0.120, 0.230, 0.075), t);
	return mix(meadow, pine, z.pine) * mood_grass;
}
