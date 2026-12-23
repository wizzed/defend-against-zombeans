shader_type sky;
// What metal reflects: the three main colors of the sky and nothing that moves. Refreshed only when the mood has really changed.
uniform vec3 top = vec3(0.1, 0.35, 0.8);
uniform vec3 horizon = vec3(0.7, 0.9, 1.0);
uniform vec3 ground = vec3(0.3, 0.35, 0.3);
uniform vec3 sun_dir = vec3(0.4, 0.6, -0.6);
uniform vec3 sun_col = vec3(1.0, 0.9, 0.7);
void sky() {
	float up = EYEDIR.y; float sd = max(dot(EYEDIR, normalize(sun_dir)), 0.0);
	COLOR = (up > 0.0 ? mix(horizon, top, 1.0 - pow(1.0 - up, 2.6)) : mix(horizon, ground, min(1.0, -up * 6.0))) + sun_col * (pow(sd, 6.0) * 0.16 + pow(sd, 60.0) * 0.35);
}
