shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_common.gdshaderinc"
// Chunky opaque pops: bits fly and bounce, puffs swell and shrink. Mesh: UV.x part seed, UV.y type
// (0 bit, 1 puff, 2 fireball), UV2.x part index. Instance basis: x.x scale, y drift velocity.
uniform float bit_speed = 5.0;
uniform float bit_up = 1.0;
uniform float bit_size = 1.0;
uniform float gravity = 16.0;
uniform float puff_speed = 1.4;
uniform float puff_size = 1.0;
uniform float rise = 0.6;
uniform bool by_count = false;   // INSTANCE_CUSTOM.w limits how many bits show
uniform bool palette = false;    // INSTANCE_CUSTOM.w picks an explosion palette
uniform float bit_glow = 0.15;
uniform float puff_gone = 1.0;   // share of the life after which no smoke is left: a fight must stay visible through it
uniform float cream = 0.35;      // how far puffs drift from their color toward cream
varying vec3 tone;
varying vec3 glow;

void pal(int k, out vec3 hot, out vec3 mid, out vec3 smoke, out vec3 chip) {
	hot = vec3(1.0, 0.80, 0.25); mid = vec3(1.0, 0.26, 0.03); smoke = vec3(0.180, 0.125, 0.140); chip = vec3(0.20, 0.12, 0.08);
	if (k == 1) { hot = vec3(0.80, 1.0, 0.25); mid = vec3(0.30, 0.85, 0.05); smoke = vec3(0.13, 0.26, 0.06); chip = vec3(0.45, 0.95, 0.10); }
	if (k == 2) { hot = vec3(0.90, 1.0, 1.0); mid = vec3(0.30, 0.75, 1.0); smoke = vec3(0.62, 0.82, 0.95); chip = vec3(0.65, 0.93, 1.0); }
	if (k == 3) { hot = vec3(0.85, 0.95, 1.0); mid = vec3(0.20, 0.45, 1.0); smoke = vec3(0.12, 0.13, 0.32); chip = vec3(0.35, 0.80, 1.0); }
	if (k == 4) { hot = vec3(1.0, 0.86, 0.45); mid = vec3(1.0, 0.42, 0.08); smoke = vec3(0.30, 0.235, 0.19); chip = vec3(0.24, 0.16, 0.10); }
	if (k == 5) { hot = vec3(1.0, 1.0, 0.85); mid = vec3(1.0, 0.78, 0.25); smoke = vec3(0.92, 0.80, 0.56); chip = vec3(1.0, 0.80, 0.25); }
}

