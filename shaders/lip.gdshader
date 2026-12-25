shader_type spatial;
render_mode cull_back, diffuse_burley;
// A lip: a unit sphere shaped to size and bent by the mouth state (smile, spread, pucker).
uniform vec4 col : source_color = vec4(0.62, 0.3, 0.28, 1.0);
uniform vec3 sz = vec3(0.02, 0.005, 0.007);
uniform float wide = 0.5;
uniform float smile = 0.0;
uniform float pucker = 0.0;
uniform float up = 1.0;
void vertex() {
	vec3 v = VERTEX * sz;
	float k = clamp(VERTEX.x, -1.0, 1.0);
	v.x *= mix(0.80, 1.14, wide) * (1.0 - pucker * 0.3);
	v.y += smile * 0.0065 * k * k * (1.0 - 0.3 * up);
	v.z += pucker * 0.0045 * (1.0 - k * k);
	VERTEX = v;
}
void fragment() {
	ALBEDO = col.rgb;
	ROUGHNESS = 0.42;
	SPECULAR = 0.55;
}
