shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never;
// The sky on a ball around the camera, drawn after everything solid, so only what stays open costs anything. As a real Godot sky it
// had its reflections worked out again every frame, which was the most expensive thing on a weak computer.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 top = vec3(0.1, 0.35, 0.8);
uniform vec3 horizon = vec3(0.7, 0.9, 1.0);
uniform vec3 ground = vec3(0.3, 0.35, 0.3);
uniform vec3 sun_dir = vec3(0.4, 0.6, -0.6);
uniform vec3 sun_col = vec3(1.0, 0.9, 0.7);
uniform vec3 cloud_lit = vec3(1.0);
uniform vec3 cloud_shade = vec3(0.7, 0.8, 0.95);
uniform float cover = 0.4;
uniform float stars = 0.0;
uniform float storm = 0.0;     // cloud speed and darkness
uniform float beacon = 0.0;    // red siren light sweeping the cloud base
uniform float flash = 0.0;
uniform vec3 flash_dir = vec3(0.0, 0.4, -1.0);
uniform vec3 flash_col = vec3(0.8, 0.85, 1.0);
uniform float clock = 0.0;
uniform float omen = 0.0;      // Boss time: a huge moon behind the shape that waits, see EnvironmentController.omen
uniform vec3 omen_dir = vec3(0.0, 0.3, -1.0);
uniform vec3 omen_col = vec3(1.0);
uniform float omen_size = 0.2; // radians

float puff(vec2 uv, float lod) {
	float a = textureLod(noise_tex, uv, lod).r;
	float b = textureLod(noise_tex, uv * 2.7 + 0.31, lod).r;
	float c = textureLod(noise_tex, uv * 7.3 + 0.7, lod).r;
	return a * 0.58 + b * 0.29 + c * 0.13;
}
varying vec3 ray;
void vertex() {
	ray = VERTEX;
	vec4 p = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION = vec4(p.xy, CLIP_SPACE_FAR * p.w, p.w);  // As far away as depth goes.
}
void fragment() {
	vec3 d = normalize(ray);
	float up = max(d.y, 0.0);
	vec3 col = mix(horizon, top, 1.0 - pow(1.0 - up, 2.6));
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	// Warm air around the sun, strongest near the horizon.
	col += sun_col * (pow(sd, 6.0) * 0.16 + pow(sd, 60.0) * 0.35) * (1.0 - up * 0.5);
	if (stars > 0.01 && d.y > 0.0) {
		vec2 g = d.xz / (1.0 + d.y) * 46.0; vec2 id = floor(g);
		vec2 h = fract(sin(vec2(dot(id, vec2(127.1, 311.7)), dot(id, vec2(269.5, 183.3)))) * 43758.5);
		float r = length(fract(g) - 0.2 - h * 0.6);
		col += vec3(1.0, 0.93, 0.85) * smoothstep(0.09, 0.02, r) * step(0.72, h.x) * stars * (0.6 + 0.4 * sin(clock * 2.0 + h.y * 60.0)) * smoothstep(0.05, 0.4, d.y);
	}
	float disc = smoothstep(0.99885, 0.99925, sd);
	col = mix(col, sun_col * 3.2, disc * (1.0 - omen));
	float bare = 0.0;
	if (omen > 0.0) {
		float away = acos(clamp(dot(d, omen_dir), -1.0, 1.0)); float edge = away / omen_size;
		float blot = textureLod(noise_tex, vec2(atan(d.x, -d.z), d.y) * 1.7 + 0.2, 2.0).r;
		vec3 face = (omen_col * 0.95 + 0.10) * (0.78 + 0.5 * smoothstep(0.35, 0.65, blot)) * (1.12 - 0.35 * edge * edge);
		col += omen_col * omen * (exp(-max(edge - 1.0, 0.0) * 3.4) * 0.40 + exp(-max(edge - 1.0, 0.0) * 14.0) * 0.45);
		col = mix(col, face, smoothstep(1.0, 0.975, edge) * omen); bare = omen * smoothstep(1.7, 0.95, edge) * 0.8;  // Clouds part in front of it.
	}
	if (d.y > 0.015) {
		vec2 uv = d.xz / (d.y + 0.16) * 0.105 + clock * vec2(0.0011, 0.0004) * (1.0 + storm * 3.0);
		float n = puff(uv, 0.0);
		float edge = 1.0 - cover;
		float m = smoothstep(edge, edge + mix(0.055, 0.25, storm), n);
		// Second tap toward the sun: bright crowns, soft bellies.
		float n2 = puff(uv + normalize(sun_dir.xz + 0.001) * 0.022, 1.0);
		float lit = clamp(0.5 + (n - n2) * 5.5, 0.0, 1.0);
		vec3 cc = mix(cloud_shade, cloud_lit, lit) + sun_col * pow(sd, 8.0) * 0.35;
		float an = atan(d.x, -d.z) - clock * 1.1;
		float sweep = pow(max(0.0, cos(an)), 40.0) + pow(max(0.0, -cos(an)), 40.0);
		cc += vec3(1.0, 0.08, 0.05) * beacon * sweep * (0.25 + 0.75 * n) * smoothstep(0.75, 0.05, d.y) * 0.9;
		float fl = pow(max(dot(d, normalize(flash_dir)), 0.0), 5.0);
		cc += flash_col * flash * (fl * 2.2 + 0.25) * (0.4 + n);
		col = mix(col, cc, m * smoothstep(0.015, 0.14, d.y) * 0.96 * (1.0 - bare));
	}
	col += flash_col * flash * 0.12;
	if (d.y < 0.0) col = mix(horizon, ground, smoothstep(0.0, -0.12, d.y));
	ALBEDO = col;
}
