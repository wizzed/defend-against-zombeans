// Mesh contract (see docs/CONTRACTS.md): COLOR = albedo, UV.x = (part + 0.5) / 16, UV.y = emission.
// Parts: 0 body, 1 arm L, 2 arm R, 3 foot L, 4 foot R, 5 angry face, 6 calm face, 7 always glowing,
//        8 variant A gear, 9 variant B gear.
// Per instance, twelve floats and nothing else (HordeView.pack): OpenGL squeezes INSTANCE_CUSTOM into half floats, which cannot hold the status.
//   They sit where a body that only turns about Y has zeros in its matrix: basis x.y and z.y = movement since the last picture,
//   y.x = phase + 1..1000 while arriving, y.z = status bits + flash (0..0.99). The menu uses a plain matrix and INSTANCE_CUSTOM; both are added up.
uniform float alpha = 1.0;       // 0..1 between the last two horde ticks
uniform float ticks = 1.0;         // how many ticks the movement below covers
uniform float asleep = 0.0;        // 1 = Relax Mode faces
uniform float height = 1.7;
uniform vec2 shoulder = vec2(0.5, 0.85);
uniform vec2 hip = vec2(0.22, 0.12);
uniform float stride = 9.0;
uniform vec3 tier_color : source_color = vec3(0.5, 0.8, 0.3);
// Set once by HordeFx.
uniform float pace = 0.12;            // metres per tick at a walk; well above it is a stampede
uniform vec2 toss = vec2(4.0, 1.0);   // out of the portal: height, flips
uniform vec3 tumble = vec3(0.0);      // running downhill: who, how often, rolls
uniform vec3 var_a : source_color = vec3(1.0);
uniform float leaps = 0.0;
uniform float rise_step = 0.03;
uniform float dig_from = -1e6;         // south of this they dig out of the ground, north of it they jump out of a portal
uniform float gloom = 0.0;            // 0 bright sky, 1 storm or boss sky: outlines glow more
uniform float blink = 1.0;            // how strong the hit flash is (the flash setting)
uniform float chill = 0.65;          // how white the cold turns them: less where colour is all that tells the tiers apart
uniform float repaint = 0.0;          // 1 = colourblind set: the whole skin takes tier_color
#ifdef DANCE
uniform float beat = 0.0;            // beats since the music began
#endif
uniform vec3 gate_at[7];              // the portals from west to east: x, metres above the hill, z
uniform float gate_side = 1.0;        // portals on either side of the middle one
uniform float gate_step = 28.0;       // metres between the lanes below them
varying vec3 glow;          // light of its own, and how much of it hugs the outline
varying vec3 edge;
#ifdef LENS
varying flat float close_by;
#endif

vec3 rot_x(vec3 p, float a) { float s = sin(a), c = cos(a); return vec3(p.x, c * p.y - s * p.z, s * p.y + c * p.z); }
vec3 rot_z(vec3 p, float a) { float s = sin(a), c = cos(a); return vec3(c * p.x - s * p.y, s * p.x + c * p.y, p.z); }

