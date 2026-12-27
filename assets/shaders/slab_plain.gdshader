shader_type spatial;
// The light Colossus, for slow machines: plain colors, but his slabs come off too.
uniform float roughness = 0.85;
uniform float metallic = 0.0;
uniform float emission_strength = 0.0;
uniform float deep = 0.0;   // the plain models show their colors a shade darker, as the importer sets them up
#include "slabs.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float flash = 0.0;
void vertex() { wound = slabs(VERTEX, UV, emission_strength > 0.01); }
void fragment() {
	vec3 c = mix(mix(COLOR.rgb, pow(COLOR.rgb, vec3(2.2)), deep) * tint.rgb, vec3(1.0, 0.10, 0.012), smoothstep(0.3, 1.0, wound)); float lit = step(0.01, emission_strength);
	float hit = flash * (1.0 - 0.88 * wound) * lit * smoothstep(0.05, 0.5, max(c.r, max(c.g, c.b)));
	ALBEDO = mix(c, vec3(1.0), hit * 0.7); ROUGHNESS = roughness; METALLIC = metallic;
	EMISSION = c * emission_strength * mix(1.0, 0.42 + 0.5 * pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0), wound) + vec3(hit * 0.6);
}
