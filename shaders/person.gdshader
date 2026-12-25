shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Clothing is painted onto the base body: masks come from bone weights (COLOR) and the rest pose (CUSTOM0).
uniform sampler2D skin_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_nor : hint_normal, filter_linear_mipmap;
uniform sampler2D skin_rough : hint_default_white, filter_linear_mipmap;
uniform sampler2D fab_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D fab_alb : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 skin_tint : source_color = vec4(1.0);
uniform vec4 shirt_col : source_color = vec4(0.9, 0.88, 0.84, 1.0);
uniform vec4 jacket_col : source_color = vec4(0.12, 0.13, 0.17, 1.0);
uniform vec4 pants_col : source_color = vec4(0.12, 0.12, 0.13, 1.0);
uniform vec4 shoe_col : source_color = vec4(0.06, 0.045, 0.04, 1.0);
uniform vec4 tie_col : source_color = vec4(0.5, 0.1, 0.12, 1.0);
uniform vec4 belt_col : source_color = vec4(0.08, 0.06, 0.05, 1.0);
uniform float long_sleeve = 1.0;
uniform float jacket = 0.0;
uniform float tie = 0.0;
uniform float vest = 0.0;
uniform float vneck = 0.0;
uniform float hs = 1.0;          // height scale relative to the male base body
uniform float hide_head = 0.0;   // first person: the player's own head is not drawn
uniform float fab_scale = 7.0;
uniform float rim = 0.0;
uniform vec4 lip_col : source_color = vec4(0.62, 0.30, 0.28, 1.0);
uniform float lip_amt = 0.35;
uniform float blush = 0.0;
varying vec4 msk;
varying vec3 rp;

uniform float inflate = 0.012;
// face: the jaw drops with the voice, mouth corners lift (smile) or fall (frown); moves follow the head's up axis
uniform float jaw = 0.0;
uniform float smile = 0.0;
uniform float wide = 0.5;
uniform float mouth_y = 1.626;
uniform vec3 head_up = vec3(0.0, 1.0, 0.0);
void vertex() {
	{
		vec3 r0 = CUSTOM0.xyz;
		float yy = r0.y / hs;
		float face = smoothstep(0.03, 0.06, r0.z) * (1.0 - smoothstep(0.045, 0.07, abs(r0.x))) * step(1.5, yy);
		float below = 1.0 - smoothstep(mouth_y - 0.004, mouth_y + 0.0005, yy);
		float chinw = below * smoothstep(1.56, 1.59, yy) * face;
		VERTEX -= head_up * (jaw * 0.016 * hs * chinw);
		float corner = face * smoothstep(0.01, 0.026, abs(r0.x)) * (1.0 - smoothstep(0.03, 0.046, abs(r0.x))) * (1.0 - smoothstep(0.0, 0.012, abs(yy - mouth_y)));
		VERTEX += head_up * (smile * 0.007 * hs * corner);
		VERTEX.x += sign(r0.x) * (smile * 0.0025 + (wide - 0.5) * jaw * 0.004) * corner;
	}
	msk = COLOR;
	rp = CUSTOM0.xyz;
	float c = max(smoothstep(0.3, 0.7, COLOR.r) * (1.0 + jacket * 0.6), max(smoothstep(0.3, 0.7, COLOR.g) * 1.1, smoothstep(0.3, 0.7, COLOR.b) * 0.8));
	c = max(c, smoothstep(0.3, 0.7, COLOR.a) * long_sleeve * (1.0 + jacket * 0.5));
	float neck = 1.0 - smoothstep(1.44, 1.52, CUSTOM0.y / hs) * (1.0 - smoothstep(0.12, 0.2, abs(CUSTOM0.x)));
	VERTEX += NORMAL * inflate * c * neck;
}

float band(float v, float a, float b) { return smoothstep(a - 0.004, a + 0.004, v) * (1.0 - smoothstep(b - 0.004, b + 0.004, v)); }

