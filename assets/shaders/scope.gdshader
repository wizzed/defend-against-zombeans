shader_type canvas_item;
// Sniper view: a round window with a plain reticle. amount fades it in with the zoom.
uniform float amount = 0.0;
uniform vec3 rim : source_color = vec3(0.11, 0.08, 0.10);
uniform vec3 mark : source_color = vec3(0.91, 0.26, 0.23);
uniform float aspect = 1.7777;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float r = length(p); float R = mix(1.2, 0.46, amount);
	float a = smoothstep(R - 0.012, R, r);
	float shade = smoothstep(R - 0.16, R, r) * 0.55;
	float glass = smoothstep(0.004, 0.0, abs(r - R + 0.012)) * 0.6;
	float w = fwidth(p.y) * 1.1;
	float gap = step(0.02, r);
	float cross_ = max(step(abs(p.x), w), step(abs(p.y), w)) * gap * step(r, R);
	float thick = max(step(abs(p.x), w * 3.0), step(abs(p.y), w * 3.0)) * step(R * 0.55, r) * step(r, R);
	float tick = 0.0;
	for (int i = 1; i < 5; i++) tick = max(tick, step(abs(p.y - float(i) * 0.045), w) * step(abs(p.x), 0.014));
	float dot_ = smoothstep(w * 2.6, w * 1.6, r);
	float ink = max(max(cross_, thick), tick);
	vec3 c = mix(rim * 0.35, rim, max(ink * (1.0 - a), 0.0));
	c = mix(c, vec3(0.75, 0.9, 1.0), glass * (1.0 - a));
	c = mix(c, mark, dot_);
	COLOR = vec4(c, max(max(max(a, shade), max(ink * 0.9, glass)), dot_) * smoothstep(0.1, 0.7, amount));
}