void vertex() {
	float t = now - INSTANCE_CUSTOM.x; float life = INSTANCE_CUSTOM.z; float age = t / life;
	float seed = INSTANCE_CUSTOM.y; vec3 o = MODEL_MATRIX[3].xyz; float s = MODEL_MATRIX[0].x;
	vec3 drift = MODEL_MATRIX[1].xyz;
	vec3 v = VERTEX; vec3 n = NORMAL;
	vec3 h = hash3(UV.x, seed); vec3 k = hash3(seed + 0.37, UV.x);
	int type = int(UV.y + 0.5);
	vec3 pos; float size;
	glow = vec3(0.0); tone = COLOR.rgb;
	vec3 hot, mid, smoke, chip;
	if (palette) pal(int(INSTANCE_CUSTOM.w + 0.5), hot, mid, smoke, chip);
	if (type == 0) {
		vec3 dir = normalize(vec3(h.x - 0.5, 0.18 + h.y * 0.75 * bit_up, h.z - 0.5));
		vec3 vel = dir * bit_speed * (0.55 + 0.9 * k.x) * (palette ? s : sqrt(s)) + drift;
		pos = vel * t; pos.y -= gravity * t * t * 0.5;
		float gy = ground_h(o.xz + pos.xz) - o.y + 0.06;
		if (pos.y < gy) { float under = gy - pos.y; pos.y = gy + abs(sin(min(under, 3.0) * 1.6)) * 0.35 * exp(-under * 0.8); }
		size = bit_size * (palette ? s : min(s, 1.6)) * (0.7 + 0.7 * k.y) * (1.0 - smoothstep(0.62, 1.0, age)) * smoothstep(0.0, 0.05, age);
		if (by_count && UV2.x >= INSTANCE_CUSTOM.w) size = 0.0;
		mat3 r = spin(h - 0.5, (k.z + 0.5) * 11.0 * min(t, 0.9) + k.x * 6.0);
		v = r * v; n = r * n;
		tone = palette ? chip * (0.7 + 0.6 * k.z) : mix(COLOR.rgb, k.z > 0.5 ? min(COLOR.rgb * 1.5 + 0.10, vec3(1.0)) : COLOR.rgb * 0.62, 0.75);
		glow = tone * bit_glow + (palette ? mid * exp(-t * 5.0) : tone * exp(-t * 9.0));
	} else if (type == 1) {
		float a = h.x * 6.2831; float e = 1.0 - exp(-t * 5.5);
		vec3 dir = vec3(cos(a) * (0.45 + 0.75 * k.x), 0.15 + h.y * 0.75, sin(a) * (0.45 + 0.75 * k.x));
		pos = dir * puff_speed * s * e + vec3(0.0, rise * s * t, 0.0) + drift * 0.3 * e;
		float late = age * (0.85 + 0.35 * k.y);
		size = puff_size * s * (0.6 + 0.65 * h.z) * smoothstep(-0.03, 0.10, late) * (1.0 - smoothstep(0.30 * puff_gone, puff_gone, late));
		if (palette) {
			float c = late * 1.9 + (k.z - 0.5) * 0.35;
			tone = mix(mix(hot, mid, smoothstep(0.02, 0.28, c)), smoke * (0.8 + 0.5 * k.x), smoothstep(0.25, 0.75, c));
			glow = mix(hot * 1.6, mid * 1.1, smoothstep(0.02, 0.28, c)) * (1.0 - smoothstep(0.18, 0.72, c));
		} else {
			tone = mix(COLOR.rgb * 1.15, vec3(0.74, 0.66, 0.55), cream * (1.0 + k.x));
			glow = tone * 0.25 * (1.0 - age) * min(cream * 3.0, 1.0);
		}
	} else {
		float e = 1.0 - exp(-t * 26.0);
		pos = vec3(0.0, 0.25 * s, 0.0);
		size = 0.62 * s * e * (1.0 - smoothstep(0.05, 0.22, t));
		// The heart of a blast has its colour from the first frame. White is for nothing at all.
		tone = hot; glow = mix(hot * 1.9, mix(hot, mid, 0.5) * 1.5, smoothstep(0.0, 0.10, t));
	}
	if (age < 0.0 || age >= 1.0) size = 0.0;
	// Never let a puff swallow the camera: a close blast must not hide the fight.
	float eye = distance(CAMERA_POSITION_WORLD, o + pos);
	size *= clamp((eye - 1.2) / (1.5 + size * (type == 0 ? 0.6 : 2.2)), 0.0, 1.0);
	// And what bursts a few steps away, where shotguns do their work, is mostly bits and hardly any smoke.
	if (type > 0) size *= mix(0.25, 1.0, smoothstep(3.0, 15.0, eye));
	// In a big fight blasts right on the crosshair stay small, or the thing aimed at is never seen.
	if (palette && type > 0) {
		vec3 at = (VIEW_MATRIX * vec4(o + pos, 1.0)).xyz; float off = length(at.xy) / max(0.5, -at.z);
		size *= 1.0 - 0.6 * aim * (1.0 - smoothstep(0.06, 0.34, off)) * smoothstep(0.02, 0.08, size / eye);
	}
	VERTEX = (VIEW_MATRIX * vec4(o + pos + v * size, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	// Cotton shading: lit crowns, darker bellies, whatever the sun does.
	float up = (mat3(INV_VIEW_MATRIX) * normalize(NORMAL)).y * 0.5 + 0.5;
	ALBEDO = tone * mix(0.60, 1.10, up); EMISSION = glow * (1.0 - f * 0.45) + tone * (f * 0.16 + up * 0.10);
	ROUGHNESS = 0.9;
}
