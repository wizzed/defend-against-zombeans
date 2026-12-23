shader_type spatial;
render_mode unshaded, cull_disabled;
// Toy water: fat bands sliding down a ribbon. UV.x runs across, UV.y is metres along. Past 199 it is the pool at the foot.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform bool lava = false;
uniform vec3 mood_tint = vec3(1.0);
void fragment() {
	bool pool = UV.y > 199.0; float d = pool ? (UV.y - 200.0) / 5.0 : 0.0;
	float speed = lava ? 0.9 : 6.5;
	vec2 q = pool ? vec2(d * 0.35 - TIME * speed * 0.012, UV.x) : vec2(UV.x * 0.42, (UV.y - TIME * speed) * 0.035);
	float a = texture(noise_tex, q).r; float b = texture(noise_tex, q * vec2(2.3, 1.7) + 0.31).g;
	float band = smoothstep(0.46, 0.54, a * 0.6 + b * 0.4);
	float edge = pool ? smoothstep(0.72, 0.9, d + (b - 0.5) * 0.25) : smoothstep(0.34, 0.47, abs(UV.x - 0.5) + (b - 0.5) * 0.12);
	vec3 deep = lava ? vec3(0.75, 0.09, 0.02) : vec3(0.16, 0.50, 0.66); vec3 mid = lava ? vec3(2.4, 0.62, 0.08) : vec3(0.42, 0.78, 0.88); vec3 foam = lava ? vec3(0.13, 0.05, 0.06) : vec3(0.93, 0.99, 1.0);
	vec3 col = mix(deep, mid, band); col = mix(col, foam, max(edge, pool ? 0.0 : step(0.66, a) * 0.8));
	ALBEDO = lava ? col : col * pow(mood_tint, vec3(1.9));
	if (pool ? d + (b - 0.5) * 0.3 > 0.97 : abs(UV.x - 0.5) + (b - 0.5) * 0.10 > 0.485) discard;
}