void vertex() {
	int part = int(UV.x * 16.0);
	vec3 base = MODEL_MATRIX[3].xyz; vec2 turned = vec2(MODEL_MATRIX[2].x, MODEL_MATRIX[0].x); float tall = MODEL_MATRIX[1].y;
	vec4 inst = INSTANCE_CUSTOM + vec4(MODEL_MATRIX[0].y, MODEL_MATRIX[2].y, MODEL_MATRIX[1].x, MODEL_MATRIX[1].z);
	int bits = int(inst.w); bool lava = (bits & 96) == 96; vec3 raw = VERTEX;  // Both variants at once: a Lava Bean, without gear.
	float calm = (bits & 256) != 0 ? 0.0 : asleep;  // One that noticed somebody outside is wide awake.
	float sleepy = calm; float woke = asleep - calm;  // Fast asleep; wide awake while the others sleep.
	float flash = fract(inst.w);
	float emit = UV.y;
	float ph = fract(inst.z) * 6.2831;
	float left = floor(inst.z) / 1000.0;
	float k = left > 0.0 ? clamp(1.0 - left - (1.0 - alpha) * rise_step, 0.0, 1.0) : 1.0;
	float step_len = length(inst.xy) / ticks;
	float moving = clamp(step_len * 14.0, 0.0, 1.0) * (1.0 - 0.5 * calm);
	float rush = smoothstep(1.12, 1.42, step_len / pace) * (1.0 - calm);
	if (lava) rush = (1.0 - calm) * smoothstep(0.2, 0.5, moving);  // Always flat out.
	float far = smoothstep(16.0, 60.0, distance(CAMERA_POSITION_WORLD, base));  // 0 close, 1 from 60 m: tiers must read as flat colour there
	float gear = (part == 8 || part == 9) ? 1.0 : 0.0; float fresh = 0.0;  // fresh: 1 as it leaves the portal, 0 once it has landed
	bool attack = (bits & 8) != 0;
	bool frozen = (bits & 2) != 0;
	float dying = (bits & 128) != 0 ? flash : 0.0;
	float t = TIME * (frozen ? 0.35 : 1.0);
	float w = t * stride + ph;
	float w2 = t * stride * 1.7 + ph * 3.0;
	// Two gaits crossfaded. Speeding one up instead would spin the legs, since its phase is TIME times the speed.
	float swing = mix(sin(w), sin(w2) * 1.55, rush) * moving;
	float panic = k < 1.0 ? 1.0 : rush;
	vec3 v = VERTEX; vec3 n = NORMAL;
	if (part == 1 || part == 2) {
		float sx = (part == 1) ? -1.0 : 1.0;
		vec3 piv = vec3(shoulder.x * sx, shoulder.y, 0.0);
		float a = attack ? 1.5 + sin(t * 14.0 + ph + sx) * 0.9 : mix(0.15, 1.35 + sin(w + sx) * 0.22, 1.0 - calm);
		// A stampede is not a drill: some wave both arms, some reach for you, some have lost control of one.
		float style = fract(ph * 1.7 + 0.13);
		float wild = style < 0.5 ? 2.65 + sin(w2 + sx * 1.6) * 0.55 : style < 0.78 ? 1.6 + sin(w2 * 0.7 + sx) * 0.3 : (sx > 0.0 ? 2.9 + sin(w2) * 0.4 : -0.7);
		if (!attack) a = mix(a, wild, panic);
#ifdef DANCE
		// Eight beats of both arms in the air, eight of one up and one down.
		if (beat > 0.0) a = fract(beat * 0.0625) < 0.5 ? 2.7 + sin(beat * 3.1416 + sx * 0.7) * 0.45 : 1.5 + sx * sin(beat * 3.1416) * 1.3;
#endif
		v = rot_x(v - piv, a) + piv; n = rot_x(n, a);
	} else if (part == 3 || part == 4) {
		float sx = (part == 3) ? -1.0 : 1.0;
		vec3 piv = vec3(hip.x * sx, hip.y + 0.15, 0.0);
		float a = swing * sx * 0.75;
#ifdef DANCE
		a = max(0.0, sx * sin(beat * 3.1416)) * 1.1;
#endif
		v = rot_x(v - piv, a) + piv;
		v.y += max(0.0, cos(w) * sx) * 0.14 * moving;
	} else {
		if (part == 5 && calm > 0.5) v = vec3(0.0, height * 0.5, 0.0);
		if (part == 6 && calm <= 0.5) v = vec3(0.0, height * 0.5, 0.0);
		if (part == 8 && ((bits & 32) == 0 || lava)) v = vec3(0.0, height * 0.5, 0.0);
		if (part == 9 && ((bits & 64) == 0 || lava)) v = vec3(0.0, height * 0.5, 0.0);
	}
	// Waddle, lean and squash.
	float roll = mix(sin(w) * 0.11, sin(w2) * 0.17, rush) * moving;
	float lean = (moving * 0.10 + rush * 0.40) * (1.0 - calm) + 0.24 * calm + (attack ? sin(t * 14.0 + ph) * 0.12 : 0.0);
#ifdef DANCE
	roll = sin(beat * 3.1416) * 0.24; lean = -0.05 * step(0.001, beat);
	{ float dip = 0.10 * abs(cos(beat * 3.1416)) * step(0.001, beat); v.y *= 1.0 - dip; v.xz *= 1.0 + dip * 0.6; }
#endif
	// Asleep on its feet: sagging, chin down, breathing slowly.
	v.y *= 1.0 - calm * (0.13 - 0.025 * sin(t * 1.3 + ph)); v.xz *= 1.0 + 0.05 * calm;
	v = rot_x(rot_z(v, roll), -lean); n = rot_x(rot_z(n, roll), -lean);
	v.y += mix(abs(sin(w)) * 0.07, abs(sin(w2)) * (lava ? 0.05 : 0.20), rush) * moving + sin(t * 2.0 + ph) * 0.015;
	// Wall-Leapers never walk. The bounce gives them away long before the boots do.
	if ((bits & 32) != 0 && !lava && !attack) v.y += leaps * (1.0 - calm) * moving * abs(sin(w * 0.5)) * 0.95;
	// Special gear grows with distance, so a keg or a banner is still a keg or a banner at 60 m.
	v *= 1.0 + 0.45 * far * gear;
	vec3 mid = vec3(0.0, height * 0.5, 0.0);
	if (rush > 0.5 && !lava && k >= 1.0 && fract(ph * 2.3) < tumble.x) {
		float u = clamp(fract(TIME * 0.42 + ph) / max(tumble.y, 0.01), 0.0, 1.0);
		float turn = -6.2831 * tumble.z * u * u * (3.0 - 2.0 * u);
		v = rot_x(v - mid, turn) + mid; n = rot_x(n, turn); v.y += sin(u * 3.1416) * 0.45;
	}
	float sq = 1.0 + flash * 0.12 * (1.0 - step(0.001, dying));
	v.xz *= sq; v.y /= sq;
	if (dying > 0.0) {
		v = rot_x(v, dying * 1.7);
		v *= 1.0 - smoothstep(0.55, 1.0, dying);
	}
	vec3 shift = vec3(0.0);
	if (k < 1.0 && dying <= 0.0) {
		if (base.z > dig_from) {
			// Hands first, then a wriggle.
			v = rot_z(v, sin(TIME * 11.0 + ph) * 0.22 * (1.0 - k)); v.y -= (1.0 - smoothstep(0.0, 0.85, k)) * height * 1.2;
		} else {
			// Spat out of the nearest gate, over the rank in front, onto its own spot.
			float late = fract(ph * 3.7) * 0.24;   // or a whole rank flies like one plank
			float fly = toss.x > 0.1 ? clamp((k - late) / (0.76 - late), 0.0, 1.0) : k;
			vec3 gate = gate_at[int(clamp(round(base.x / gate_step), -gate_side, gate_side) + gate_side)];
			vec3 from = vec3(gate.x + clamp((base.x - gate.x) * 0.45, -6.5, 6.5), base.y + gate.y + (toss.x > 0.1 ? 1.4 : 0.0), gate.z);
			float turn = -6.2831 * toss.y * fly;
			v = rot_x(v - mid, turn) + mid; n = rot_x(n, turn);
			v *= smoothstep(-0.02, 0.3, fly);
			float splat = sin(clamp((k - 0.76) / 0.24, 0.0, 1.0) * 3.1416) * step(0.1, toss.x);
			v.y *= 1.0 - 0.38 * splat; v.xz *= 1.0 + 0.26 * splat;
			shift = (from - base) * (1.0 - fly) + vec3(0.0, 4.0 * toss.x * (0.65 + 0.7 * fract(ph * 5.3)) * fly * (1.0 - fly), 0.0);
			fresh = 1.0 - smoothstep(0.1, 0.95, fly);
		}
	}
	// Placed by hand: cheaper than undoing the matrix again, and the matrix carries more than a place.
	vec3 wp = base + vec3(turned.y * v.x + turned.x * v.z, tall * v.y, turned.y * v.z - turned.x * v.x) + shift;
	wp.xz += inst.xy * (alpha - 1.0);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(turned.y * n.x + turned.x * n.z, n.y * length(turned), turned.y * n.z - turned.x * n.x));
