shader_type spatial;
// The bosses on Medium quality and up: rock you could touch, fuzzy moss, heat that crawls in the cracks, a rim of light.
// The models carry plain vertex colors, so what a spot is made of is read from its color: green is moss, bright red and yellow is paint.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D rock : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness = 0.85;
uniform float metallic = 0.0;
uniform float emission_strength = 0.0;
uniform float scale = 0.16;      // how often the rock repeats per meter
uniform float bump = 1.0;
uniform float wet = 0.0;         // eyes
uniform vec3 rim_color : source_color = vec3(1.0, 0.72, 0.46);
uniform float rim = 0.9;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float flash = 0.0;
#include "slabs.gdshaderinc"
varying vec3 at; varying vec3 nrm;
void vertex() { at = VERTEX; nrm = NORMAL; wound = slabs(VERTEX, UV, emission_strength > 0.01); }
void fragment() {
	vec3 c = mix(COLOR.rgb * tint.rgb, vec3(1.0, 0.16, 0.03), smoothstep(0.3, 1.0, wound)); vec3 n0 = normalize(nrm);
	// The rock lies on him from three sides, in his own space, so it moves with every limb.
	vec3 w = pow(abs(n0), vec3(5.0)); w /= w.x + w.y + w.z; vec3 p = at * scale;
	vec4 tx = texture(rock, p.zy); vec4 ty = texture(rock, p.xz + 0.37); vec4 tz = texture(rock, p.xy + 0.71);
	vec4 t = tx * w.x + ty * w.y + tz * w.z;
	vec2 fx = texture(rock, p.zy * 4.3).xy; vec2 fy = texture(rock, p.xz * 4.3).xy; vec2 fz = texture(rock, p.xy * 4.3).xy;
	vec2 gx = (tx.xy - 0.5) + (fx - 0.5) * 0.45; vec2 gy = (ty.xy - 0.5) + (fy - 0.5) * 0.45; vec2 gz = (tz.xy - 0.5) + (fz - 0.5) * 0.45;
	vec3 lean = vec3(0.0, gx.y, gx.x) * w.x + vec3(gy.x, 0.0, gy.y) * w.y + vec3(gz.x, gz.y, 0.0) * w.z;
	float top = max(c.r, max(c.g, c.b)); float low = min(c.r, min(c.g, c.b)); float vivid = (top - low) / max(top, 0.02);
	float moss = smoothstep(0.02, 0.14, c.g - max(c.r, c.b)) * step(emission_strength, 0.01);
	float paint = smoothstep(0.5, 0.75, vivid) * (1.0 - moss);
	float lit = step(0.01, emission_strength); float hit = flash * (1.0 - 0.88 * wound) * mix(0.12, smoothstep(0.05, 0.5, max(c.r, max(c.g, c.b))), lit);   // what glows flares up when hit, the rock hardly: fast guns would paint him white
	vec3 n = normalize(n0 + lean * bump * mix(1.0, 0.25, max(paint, lit)));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float cavity = mix(1.0, smoothstep(0.0, 0.75, t.b) * 0.55 + 0.45, 1.0 - paint * 0.7); cavity *= mix(1.0, t.a * 0.5 + 0.5, 1.0 - max(paint, lit));
	float up = clamp(dot(normalize(NORMAL), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) * 0.5 + 0.5, 0.0, 1.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 stone = c * mix(0.74, 1.24, t.b) * mix(vec3(0.92, 0.95, 1.06), vec3(1.07, 1.0, 0.92), tz.b);
	vec3 fuzz = c * mix(0.55, 1.45, texture(rock, p.xz * 9.0 + p.y * 5.0).b) + c * edge * 0.8;
	vec3 color = mix(mix(stone, c * mix(0.85, 1.1, t.b), paint), fuzz, moss);
	ALBEDO = mix(mix(color * cavity, c, lit), vec3(1.0), hit * 0.7);
	ROUGHNESS = mix(mix(mix(0.95, 0.62, t.b), 0.42, paint) * roughness / 0.85, 1.0, moss); ROUGHNESS = mix(ROUGHNESS, 0.06, wet);
	METALLIC = metallic; SPECULAR = mix(0.45, 0.1, moss);
	AO = mix(0.55, 1.0, up) * cavity; AO_LIGHT_AFFECT = 0.25;
	BACKLIGHT = c * moss * 0.35;
	// Heat: brighter and darker patches that wander through whatever glows.
	float heat = texture(rock, p.xy * 0.6 + vec2(TIME * 0.013, -TIME * 0.021)).b * 0.6 + texture(rock, p.zy * 1.1 - vec2(TIME * 0.017, TIME * 0.026)).b * 0.6;
	// Hot in the middle and in the veins, a cooler crust between them; the light runs out toward the edge, so a ball stays a ball.
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0); float hot = mix(clamp(heat * 1.15 - 0.15 + (1.0 - t.a) * 1.3, 0.0, 1.5), 0.85, wet) * mix(0.35, 1.0, face);
	hot = mix(hot, hot * smoothstep(0.15, 0.6, t.b + 0.25 * heat), wound * 0.8);   // an open wound crusts over in places
	vec3 ember = c * mix(vec3(0.42, 0.13, 0.08), vec3(1.0), smoothstep(0.08, 0.75, hot));
	EMISSION = ember * emission_strength * mix(0.30, 1.0, hot) * mix(1.0, 0.62, wet) + vec3(hit * 0.6) + rim_color * edge * up * rim * (0.35 + color) * (1.0 - lit);
	CLEARCOAT = wet; CLEARCOAT_ROUGHNESS = 0.03;
}
