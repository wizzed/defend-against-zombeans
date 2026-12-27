shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, skip_vertex_transform, vertex_lighting, shadows_disabled;
// The horde from 90 m on: <id>_far, a dozen triangles cut out like a paper doll, always facing the camera. Everything happens per corner.
// Same data per instance, colours and signals as zombie_body.gdshaderinc; keep the two in step. Only moves one can see at five pixels are left:
// hopping, waddling, leaping, flying out of the portal, falling over.
uniform float alpha = 1.0;
uniform float ticks = 1.0;
uniform float asleep = 0.0;
uniform float height = 1.7;
uniform float wide = 0.5;             // half the body's width
uniform float stride = 9.0;
uniform vec3 tier_color : source_color = vec3(0.5, 0.8, 0.3);
uniform float pace = 0.12;
uniform vec2 toss = vec2(4.0, 1.0);
uniform vec3 var_a : source_color = vec3(1.0);
uniform float leaps = 0.0;
uniform float rise_step = 0.03;
uniform float dig_from = -1e6;
uniform float gloom = 0.0;
uniform float blink = 1.0;
uniform float chill = 0.65;
uniform float repaint = 0.0;
uniform vec3 gate_at[7];              // the portals from west to east: x, metres above the hill, z
uniform float gate_side = 1.0;        // portals on either side of the middle one
uniform float gate_step = 28.0;       // metres between the lanes below them
varying vec3 glow;

