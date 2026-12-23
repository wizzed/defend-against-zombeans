shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, skip_vertex_transform, vertex_lighting;
// The lowest quality: <id>_ball, a ball with two hands, light worked out per corner. Moves and colours as for all others.
#define BALL
#include "res://assets/shaders/zombie_body.gdshaderinc"
