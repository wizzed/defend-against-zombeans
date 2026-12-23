shader_type spatial;
// Shared look for every Blender model: vertex color, soft wrap light, warm rim.
render_mode diffuse_lambert_wrap;
uniform float roughness = 0.85;
uniform float metallic = 0.0;
uniform float emission_strength = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float flash = 0.0;
void fragment() {
	vec3 c = COLOR.rgb * tint.rgb;
	ALBEDO = mix(c, vec3(1.0), flash * 0.7);
	ROUGHNESS = roughness;
	METALLIC = metallic;
	RIM = 0.25; RIM_TINT = 0.6;
	EMISSION = c * emission_strength + vec3(flash * 0.6);
}
