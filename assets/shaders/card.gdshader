shader_type spatial;
// Playing cards: the look of vcol.gdshader with a printed face, see tools/cards/atlas.py.
render_mode diffuse_lambert_wrap;
uniform sampler2D print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float flash = 0.0;
void fragment() {
	vec3 c = texture(print, UV).rgb * tint.rgb;
	ALBEDO = mix(c, vec3(1.0), flash * 0.7);
	ROUGHNESS = 0.6;
	EMISSION = c * 0.12 + vec3(flash * 0.6);
}
