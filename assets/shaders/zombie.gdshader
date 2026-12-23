shader_type spatial;
render_mode diffuse_lambert_wrap, skip_vertex_transform;
// Bodies that may touch the lens, and the crowd in the menu: the only ones with a discard, which costs every pixel its early depth test.
#define LENS
#include "res://assets/shaders/zombie_body.gdshaderinc"