#ifdef BALL
	// No screen door here: what comes too close shrinks instead, so a swarm never becomes a green wall.
	{ vec3 heart = base + shift + vec3(0.0, height * 0.5 * tall, 0.0); wp = mix(heart, wp, mix(0.3, 1.0, smoothstep(0.7, 2.2, distance(CAMERA_POSITION_WORLD.xz, heart.xz)))); VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz; }
#endif
#ifdef LENS
	close_by = step(distance(CAMERA_POSITION_WORLD, base + shift), height + 2.5);
#endif

	// The paint: worked out per corner, the colours are per corner anyway.
	vec3 c = COLOR.rgb;
	vec3 em = c * emit * (2.6 + far * 1.6);
	// Detail turns to noise with distance; the tier's own colour does not.
	vec3 flat_c = lava ? vec3(1.0, 0.26, 0.02) : (bits & 32) != 0 ? var_a : tier_color;
	float skin = (1.0 - gear) * (1.0 - step(0.05, emit));
	// Repainted by brightness, not blended: cyan over amber would only make grey.
	float lum = smoothstep(0.0, 0.35, dot(c, vec3(0.333)));
	c = mix(c, flat_c * (0.12 + 0.88 * lum), skin * ((bits & 32) != 0 ? 0.80 : max(0.42 * far, 0.85 * repaint)));
	// The sleeping field is a dim, greyish carpet. Whatever is awake on it stands out in full colour.
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(0.80, 0.92, 1.15), 0.62 * sleepy) * (1.0 - 0.52 * sleepy); em *= 1.0 - 0.9 * sleepy;
	if (lava) {
		// Black crust, and through the cracks the inside.
		float q = smoothstep(0.25, 0.85, sin(raw.x * 8.0 + ph) * sin(raw.y * 7.0 + raw.x * 3.0) + 0.6 * sin(raw.z * 8.0 + raw.y * 4.0 + ph * 2.0)); q = mix(q, 0.55, far); float on = part < 5 ? 1.0 : 0.0;
		c = mix(c, mix(vec3(0.045, 0.02, 0.018), vec3(0.9, 0.12, 0.008), q), on); em = mix(em * 0.6, vec3(1.0, 0.13, 0.006) * q * (0.85 + 0.25 * sin(TIME * 6.0 + ph)), on);
	} else if ((bits & 64) != 0) { float p = step(0.0, sin(TIME * 11.0)); c = mix(c, vec3(1.0, 0.25, 0.03), 0.45 + 0.2 * far); em += vec3(1.0, 0.22, 0.02) * p * (0.7 + 0.8 * far); }
	if ((bits & 1) != 0) { c = mix(c, vec3(0.15, 0.06, 0.03), 0.45); em += vec3(1.0, 0.35, 0.05) * (0.35 + 0.25 * sin(TIME * 15.0 + VERTEX.y * 9.0)); }
	if ((bits & 2) != 0) { c = mix(c, vec3(0.93, 0.95, 0.96), chill * 0.35); }
	if ((bits & 4) != 0) { c = mix(c, vec3(0.6, 1.0, 0.1), 0.35); em += vec3(0.15, 0.3, 0.0); }
	// Everything that hugs the outline is gathered in edge; the pixel only has to know how close to the outline it is.
	vec3 rim = flat_c * (0.22 + 0.5 * far + 0.45 * gloom) * (1.0 - sleepy) + vec3(2.2, 0.264, 1.21) * fresh;
	if (lava) rim = vec3(0.85, 0.09, 0.004);
	else if ((bits & 16) != 0) rim += flat_c * 1.5;
	// Giants are darker with an ember edge, titans nearly black with a cold one: told apart by more than their size.
	// Elites have both bits: gold all round, and a pulse.
	if ((bits & 1536) == 1536) { float throb = 0.5 + 0.5 * sin(TIME * 4.0); c = mix(c, c * vec3(1.25, 0.95, 0.55) + vec3(0.10, 0.05, 0.0), 0.7); rim += vec3(1.5, 0.75, 0.08) * (0.75 + 0.55 * throb); }
	else if ((bits & 512) != 0) { c *= 0.78; rim += vec3(0.7, 0.294, 0.056) * (1.0 - sleepy); }
	else if ((bits & 1024) != 0) { c *= 0.55; rim += vec3(0.09, 0.3375, 0.75) * (1.0 - sleepy); }
	rim += woke * vec3(1.0, 0.62, 0.10) * (0.35 + 2.4 * flash * (1.0 - step(0.001, dying)));
	float fl = dying > 0.0 ? max(0.0, 0.5 - dying * 2.0) : flash;
	// Under two hundred guns a whole crowd blinks at once: keep each blink well short of white.
	float hit = fl * blink * (1.0 - 0.5 * far);
	COLOR.rgb = mix(c, mix(flat_c, vec3(1.0, 0.94, 0.82), 0.5), hit * 0.42);
	glow = em + vec3(0.12, 0.10, 0.07) * hit + vec3(0.6, 0.072, 0.33) * fresh + woke * flat_c * 0.12 * far;
	edge = rim;
}

void fragment() {
#ifdef LENS
	// Bodies pressed against the lens turn into a screen door, so a swarm never becomes a green wall.
	if (close_by > 0.5) {
		vec2 g = mod(floor(FRAGCOORD.xy), 4.0); vec2 h = mod(g, 2.0); vec2 q = floor(g * 0.5);
		float bayer = ((2.0 * h.x + 3.0 * h.y - 4.0 * h.x * h.y) * 4.0 + 2.0 * q.x + 3.0 * q.y - 4.0 * q.x * q.y + 0.5) / 16.0;
		if (smoothstep(1.3, 1.62, length(VERTEX)) < bayer) discard;
	}
#endif
	float r = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = COLOR.rgb;
	EMISSION = glow + edge * (r * r * sqrt(r));
	ROUGHNESS = 0.8;
}
