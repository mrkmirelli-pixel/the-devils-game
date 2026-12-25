shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Skin of the modelled head: base colour from the body skin, soft blush, eye-socket and nose shading, optional stubble.
uniform vec4 skin : source_color = vec4(0.8, 0.6, 0.5, 1.0);
uniform float blush = 0.3;
uniform float stubble = 0.0;
uniform vec4 stubble_col : source_color = vec4(0.1, 0.07, 0.05, 1.0);
uniform float rim = 0.0;
varying vec3 rp;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() { rp = VERTEX; }
float g(vec2 p, vec2 c, vec2 s) { vec2 d = (p - c) / s; return exp(-dot(d, d)); }
void fragment() {
	float front = smoothstep(0.02, 0.06, rp.z);
	vec2 p = vec2(abs(rp.x), rp.y);
	vec3 c = skin.rgb;
	c = mix(c, c * vec3(1.07, 0.86, 0.86), g(p, vec2(0.05, 1.655), vec2(0.02, 0.016)) * blush * front);
	c = mix(c, c * vec3(0.80, 0.70, 0.72), g(p, vec2(0.034, 1.699), vec2(0.021, 0.016)) * front * 0.55);
	c = mix(c, c * vec3(1.0, 0.86, 0.84), g(p, vec2(0.0, 1.648), vec2(0.012, 0.008)) * front * 0.5);
	c = mix(c, c * 0.84, g(p, vec2(0.0, 1.625), vec2(0.024, 0.0035)) * front);
	float jawzone = front * (1.0 - smoothstep(1.62, 1.665, rp.y)) * (1.0 - smoothstep(0.036, 0.064, abs(rp.x)));
	c = mix(c, stubble_col.rgb, stubble * 0.55 * jawzone * smoothstep(1.575, 1.598, rp.y));
	// nose sides and base, nasolabial folds, under-eye, cheekbone light, forehead and pore grain
	c = mix(c, c * vec3(0.84, 0.74, 0.74), g(p, vec2(0.016, 1.664), vec2(0.0055, 0.02)) * front * 0.6);
	c = mix(c, c * vec3(0.78, 0.66, 0.66), g(p, vec2(0.0, 1.636), vec2(0.014, 0.004)) * front * 0.6);
	c = mix(c, c * vec3(1.05, 1.0, 0.97), g(p, vec2(0.0, 1.66), vec2(0.0045, 0.02)) * front * 0.5);
	c = mix(c, c * vec3(0.88, 0.80, 0.80), g(p, vec2(0.027, 1.63), vec2(0.0045, 0.014)) * front * 0.55);
	c = mix(c, c * vec3(0.90, 0.84, 0.86), g(p, vec2(0.034, 1.682), vec2(0.016, 0.005)) * front * 0.5);
	c = mix(c, c * vec3(1.04, 1.02, 0.99), g(p, vec2(0.052, 1.668), vec2(0.014, 0.012)) * front * 0.5);
	float gr = vn(rp.xy * 700.0) * 0.6 + vn(rp.xy * 1900.0) * 0.4;
	c *= 0.95 + 0.1 * gr;
	ALBEDO = c;
	ROUGHNESS = 0.66 - 0.1 * gr;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.2, 0.06, 0.04);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.85, 0.68, 0.32) * fr * rim * 0.6;
}
