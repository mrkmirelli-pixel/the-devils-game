class_name GX
extends RefCounted
## Engine graphics: procedural PBR materials (noise textures for wood grain, felt, leather, marble, brushed metal,
## plaster and fabric, mapped with world triplanar so any box or cylinder gets clean detail), the WorldEnvironment
## look, and the Low / Medium / High quality levels with auto-detect. Nothing is downloaded: every texture is generated.

const LOW := 0
const MED := 1
const HIGH := 2
const NAMES := ["Low", "Medium", "High"]

static var _tex: Dictionary = {}
static var _mats: Dictionary = {}
static var tex_size := 512
static func release() -> void:
	_tex.clear()
	_mats.clear()

static func compat() -> bool:
	return RenderingServer.get_current_rendering_method() != "forward_plus" and RenderingServer.get_current_rendering_method() != "mobile"

static func _noise(kind: String) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = kind.hash() & 0xffff
	match kind:
		"wood":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.frequency = 0.012
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 5
			n.domain_warp_enabled = true
			n.domain_warp_amplitude = 18.0
		"felt":
			n.noise_type = FastNoiseLite.TYPE_VALUE
			n.frequency = 0.35
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 3
		"leather":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.frequency = 0.06
			n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 2
		"marble":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX
			n.frequency = 0.006
			n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
			n.fractal_octaves = 4
			n.domain_warp_enabled = true
			n.domain_warp_amplitude = 40.0
		"brushed":
			n.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
			n.frequency = 0.08
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 4
		"plaster":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX
			n.frequency = 0.02
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 5
		"fabric":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.frequency = 0.18
			n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 2
		"stone":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX
			n.frequency = 0.03
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 6
		_:
			n.frequency = 0.05
	return n

static func _ramp(a: float, b: float) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(a, a, a))
	g.set_color(1, Color(b, b, b))
	return g

## Shared detail textures per kind: albedo modulation, roughness modulation, normal map.
static func textures(kind: String) -> Dictionary:
	if _tex.has(kind):
		return _tex[kind]
	var n := _noise(kind)
	var sz := 256 if compat() else tex_size
	var spec := {"wood": [0.62, 1.0, 0.75, 1.0, 3.0], "felt": [0.84, 1.0, 0.9, 1.0, 1.2], "leather": [0.8, 1.0, 0.65, 1.0, 5.0],
		"marble": [0.55, 1.0, 0.45, 1.0, 0.25], "brushed": [0.86, 1.0, 0.6, 1.0, 1.2], "plaster": [0.88, 1.0, 0.85, 1.0, 2.0],
		"fabric": [0.78, 1.0, 0.85, 1.0, 3.5], "stone": [0.7, 1.0, 0.7, 1.0, 4.0]}
	var s: Array = spec.get(kind, [0.8, 1.0, 0.8, 1.0, 2.0])
	var mk := func(ramp: Gradient, normal: bool, strength: float) -> NoiseTexture2D:
		var t := NoiseTexture2D.new()
		t.width = sz
		t.height = sz
		t.seamless = true
		t.seamless_blend_skirt = 0.15
		t.noise = n
		t.generate_mipmaps = true
		if normal:
			t.as_normal_map = true
			t.bump_strength = strength
		else:
			t.color_ramp = ramp
		return t
	var d := {"alb": mk.call(_ramp(s[0], s[1]), false, 0.0), "rough": mk.call(_ramp(s[2], s[3]), false, 0.0), "nrm": mk.call(null, true, s[4])}
	if kind == "marble":
		# veins: the ridged noise inverted, so thin bright lines on a darker field
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1)); g.set_color(1, Color(0.78, 0.77, 0.77))
		g.add_point(0.18, Color(0.9, 0.89, 0.89))
		d.alb.color_ramp = g
	_tex[kind] = d
	return d

