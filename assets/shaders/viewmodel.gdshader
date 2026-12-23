shader_type spatial;
// vcol.gdshader for things held in first person: own field of view, and depth pulled toward
// the lens so guns never poke into walls. Lighting still happens at the real position.
render_mode diffuse_lambert_wrap, shadows_disabled;
uniform float roughness = 0.85;
uniform float metallic = 0.0;
uniform float emission_strength = 0.0;
uniform float view_fov = 60.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float flash = 0.0;
void vertex() {
	float f = 1.0 / tan(view_fov * PI / 360.0);
	float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
	PROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * f;
	PROJECTION_MATRIX[0][0] = f / aspect;
	Z_CLIP_SCALE = 0.2;
}
void fragment() {
	vec3 c = COLOR.rgb * tint.rgb;
	ALBEDO = mix(c, vec3(1.0), flash * 0.7);
	ROUGHNESS = roughness;
	METALLIC = metallic;
	RIM = 0.3; RIM_TINT = 0.6;
	// Cheap contact shading: undersides fall off, which seats the hands under the gun.
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	AO = mix(0.68, 1.0, smoothstep(-0.9, 0.35, up));
	AO_LIGHT_AFFECT = 0.4;
	// A touch of fill so hands stay creamy when the sun is behind you.
	EMISSION = c * (emission_strength + 0.10) + vec3(flash * 0.6);
}
