// The slabs of the Colossus: every one has its number in UV.x (0.5 and up), see tools/blender/char_boss.py and scripts/boss/slabs.gd.
uniform sampler2D gone_map : filter_nearest, repeat_disable;
uniform float counted = 0.0;               // 0: this mesh has no numbers
instance uniform float only = -1.0;        // a slab on its own, falling: this one and nothing else
varying float wound;                       // on the shell below: how much of the cover is off
float slabs(inout vec3 v, vec2 uv, bool shell) {
	float open = 0.0;
	if (counted > 0.5) {
		float id = uv.x >= 0.5 ? floor((uv.x - 0.5) * 1024.0) : -9.0;
		if (only >= 0.0) { if (abs(id - only) > 0.5) v = vec3(0.0); }
		else if (id >= 0.0) { float g = texelFetch(gone_map, ivec2(int(id), 0), 0).r; if (shell) open = g; else if (g > 0.5) v = vec3(0.0); }
	}
	return open;
}