## A PBR material. kind picks the procedural detail, scale is world repeats per metre.
static func pbr(kind: String, c, rough: float = 0.6, metal: float = 0.0, scale: float = 1.0, emit: float = 0.0, ecol = null) -> StandardMaterial3D:
	var col: Color = c if c is Color else Color.hex((int(c) << 8) | 0xff)
	var key := "%s_%s_%.2f_%.2f_%.2f_%.2f" % [kind, col.to_html(), rough, metal, scale, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	var T := textures(kind)
	m.albedo_color = col
	m.albedo_texture = T.alb
	m.roughness = rough
	m.roughness_texture = T.rough
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic = metal
	m.metallic_specular = 0.5
	m.normal_enabled = true
	m.normal_texture = T.nrm
	m.normal_scale = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	var sc := Vector3.ONE * scale
	match kind:
		"wood": sc = Vector3(0.18, 1.6, 1.6) * scale       # long grain running along x
		"brushed": sc = Vector3(0.12, 3.5, 3.5) * scale    # brushed streaks along x
		"felt": sc = Vector3.ONE * 2.5 * scale
		"fabric": sc = Vector3.ONE * 2.0 * scale
		"leather": sc = Vector3.ONE * 1.6 * scale
		"marble": sc = Vector3.ONE * 0.22 * scale
	m.uv1_scale = sc
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if kind == "felt" or kind == "fabric":
		m.rim_enabled = true
		m.rim = 0.25
		m.rim_tint = 0.6
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col if ecol == null else (ecol if ecol is Color else Color.hex((int(ecol) << 8) | 0xff))
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m

## A Poly Haven texture set (CC0) from res://assets/tex/<name>, world triplanar, tinted. Falls back to pbr("plaster").
static func ph(name: String, c = 0xffffff, rough: float = 1.0, scale: float = 0.5, metal: float = 0.0) -> StandardMaterial3D:
	var col: Color = c if c is Color else Color.hex((int(c) << 8) | 0xff)
	var key := "ph_%s_%s_%.2f_%.2f_%.2f" % [name, col.to_html(), rough, scale, metal]
	if _mats.has(key):
		return _mats[key]
	var d := "res://assets/tex/%s/" % name
	if not ResourceLoader.exists(d + "nor.jpg"):
		return pbr("plaster", col, rough)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if name != "pad_wall" and ResourceLoader.exists(d + "diff.jpg"):
		m.albedo_texture = load(d + "diff.jpg")
	m.normal_enabled = true
	m.normal_texture = load(d + "nor.jpg")
	if name == "pad_wall": m.normal_scale = 0.45
	m.roughness = rough
	if ResourceLoader.exists(d + "rough.jpg"):
		m.roughness_texture = load(d + "rough.jpg")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 6.0
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m

static func upbr(kind: String, c, rough: float = 0.6, metal: float = 0.0, scale: float = 1.0, emit: float = 0.0) -> StandardMaterial3D:
	return pbr(kind, c, rough, metal, scale, emit).duplicate()

# ---------------------------------------------------------------- environment and quality
static func make_env() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#070506")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.37, 0.3)
	env.ambient_light_energy = 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if not compat() else Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12 if not compat() else 1.05
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_strength = 0.9
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.15
	env.glow_hdr_scale = 1.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	for k in 7:
		env.set_glow_level(k, 1.0 if k in [1, 2, 3, 4] else 0.0)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.03
	env.adjustment_saturation = 0.9
	env.adjustment_color_correction = null
	return env

## Soft dark vignette over the 3D view (layer below the UI), mouse-transparent.
static func vignette(parent: Node) -> void:
	var cl := CanvasLayer.new()
	cl.layer = -1
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment(){ vec2 d=(UV-0.5)*vec2(1.0,0.8); float v=smoothstep(0.28,0.78,length(d)); COLOR=vec4(0.0,0.0,0.0,v*0.55); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	cl.add_child(r)
	parent.add_child(cl)

## Picks a level from the GPU name: integrated or old chips get Low or Medium, big Apple and discrete chips get High.
static func auto_level() -> int:
	if compat():
		return LOW
	var a := RenderingServer.get_video_adapter_name().to_lower()
	if a.contains("llvmpipe") or a.contains("lavapipe") or a.contains("swiftshader") or a.contains("software"):
		return MED
	if a.contains("apple"):
		return HIGH if (a.contains("pro") or a.contains("max") or a.contains("ultra")) else MED
	if a.contains("intel"):
		return MED if (a.contains("arc") or a.contains("iris xe")) else LOW
	if a.contains("nvidia") or a.contains("geforce") or a.contains("rtx") or a.contains("radeon rx") or a.contains("radeon pro"):
		return HIGH
	return MED

static func apply(level: int, env: Environment, vp: Viewport, sun: DirectionalLight3D, shadow_lights: Array) -> void:
	var c := compat()
	env.ssao_enabled = level >= MED and not c
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	env.ssil_enabled = level >= HIGH and not c
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.7
	env.ssr_enabled = level >= HIGH and not c
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.25
	env.volumetric_fog_enabled = level >= HIGH and not c
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.9, 0.85, 0.8)
	env.volumetric_fog_emission_energy = 0.0
	env.volumetric_fog_gi_inject = 0.4
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 40.0
	env.volumetric_fog_ambient_inject = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.42 if level >= MED else 0.3
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level] if not c else (Viewport.MSAA_2X if level >= MED else Viewport.MSAA_DISABLED)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == LOW else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false
	vp.scaling_3d_scale = 0.8 if level == LOW else 1.0
	vp.positional_shadow_atlas_size = 4096 if level >= HIGH else 2048
	if sun:
		sun.shadow_enabled = true
		sun.shadow_blur = 1.5 if level >= HIGH else 1.0
		sun.light_angular_distance = 1.2 if level >= HIGH else 0.0
		sun.directional_shadow_max_distance = 30.0
	for l in shadow_lights:
		if is_instance_valid(l):
			l.shadow_enabled = level >= MED and not (c and level < HIGH)
			l.light_size = 0.12 if level >= HIGH else 0.0
			l.shadow_blur = 1.4
	if not c:
		RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][level])
		RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][level])
		RenderingServer.directional_shadow_atlas_set_size(4096 if level >= HIGH else 2048, true)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if level >= HIGH else RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50, 300)
		RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)

static func probe(parent: Node3D, center: Vector3, size: Vector3, ambient: Color) -> ReflectionProbe:
	var p := ReflectionProbe.new()
	p.size = size
	p.position = center
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.interior = true
	p.box_projection = true
	p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	p.ambient_color = ambient
	p.ambient_color_energy = 0.35
	p.max_distance = maxf(size.x, size.z)
	p.cull_mask = 1
	parent.add_child(p)
	return p

## A tiling image texture from a per-pixel callable (used for rugs and paintings). w,h small to stay quick.
static func img_tex(w: int, h: int, f: Callable) -> ImageTexture:
	var img := Image.create(w, h, true, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, f.call(x, y))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