void fragment() {
	float y = rp.y / hs;
	if (hide_head > 0.5 && y > 1.40 && abs(rp.x) < 0.15) discard;
	vec3 skin = texture(skin_tex, UV).rgb * skin_tint.rgb;
	float shirt = smoothstep(0.40, 0.60, msk.r);
	float fore = smoothstep(0.40, 0.60, msk.a);
	float pants = smoothstep(0.40, 0.60, msk.g);
	float shoes = smoothstep(0.40, 0.60, msk.b);
	// collar line
	float collar_y = mix(1.53 + abs(rp.x) * 0.3, 1.435 + abs(rp.x) * 0.9, vneck) - min(rp.z, 0.0) * 0.4;
	float vcut = vneck * step(0.0, rp.z) * (1.0 - smoothstep(0.0, 0.006, abs(rp.x) - (y - 1.35) * 0.5));
	float nearneck = 1.0 - smoothstep(0.16, 0.2, abs(rp.x));
	// a closed collar fills the upper chest right up to the collar line
	float chest = (1.0 - vneck) * smoothstep(1.18, 1.2, y) * nearneck * (1.0 - smoothstep(collar_y - 0.004, collar_y + 0.004, y));
	shirt = max(shirt, chest);
	shirt *= (1.0 - smoothstep(collar_y - 0.004, collar_y + 0.004, y) * nearneck) * (1.0 - vcut);
	// sleeve masks fade out and in at the elbow: cover the sliver of skin where they meet
	float elb = long_sleeve * smoothstep(0.3, 0.5, msk.r + msk.a) * step(0.2, abs(rp.x)) * step(y, 1.5);
	float top = max(max(shirt, fore * long_sleeve), elb);
	float cloth = max(top, max(pants, shoes));
	// close the strip of skin where the shirt and trouser masks meet at the waist (it showed when seated)
	float wfill = step(0.86, y) * (1.0 - step(1.12, y)) * (1.0 - smoothstep(0.17, 0.2, abs(rp.x)));
	cloth = max(cloth, wfill);
	vec2 fuv = UV * fab_scale;
	float fd = texture(fab_alb, fuv).r;
	vec3 topc = shirt_col.rgb;
	float rough_c = 0.82;
	if (jacket > 0.5) {
		// open jacket: a V of shirt at the front with an optional tie, cuffs of shirt at the wrist
		float front = smoothstep(-0.01, 0.02, rp.z);
		float vw = (y - 1.17) * mix(0.2, 0.32, vest) + mix(0.012, 0.03, vest);
		float inV = front * (1.0 - smoothstep(-0.004, 0.004, abs(rp.x) - vw)) * step(1.17, y);
		float lapel = front * band(abs(rp.x) - vw, 0.0, 0.012) * step(1.17, y);
		float t = tie * front * (1.0 - smoothstep(-0.003, 0.003, abs(rp.x) - (0.018 + (1.5 - y) * 0.03))) * step(1.06, y) * step(y, 1.5);
		float cuff = band(msk.a, 0.42, 0.62) * step(msk.r, 0.3);
		topc = mix(jacket_col.rgb, shirt_col.rgb, max(inV, cuff));
		// waistcoat: the arms are plain white shirt sleeves
		topc = mix(topc, shirt_col.rgb, vest * step(0.185, abs(rp.x)));
		topc = mix(topc, jacket_col.rgb * 0.7, lapel * (1.0 - inV));
		// shirt front: a soft placket line down the middle with buttons, and a little shading toward the edges
		float plk = front * inV * band(abs(rp.x), 0.0, 0.006);
		float sbtn = front * inV * (1.0 - step(0.0065, length(vec2(rp.x, mod(y - 1.2, 0.075) - 0.0375)))) * step(y, 1.42);
		topc = mix(topc, shirt_col.rgb * 0.78, plk * 0.7 + inV * smoothstep(0.0, 0.05, abs(rp.x)) * 0.08);
		topc = mix(topc, shirt_col.rgb * 0.45, sbtn);
		topc = mix(topc, tie_col.rgb, t);
		float btn = front * (1.0 - step(0.0075, length(vec2(rp.x, y - 1.06)))) * (1.0 - inV);
		topc = mix(topc, vec3(0.03), btn);
		rough_c = mix(0.78, 0.55, t);
	}
	float hem = jacket * step(0.84, y) * (1.0 - step(0.0, rp.z) * (1.0 - smoothstep(0.03, 0.05, abs(rp.x))));
	vec3 cc = topc;
	cc = mix(cc, pants_col.rgb, pants * (1.0 - hem));
	cc = mix(cc, pants_col.rgb, wfill * step(y, 1.0) * (1.0 - hem) * (1.0 - shirt));
	float belt = band(msk.g, 0.42, 0.56) * step(0.85, y) * step(msk.r, 0.6) * (1.0 - hem);
	cc = mix(cc, belt_col.rgb, belt);
	cc = mix(cc, shoe_col.rgb, shoes);
	cc *= mix(0.86, 1.08, fd);
	// personal face: tinted lips and a soft blush on the cheeks
	float lipb = band(y, mouth_y - 0.0042, mouth_y + 0.0042) * (1.0 - smoothstep(0.018, 0.03, abs(rp.x))) * step(0.06, rp.z);
	float chk = (1.0 - smoothstep(0.012, 0.03, length(vec2(abs(rp.x) - 0.052, y - (mouth_y + 0.03))))) * step(0.04, rp.z);
	skin = mix(skin, lip_col.rgb, lipb * lip_amt);
	skin = mix(skin, skin * vec3(1.06, 0.88, 0.88), chk * blush);
	ALBEDO = mix(skin, cc, cloth);
	// the open mouth: the stretched band between the lips goes dark
	float gap = jaw * (1.0 - smoothstep(0.016, 0.028, abs(rp.x))) * band(y, mouth_y - 0.0042, mouth_y + 0.0004) * step(0.06, rp.z);
	ALBEDO = mix(ALBEDO, vec3(0.13, 0.035, 0.035), clamp(gap * 1.2, 0.0, 0.92));
	float sr = texture(skin_rough, UV).r;
	ROUGHNESS = mix(sr * 0.9 + 0.08, mix(rough_c, 0.28, shoes), cloth);
	SPECULAR = mix(0.5, mix(0.3, 0.6, shoes), cloth);
	vec3 n_skin = texture(skin_nor, UV).rgb;
	vec3 n_fab = texture(fab_nor, fuv).rgb;
	NORMAL_MAP = mix(n_skin, mix(n_fab, vec3(0.5, 0.5, 1.0), shoes * 0.7), cloth);
	NORMAL_MAP_DEPTH = mix(1.0, 0.7, cloth);
	BACKLIGHT = vec3(0.18, 0.05, 0.03) * (1.0 - cloth);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.85, 0.68, 0.32) * fr * rim * 0.6;
}
