shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Eyebrows and eyes of a Person: brows lift, knit and tilt; eyes blink by closing toward their centre line.
// Offsets run along the head's own up axis (head_up), so expressions follow the head when it turns.
uniform sampler2D tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float rough = 0.6;
uniform float is_eye = 0.0;
uniform vec3 head_up = vec3(0.0, 1.0, 0.0);
uniform vec3 eye_c = vec3(0.0, 1.7, 0.07);
uniform float brow_up = 0.0;    // both brows up (+) or down (-)
uniform float brow_in = 0.0;    // inner ends knit together and down (anger, focus)
uniform float brow_tilt = 0.0;  // one brow up, the other down (doubt)
uniform float blink = 0.0;
uniform float hs = 1.0;
void vertex() {
	vec3 rel = VERTEX - eye_c;
	if (is_eye > 0.5) {
		float h = dot(rel, head_up);
		VERTEX -= head_up * h * blink * 0.9;
		VERTEX -= head_up * 0.0015 * blink * hs;
	} else {
		float sx = sign(VERTEX.x);
		float inner = 1.0 - smoothstep(0.012, 0.05, abs(VERTEX.x));
		float lift = brow_up * 0.009 + brow_tilt * sx * 0.007 - brow_in * 0.008 * inner + brow_up * 0.003 * inner;
		VERTEX += head_up * lift * hs;
		VERTEX.x -= sx * brow_in * 0.0035 * inner;
	}
}
void fragment() {
	vec4 c = texture(tex, UV) * albedo;
	ALBEDO = c.rgb;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.9, is_eye);
}