void vertex() {
	int part = int(UV.x * 16.0);
	vec3 base = MODEL_MATRIX[3].xyz; float size = length(vec2(MODEL_MATRIX[2].x, MODEL_MATRIX[0].x)); float tall = MODEL_MATRIX[1].y;
	vec4 inst = INSTANCE_CUSTOM + vec4(MODEL_MATRIX[0].y, MODEL_MATRIX[2].y, MODEL_MATRIX[1].x, MODEL_MATRIX[1].z);
	int bits = int(inst.w); bool lava = (bits & 96) == 96; float calm = (bits & 256) != 0 ? 0.0 : asleep; float woke = asleep - calm;
	float flash = fract(inst.w); float ph = fract(inst.z) * 6.2831; float left = floor(inst.z) / 1000.0;
	float dying = (bits & 128) != 0 ? flash : 0.0;
	float k = left > 0.0 ? clamp(1.0 - left - (1.0 - alpha) * rise_step, 0.0, 1.0) : 1.0;
	float step_len = length(inst.xy) / ticks; float moving = clamp(step_len * 14.0, 0.0, 1.0) * (1.0 - 0.5 * calm); float rush = smoothstep(1.12, 1.42, step_len / pace) * (1.0 - calm);
	float w = mix(TIME * stride + ph, TIME * stride * 1.7 + ph * 3.0, step(0.5, rush)); float sw = sin(w);
	vec3 v = VERTEX; float gear = (part == 8 || part == 9) ? 1.0 : 0.0;
	if (part == 8 && ((bits & 32) == 0 || lava) || part == 9 && ((bits & 64) == 0 || lava)) v = vec3(0.0, height * 0.5, 0.0);
	// Arms: up in a stampede, half up on a march, hanging while asleep.
	if (part == 1 || part == 2) v.y += height * mix(0.1, 0.32, k < 1.0 ? 1.0 : rush) * (1.0 - calm);
	v *= 1.0 + 0.45 * gear;
	vec3 n = normalize(vec3(v.x / wide * 0.8, v.y / height * 1.3 - 0.5, 0.75));
	v.x += v.y * sw * mix(0.11, 0.17, rush) * moving; v.y *= 1.0 - 0.13 * calm;
	v.y += abs(sw) * mix(0.07, 0.20, rush) * moving;
	if ((bits & 32) != 0 && !lava) v.y += leaps * (1.0 - calm) * moving * abs(sin(w * 0.5)) * 0.95;
	v *= (1.0 - smoothstep(0.55, 1.0, dying)) * vec3(1.0, 1.0 - 0.7 * dying, 1.0);
	vec3 shift = vec3(0.0); float fresh = 0.0;
	if (k < 1.0 && dying <= 0.0) {
		if (base.z > dig_from) v.y -= (1.0 - smoothstep(0.0, 0.85, k)) * height * 1.2;
		else {
			float late = fract(ph * 3.7) * 0.24; float fly = toss.x > 0.1 ? clamp((k - late) / (0.76 - late), 0.0, 1.0) : k;
			vec3 gate = gate_at[int(clamp(round(base.x / gate_step), -gate_side, gate_side) + gate_side)]; vec3 from = vec3(gate.x + clamp((base.x - gate.x) * 0.45, -6.5, 6.5), base.y + gate.y + (toss.x > 0.1 ? 1.4 : 0.0), gate.z);
			float turn = -6.2831 * toss.y * fly; v.y = height * 0.5 + (v.y - height * 0.5) * cos(turn); v *= smoothstep(-0.02, 0.3, fly);
			shift = (from - base) * (1.0 - fly) + vec3(0.0, 4.0 * toss.x * (0.65 + 0.7 * fract(ph * 5.3)) * fly * (1.0 - fly), 0.0);
			fresh = 1.0 - smoothstep(0.1, 0.95, fly);
		}
	}
	// Upright and turned to the camera; seen from above it leans back, so there is always a body to see.
	base.xz += inst.xy * (alpha - 1.0); base += shift;
	vec3 to = CAMERA_POSITION_WORLD - base; float flat_d = max(length(to.xz), 0.001); vec2 f = to.xz / flat_d; float steep = clamp(to.y / length(to), 0.0, 1.0);
	vec3 side = vec3(-f.y, 0.0, f.x); vec3 face = vec3(f.x, 0.0, f.y);
	vec3 wp = base + side * (v.x * size) + vec3(0.0, v.y * tall, 0.0) - face * (v.z * size + (v.y / height - 0.5) * 2.0 * wide * size * steep);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (side * n.x + vec3(0.0, n.y + steep * 0.6, 0.0) + face * n.z));

	vec3 c = COLOR.rgb; float emit = UV.y; vec3 em = c * emit * 4.2; vec3 flat_c = lava ? vec3(1.0, 0.13, 0.006) : (bits & 32) != 0 ? var_a : tier_color;
	float skin = (1.0 - gear) * (1.0 - step(0.05, emit)); float lum = smoothstep(0.0, 0.35, dot(c, vec3(0.333)));
	c = mix(c, flat_c * (0.12 + 0.88 * lum), skin * ((bits & 32) != 0 ? 0.80 : max(0.42, 0.85 * repaint)));
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(0.80, 0.92, 1.15), 0.62 * calm) * (1.0 - 0.52 * calm); em *= 1.0 - 0.9 * calm;
	if (lava) { c = vec3(0.45, 0.06, 0.01); em = vec3(0.55, 0.07, 0.003); }
	else if ((bits & 64) != 0) { float p = step(0.0, sin(TIME * 11.0)); c = mix(c, vec3(1.0, 0.25, 0.03), 0.65); em += vec3(1.0, 0.22, 0.02) * p * 1.5; }
	if ((bits & 1) != 0) { c = mix(c, vec3(0.15, 0.06, 0.03), 0.45); em += vec3(1.0, 0.35, 0.05) * (0.35 + 0.25 * sin(TIME * 15.0 + ph)); }
	if ((bits & 2) != 0) { c = mix(c, vec3(0.93, 0.95, 0.96), chill * 0.35); }
	if ((bits & 4) != 0) { c = mix(c, vec3(0.6, 1.0, 0.1), 0.35); em += vec3(0.15, 0.3, 0.0); }
	// The outline's light, spread over the whole body: on a ball it covers an eighth.
	vec3 rim = flat_c * (0.72 + 0.45 * gloom) * (1.0 - calm) + vec3(2.2, 0.264, 1.21) * fresh;
	if ((bits & 16) != 0 && !lava) rim += flat_c * 1.5;
	// Elites have both bits: gold all round, and a pulse.
	if ((bits & 1536) == 1536) { float beat = 0.5 + 0.5 * sin(TIME * 4.0); c = mix(c, c * vec3(1.25, 0.95, 0.55) + vec3(0.10, 0.05, 0.0), 0.7); rim += vec3(1.5, 0.75, 0.08) * (0.75 + 0.55 * beat); }
	else if ((bits & 512) != 0) { c *= 0.78; rim += vec3(0.7, 0.294, 0.056) * (1.0 - calm); }
	else if ((bits & 1024) != 0) { c *= 0.55; rim += vec3(0.09, 0.3375, 0.75) * (1.0 - calm); }
	rim += woke * vec3(1.0, 0.62, 0.10) * (0.35 + 2.4 * flash * (1.0 - step(0.001, dying)));
	float hit = (dying > 0.0 ? max(0.0, 0.5 - dying * 2.0) : flash) * blink * 0.5;
	COLOR.rgb = mix(c, mix(flat_c, vec3(1.0, 0.94, 0.82), 0.5), hit * 0.42);
	glow = em + vec3(0.12, 0.10, 0.07) * hit + vec3(0.6, 0.072, 0.33) * fresh + woke * flat_c * 0.12 + rim * 0.13;
}

void fragment() { ALBEDO = COLOR.rgb; EMISSION = glow; ROUGHNESS = 0.8; }
