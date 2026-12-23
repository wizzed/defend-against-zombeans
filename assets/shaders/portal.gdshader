shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A slow drain of dark light inside each arch. heat follows the Siren.
uniform float heat = 0.0;
uniform float splash = 0.0;   // how much just came through
uniform float since = 9.0;    // seconds ago
uniform float open = 1.0;     // 0 = sealed for good
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 p = (at.xy - vec2(0.0, 5.0)) / 9.0; float r = length(p); float raw = r;
	// Rings run outward from the last body to come through and drag the pattern along.
	float wave = sin(r * 17.0 - since * 15.0) * exp(-since * 2.2) * splash * smoothstep(0.0, 0.25, since * 1.4 - r + 0.3); r += wave * 0.09;
	 float a = atan(p.y, p.x);
	float s = sin(a * 3.0 + r * 9.0 + TIME * (1.2 + heat * 2.5)) * 0.5 + 0.5; float t = sin(a * 5.0 - r * 14.0 - TIME * (0.7 + heat)) * 0.5 + 0.5;
	float band = floor((s * 0.65 + t * 0.35) * 4.0) / 4.0;
	vec3 c = mix(vec3(0.05, 0.008, 0.07), mix(vec3(0.30, 0.03, 0.28), vec3(0.95, 0.10, 0.22), heat), band * (0.35 + r * 0.8));
	vec3 lit = c * (0.9 + heat * 1.1) + vec3(1.0, 0.35, 0.75) * (max(wave, 0.0) * 1.3 + splash * exp(-since * 6.0) * smoothstep(1.1, 0.0, raw) * 1.6);
	ALBEDO = mix(vec3(0.012, 0.006, 0.016), lit, smoothstep(open * 1.6, open * 1.6 - 0.12, raw));
}
