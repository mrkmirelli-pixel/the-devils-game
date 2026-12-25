shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Procedural hair shell: fine strands that run from the hairline to the crown, with a soft sheen.
uniform vec4 col : source_color = vec4(0.2, 0.12, 0.08, 1.0);
uniform float gloss = 0.4;
uniform float soft_top = 0.0;  // beard: dissolve the upper edge into stubble instead of a hard line
void fragment() {
	float st = sin(UV.x * 260.0 + sin(UV.y * 11.0 + UV.x * 40.0) * 1.7);
	float st2 = sin(UV.x * 97.0 + 1.3 + UV.y * 5.0);
	// ragged hairline: strands of different length instead of one hard edge (only at the hairline, UV.y near 0)
	// side and back edges are longer and more irregular (nape and sideburn taper): three uneven frequencies, wider swing away from the front
	float fr = max(cos(UV.x * 6.2831853), 0.0);
	float away = 1.0 - fr;
	float n1 = 0.5 + 0.5 * sin(UV.x * 410.0 + sin(UV.x * 63.0) * 2.0);
	float n2 = 0.5 + 0.5 * sin(UV.x * 173.0 + 2.1 + sin(UV.x * 29.0) * 3.0);
	float n3 = 0.5 + 0.5 * sin(UV.x * 37.0 + 0.7);
	float len = (0.035 + 0.05 * n1 * (0.6 + 0.4 * st2)) + away * (0.02 + 0.07 * n2 * n1 + 0.05 * n3);
	if (UV.y >= 0.0 && UV.y < len) discard;
	if (soft_top > 0.0 && UV.y > 0.45) {
		float nz = fract(sin(dot(floor(vec2(UV.x * 900.0, UV.y * 160.0)), vec2(12.9898, 78.233))) * 43758.5453);
		if (nz < smoothstep(0.45, 1.0, UV.y) * 0.95) discard;
	}
	// individual strands: each strand cell gets its own tone and a thin dark gap, strands wave slightly along their length
	float sx = UV.x * 200.0 + sin(UV.y * 9.0 + UV.x * 31.0) * 0.9;
	float cell = floor(sx);
	float fx = fract(sx);
	float h1 = fract(sin(cell * 12.9898) * 43758.5453);
	float h2 = fract(sin(cell * 78.233 + 1.7) * 24634.6345);
	float gap = smoothstep(0.0, 0.18, fx) * smoothstep(1.0, 0.82, fx);
	float k = 0.62 + 0.30 * h1 + 0.10 * st2;
	k *= mix(0.55, 1.0, gap);
	// bundle highlight band across the crown, sliding with each strand
	float band = smoothstep(0.55, 0.0, abs(fract(UV.y * 2.2 + h2 * 0.25) - 0.5));
	k += 0.18 * band * h2;
	k *= mix(0.72, 1.0, smoothstep(0.0, 0.2, UV.y));
	ALBEDO = col.rgb * k * (soft_top > 0.0 ? 1.12 : 1.0);
	ROUGHNESS = 0.62 - gloss * 0.3 + 0.1 * st;
	SPECULAR = 0.35 + gloss * 0.5;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
