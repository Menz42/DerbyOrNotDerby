class_name Effets extends Node3D
const dt_jeu := 0.04
var bosselee := false
const N := 4800
var traces := MultiMeshInstance3D.new()
var suivant := 0
var fa := planche("fumee_a"); var fb := planche("fumee_b")
var m_pneu := matiere(1.0); var m_moteur := matiere(1.7); var m_feu := matiere(1.0, 3.0); var m_choc := matiere(0.8)
var bruits := Bruitages.new()
var pneus := {}
var etats := {}
var glisse := {}
var bouffees: Array = []
var eclats: Array = []
var tour_b := 0
var gerbes: Array = []
var racleurs: Array = []
var foyers := {}
var boules: Array = []
var brins: Array = []
var poussieres: GPUParticles3D
var fusees: Array = []
var fuite := {}
var feu_artifice := 0.0
var fusee_t := 0.0
var piste := {}
var terre := Color(0.45, 0.38, 0.28)
var avant := {}
var teinte := Color(0.78, 0.78, 0.8)
var ecran := ColorRect.new()
var secousse := 0.0

func _init() -> void:
	add_child(bruits)
	var sol := GPUParticlesCollisionBox3D.new(); sol.size = Vector3(1400, 2, 1400); sol.position.y = -0.98; add_child(sol)
	poussieres = grains(); add_child(poussieres)
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; var q := PlaneMesh.new(); q.size = Vector2(1, 1); m.mesh = q; m.instance_count = N
	for i in N: m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
	traces.multimesh = m; traces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; traces.custom_aabb = AABB(Vector3(-600, -1, -600), Vector3(1200, 3, 1200))
	var s := ShaderMaterial.new(); s.shader = load("res://trace.gdshader"); traces.material_override = s; add_child(traces)
	var c := CanvasLayer.new(); c.layer = 2; add_child(c); c.add_child(ecran); ecran.set_anchors_preset(Control.PRESET_FULL_RECT); ecran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := ShaderMaterial.new(); v.shader = load("res://vitesse.gdshader"); ecran.material = v; ecran.visible = false

static func planche(n: String) -> ImageTexture: var i := Image.new(); i.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://data/%s.webp.bin" % n)); i.generate_mipmaps(); return ImageTexture.create_from_image(i)
func matiere(dense: float, chaleur := 0.0) -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = load("res://fumee.gdshader"); s.set_shader_parameter("fa", fa); s.set_shader_parameter("fb", fb); s.set_shader_parameter("dense", dense); s.set_shader_parameter("chaleur", chaleur); return s

static func dose() -> float: return [0.45, 1.0, 1.7][Reglages.v.fumee]
func vider() -> void:
	avant.clear(); etats.clear(); glisse.clear(); bruits.neuf(); fuite.clear(); feu_artifice = 0.0
	for k in foyers: foyers[k].queue_free()
	foyers.clear()
	for k in pneus: for p in pneus[k]: if is_instance_valid(p): p.queue_free()
	pneus.clear()
	for i in N: traces.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))

func courbe(P: Array) -> CurveTexture:
	var c := Curve.new()
	for p in P: c.add_point(p)
	var t := CurveTexture.new(); t.curve = c; return t
func voile(P: Array) -> GradientTexture1D:
	var g := Gradient.new(); g.set_offset(0, P[0].x); g.set_color(0, Color(1, 1, 1, P[0].y)); g.set_offset(1, P[-1].x); g.set_color(1, Color(1, 1, 1, P[-1].y))
	for p in P.slice(1, -1): g.add_point(p.x, Color(1, 1, 1, p.y))
	var t := GradientTexture1D.new(); t.gradient = g; return t
func jet(mat: Material, taille: float, vie: float, nombre: int, montee: float, ouvre := 0.3, suit := 0.0) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = nombre; p.lifetime = vie; p.local_coords = false; p.emitting = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	p.visibility_aabb = AABB(Vector3(-30, -3, -30), Vector3(60, 20, 60)); var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(0.85, 0.1, 0.1); m.direction = Vector3(0, 1, 0); m.spread = 45.0; m.initial_velocity_min = 0.3; m.initial_velocity_max = 1.3; m.inherit_velocity_ratio = suit
	m.gravity = Vector3(0.45, montee, 0.2); m.damping_min = 0.5; m.damping_max = 1.2; m.angle_min = -180; m.angle_max = 180; m.angular_velocity_min = -28; m.angular_velocity_max = 28; m.scale_min = 0.65; m.scale_max = 1.25; m.lifetime_randomness = 0.25
	m.turbulence_enabled = true; m.turbulence_noise_strength = 0.9; m.turbulence_noise_scale = 2.4; m.turbulence_influence_min = 0.03; m.turbulence_influence_max = 0.09
	m.scale_curve = courbe([Vector2(0, ouvre), Vector2(0.3, 0.62), Vector2(1, 1.0)]); m.color_ramp = voile([Vector2(0, 0.0), Vector2(0.06, 1.0), Vector2(0.45, 0.72), Vector2(1, 0.0)])
	p.process_material = m; var q := QuadMesh.new(); q.size = Vector2(taille, taille); q.material = mat; p.draw_pass_1 = q; add_child(p); return p


static func ligne(w: float, h: float, force: float) -> QuadMesh:
	var q := QuadMesh.new(); q.size = Vector2(w, h); var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.vertex_color_use_as_albedo = true; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_color = Color(force, force, force); s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED; q.material = s; return q
static func rampe(P: Array) -> GradientTexture1D:
	var g := Gradient.new(); g.set_offset(0, P[0][0]); g.set_color(0, P[0][1]); g.set_offset(1, P[-1][0]); g.set_color(1, P[-1][1])
	for q in P.slice(1, -1): g.add_point(q[0], q[1])
	var t := GradientTexture1D.new(); t.gradient = g; return t
func pluie(nombre: int, vie: float, v0: float, v1: float, maille: Mesh, rebond: float, coup: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = nombre; p.lifetime = vie; p.one_shot = coup; p.explosiveness = 0.95 if coup else 0.0; p.emitting = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_aabb = AABB(Vector3(-25, -3, -25), Vector3(50, 25, 50)); p.collision_base_size = 0.02
	var m := ParticleProcessMaterial.new(); m.direction = Vector3.UP; m.spread = 70.0; m.initial_velocity_min = v0; m.initial_velocity_max = v1; m.gravity = Vector3(0, -9.8, 0); m.lifetime_randomness = 0.5; m.scale_min = 0.5; m.scale_max = 1.3
	if rebond >= 0.0: m.collision_mode = ParticleProcessMaterial.COLLISION_RIGID; m.collision_bounce = rebond; m.collision_friction = 0.25
	p.process_material = m; p.draw_pass_1 = maille; add_child(p); return p
static func ruban(w: float, force: float) -> RibbonTrailMesh:
	var q := RibbonTrailMesh.new(); q.shape = RibbonTrailMesh.SHAPE_CROSS; q.size = w; q.sections = 4; q.section_length = 0.05; q.section_segments = 1; q.curve = Curve.new(); q.curve.add_point(Vector2(0, 1.0)); q.curve.add_point(Vector2(1, 0.1)); var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.vertex_color_use_as_albedo = true
	s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_color = Color(force, force, force); s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.use_particle_trails = true; q.material = s; return q
func etincelle(nombre: int, vie: float, v0: float, v1: float, coup: bool) -> GPUParticles3D:
	var p := pluie(nombre, vie, v0, v1, ruban(0.009, 3.6), 0.42, coup); p.trail_enabled = true; p.trail_lifetime = 0.045; var m: ParticleProcessMaterial = p.process_material; m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.22; if coup: p.explosiveness = 0.82
	m.scale_min = 0.3; m.scale_max = 1.5; m.damping_min = 0.4; m.damping_max = 1.6
	m.color_ramp = rampe([[0.0, Color(1, 0.95, 0.75)], [0.25, Color(1, 0.72, 0.28)], [0.6, Color(1, 0.33, 0.06, 0.9)], [1.0, Color(0.7, 0.08, 0.01, 0.0)]]); return p
func gerbe(ou: Vector3, vers: Vector3, f: float) -> void:
	if gerbes.is_empty():
		for i in 6: gerbes.append(etincelle(260, 1.35, 2.5, 15.0, true)); braises.append(braise()); var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.62, 0.25); l.omni_range = 9.0; l.light_energy = 0.0; l.visible = false; add_child(l); eclairs.append([l, 0.0])
	f *= [0.6, 1.0, 1.6][Reglages.v.etincelles]; tour_e += 1; var b: GPUParticles3D = braises[tour_e % 6]; b.visible = true; b.global_position = ou; b.amount_ratio = clampf(f * 0.8, 0.1, 1.0); b.restart()
	eclairs[tour_e % 6][0].global_position = ou + Vector3(0, 0.5, 0); eclairs[tour_e % 6][1] = clampf(f, 0.2, 1.0)
	var p: GPUParticles3D = gerbes[tour_e % 6]; p.visible = true; p.global_position = ou; p.process_material.direction = (vers * Vector3(1, 0, 1) * 0.8 + Vector3(0, 0.75, 0)).normalized(); p.amount_ratio = clampf(f, 0.12, 1.0); p.restart()
var braises: Array = []; var eclairs: Array = []; var tour_e := 0
func braise() -> GPUParticles3D:
	var q := QuadMesh.new(); q.size = Vector2(0.018, 0.018); var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.vertex_color_use_as_albedo = true; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_color = Color(3.2, 3.2, 3.2); s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var t := GradientTexture2D.new(); t.width = 32; t.height = 32; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(0.5, 0.0); t.gradient = Gradient.new(); t.gradient.set_color(0, Color.WHITE); t.gradient.set_color(1, Color(1, 1, 1, 0)); s.albedo_texture = t; q.material = s
	var p := pluie(46, 2.4, 1.5, 8.0, q, 0.5, true); p.process_material.color_ramp = rampe([[0.0, Color(1, 0.85, 0.5)], [0.3, Color(1, 0.45, 0.12)], [0.75, Color(0.8, 0.12, 0.02, 0.8)], [1.0, Color(0.3, 0.02, 0.0, 0.0)]]); return p
func racler(k: int, ou: Vector3, vers: Vector3, duree := 0.16, f := 1.0) -> void:
	if racleurs.is_empty(): for i in 5: var p := etincelle(130, 0.85, 1.5, 7.5, false); p.process_material.spread = 24.0; racleurs.append([p, -1, 0.0])
	var libre: Array = racleurs[0]
	for q in racleurs:
		if q[1] == k: libre = q; break
		if q[2] < libre[2]: libre = q
	libre[1] = k; libre[2] = duree; var p: GPUParticles3D = libre[0]; p.visible = true; p.global_position = ou; p.process_material.direction = (vers.normalized() + Vector3(0, 0.35, 0)).normalized(); p.process_material.initial_velocity_max = clampf(vers.length() * 0.55, 3.0, 12.0); p.amount_ratio = clampf(f, 0.1, 1.0); p.emitting = true
func mottes() -> GPUParticles3D:
	var b := PrismMesh.new(); b.size = Vector3(0.07, 0.06, 0.05); var s := StandardMaterial3D.new(); s.vertex_color_use_as_albedo = true; s.roughness = 1.0; b.material = s
	var p := pluie(60, 1.1, 2.0, 7.0, b, 0.12, false); var m: ParticleProcessMaterial = p.process_material; m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(0.8, 0.05, 0.1); m.spread = 28.0; m.scale_min = 0.25; m.scale_max = 1.6; m.angular_velocity_min = -600; m.angular_velocity_max = 600
	m.color_initial_ramp = rampe([[0.0, Color(terre.r * 0.35, terre.g * 0.32, terre.b * 0.3)], [1.0, Color(terre.r * 0.8, terre.g * 0.8, terre.b * 0.7)]]); return p
func paille(ou: Vector3) -> void:
	if brins.is_empty():
		for i in 3:
			var q := QuadMesh.new(); q.size = Vector2(0.011, 0.17); var s := StandardMaterial3D.new(); s.albedo_color = Color(0.8, 0.62, 0.26); s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.roughness = 1.0; q.material = s; var p := pluie(260, 2.6, 1.0, 6.5, q, 0.05, true); var m: ParticleProcessMaterial = p.process_material
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(0.6, 0.35, 0.6); m.gravity = Vector3(0.4, -4.2, 0.2); m.damping_min = 1.2; m.damping_max = 3.2; m.angle_min = -180; m.angle_max = 180; m.angular_velocity_min = -300; m.angular_velocity_max = 300; m.turbulence_enabled = true; m.turbulence_noise_strength = 1.4; brins.append(p)
	var p: GPUParticles3D = brins[tour_b % 3]; tour_b += 1; p.visible = true; p.global_position = ou + Vector3(0, 0.3, 0); p.restart()
func exploser(ou: Vector3, f := 1.0) -> void:
	if boules.is_empty():
		for i in 3:
			var a := jet(m_boule, 3.4, 0.95, 34, 3.0, 0.35); var b := jet(m_noire, 5.0, 2.6, 22, 2.4, 0.3); for q in [a, b]: q.one_shot = true; q.explosiveness = 0.88; q.process_material.emission_box_extents = Vector3(0.9, 0.4, 0.9); q.process_material.spread = 80.0; q.process_material.damping_min = 2.5; q.process_material.damping_max = 5.0
			a.process_material.initial_velocity_min = 2.0; a.process_material.initial_velocity_max = 9.0; a.process_material.color = Color(1, 1, 1, 0.95); b.process_material.initial_velocity_min = 1.0; b.process_material.initial_velocity_max = 5.0; b.process_material.color = Color(0.06, 0.056, 0.054, 0.55)
			m_boule.render_priority = 3; b.process_material.color_ramp = voile([Vector2(0, 0.0), Vector2(0.07, 0.1), Vector2(0.18, 0.95), Vector2(0.5, 0.7), Vector2(1, 0.0)])
			var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.58, 0.22); l.omni_range = 30.0; l.light_energy = 0.0; add_child(l); boules.append([a, b, l, 9.0])
	var q: Array = boules[tour_b % 3]; tour_b += 1; for i in 2: q[i].visible = true; q[i].global_position = ou + Vector3(0, 0.7, 0); q[i].amount_ratio = clampf(f, 0.3, 1.0); q[i].restart()
	q[2].global_position = ou + Vector3(0, 2.0, 0); q[3] = 0.0; gerbe(ou, Vector3.UP, 1.0); secousse = minf(1.0, secousse + clampf(1.4 - ou.distance_to(get_viewport().get_camera_3d().global_position) / 40.0, 0.0, 1.0)); bruits.explosion(ou, f)
var m_boule := matiere(1.2, 4.5); var m_noire := matiere(1.8)
func grains() -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = 220; p.lifetime = 7.0; p.preprocess = 4.0; p.local_coords = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 20, 60)); var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(17, 3.2, 17); m.direction = Vector3(1, 0.1, 0.4); m.spread = 60.0; m.initial_velocity_min = 0.1; m.initial_velocity_max = 0.6; m.gravity = Vector3(0.05, -0.01, 0.03); m.turbulence_enabled = true; m.turbulence_noise_strength = 0.5; m.turbulence_noise_scale = 3.0; m.scale_min = 0.4; m.scale_max = 1.6
	m.color_ramp = voile([Vector2(0, 0.0), Vector2(0.2, 1.0), Vector2(0.8, 1.0), Vector2(1, 0.0)]); p.process_material = m; var q := QuadMesh.new(); q.size = Vector2(0.022, 0.022); var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.vertex_color_use_as_albedo = true; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.albedo_color = Color(1.25, 1.1, 0.8, 0.5)
	s.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; s.distance_fade_min_distance = 0.6; s.distance_fade_max_distance = 2.2; var t := GradientTexture2D.new(); t.width = 32; t.height = 32; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(0.5, 0.0); t.gradient = Gradient.new(); t.gradient.set_color(0, Color.WHITE); t.gradient.set_color(1, Color(1, 1, 1, 0)); s.albedo_texture = t; q.material = s; p.draw_pass_1 = q; return p
func fusee(ou: Vector3) -> void:
	if fusees.is_empty():
		for i in 5:
			var p := pluie(260, 2.3, 9.0, 15.0, ligne(0.1, 0.85, 6.0), -1.0, true); p.explosiveness = 1.0; p.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80)); var m: ParticleProcessMaterial = p.process_material; m.spread = 180.0; m.gravity = Vector3(0, -3.0, 0); m.damping_min = 3.0; m.damping_max = 5.5; m.particle_flag_align_y = true; m.lifetime_randomness = 0.3; fusees.append(p)
	var p: GPUParticles3D = fusees[tour_b % 5]; tour_b += 1; var c := Color.from_hsv(randf(), randf_range(0.45, 0.9), 1.0); p.visible = true; p.global_position = ou; p.process_material.color_ramp = rampe([[0.0, Color(1, 1, 1)], [0.12, c], [0.65, Color(c.r, c.g, c.b, 0.85)], [1.0, Color(c.r, c.g * 0.5, c.b * 0.4, 0.0)]]); p.restart(); bruits.artifice(ou)


func poudre() -> GPUParticles3D:
	var p := jet(m_choc, 2.6, 0.95, 12, 0.35, 0.3); p.one_shot = true; p.explosiveness = 0.92; var m: ParticleProcessMaterial = p.process_material
	m.emission_box_extents = Vector3(0.7, 0.25, 0.7); m.spread = 88.0; m.initial_velocity_min = 1.2; m.initial_velocity_max = 5.0; m.damping_min = 3.0; m.damping_max = 5.0; return p
func morceaux() -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = 170; p.lifetime = 2.8; p.collision_base_size = 0.02; p.one_shot = true; p.explosiveness = 0.97; p.emitting = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 12, 24))
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(0.5, 0.2, 0.5); m.direction = Vector3.UP; m.spread = 78.0; m.initial_velocity_min = 1.5; m.initial_velocity_max = 8.5; m.gravity = Vector3(0, -9.8, 0)
	m.angle_min = -180; m.angle_max = 180; m.angular_velocity_min = -900; m.angular_velocity_max = 900; m.scale_min = 0.35; m.scale_max = 1.4; m.damping_min = 0.2; m.damping_max = 0.8; m.collision_mode = ParticleProcessMaterial.COLLISION_RIGID; m.collision_bounce = 0.35; m.collision_friction = 0.35
	var g := Gradient.new(); g.set_color(0, Color(0.75, 0.92, 0.95)); g.set_color(1, Color(0.95, 0.98, 1.0)); g.add_point(0.55, Color(0.35, 0.42, 0.45)); var t := GradientTexture1D.new(); t.gradient = g; m.color_initial_ramp = t
	p.process_material = m; var q := PrismMesh.new(); q.size = Vector3(0.055, 0.075, 0.006); var s := StandardMaterial3D.new(); s.vertex_color_use_as_albedo = true; s.metallic = 0.55; s.roughness = 0.06; s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; q.material = s; p.draw_pass_1 = q; add_child(p); return p
func eclater(ou: Vector3, dv: float, peinture := Color(0.5, 0.5, 0.5)) -> void:
	if bouffees.is_empty(): for i in 6: bouffees.append(poudre()); eclats.append(morceaux())
	var p: GPUParticles3D = bouffees[tour_b % 6]; var e: GPUParticles3D = eclats[tour_b % 6]; tour_b += 1; var f := clampf((dv - 3.0) / 9.0, 0.0, 1.0); p.visible = true; e.visible = true
	p.global_position = Vector3(ou.x, 0.45, ou.z); p.amount_ratio = lerpf(0.3, 1.0, f); p.process_material.color = Color(terre.r * 0.6 + 0.24, terre.g * 0.6 + 0.24, terre.b * 0.6 + 0.24, lerpf(0.12, 0.3, f) * dose()); p.restart()
	e.process_material.color_initial_ramp = rampe([[0.0, Color(0.75, 0.92, 0.95)], [0.42, Color(0.55, 0.66, 0.7)], [0.46, peinture], [0.8, peinture.darkened(0.25)], [0.84, Color(0.03, 0.03, 0.03)], [1.0, Color(0.05, 0.05, 0.05)]])
	if dv > 4.0: e.global_position = ou; e.amount_ratio = lerpf(0.25, 1.0, f); e.restart()

var brouillons := []
func essai_fini() -> void:
	for q in eclairs: q[0].visible = false; q[1] = 0.0
	for q in bouffees + eclats + gerbes + braises + brins + fusees: q.emitting = false; q.visible = false
	for q in racleurs: q[0].emitting = false; q[0].visible = false; q[1] = -1; q[2] = 0.0
	for q in boules: q[0].visible = false; q[1].visible = false; q[2].light_energy = 0.0; q[3] = 9.0
	secousse = 0.0
	for q in brouillons: q.queue_free()
	brouillons.clear(); traces.multimesh.set_instance_transform(suivant, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))); ecran.visible = false
func essai(ou: Vector3) -> void:
	for q in [jet(m_pneu, 2.1, 1.5, 28, 0.6), jet(m_moteur, 1.0, 1.8, 22, 1.7), jet(m_feu, 0.9, 0.6, 12, 2.0)]:
		q.global_position = ou; q.emitting = true; brouillons.append(q)
	eclater(ou, 12.0); racler(-2, ou, Vector3.UP); paille(ou); bruits.muet = true; exploser(ou); fusee(ou); bruits.muet = false; var mo := mottes(); mo.global_position = ou; mo.emitting = true; brouillons.append(mo)
	traces.multimesh.set_instance_transform(suivant, Transform3D(Basis.IDENTITY, Vector3(ou.x, 0.05, ou.z))); traces.multimesh.set_instance_color(suivant, Color(1, 1, 1, 0.3))
	ecran.visible = true; ecran.material.set_shader_parameter("force", 0.01)


func voiture(k: int, v: Voiture, qualite: int) -> void:
	var t := v.cible_t; var d := v.cible_t.origin - v.avant_t.origin
	if d.length() > 6.0: avant.erase(k); etats.erase(k); return
	heurter(k, v, d * 25.0)
	var cote := t.basis.x; var av := -t.basis.y; var lat := absf(d.dot(cote)) * 25.0; var vit := absf(d.dot(av)) * 25.0
	var glisse_ := clampf((lat - 1.3) / 4.0, 0.0, 1.0)
	glisse_ = maxf(glisse_, clampf((-v.moteur.a - 9.0) / 9.0, 0.0, 1.0) if vit > 4.0 else 0.0)
	glisse_ = maxf(glisse_, clampf((v.moteur.a - 5.0) / 7.0, 0.0, 0.8) if vit < 9.0 and vit > 0.6 else 0.0)
	var a_terre := t.basis.z.dot(Vector3.DOWN) > 0.7 and t.origin.y < 1.0
	var R := []
	for r in Voiture.ROUES:
		var p := Voiture.pt((v.som[r[0]] + v.som[r[1]]) / 2.0) if v.som.size() == 103 else Vector3(r[2] * 0.7, -1.35 if r[3] else 1.35, 0); p.x -= r[2] * 0.15; var w := t * p; w.y = 0.0; R.append(w)
	if avant.has(k) and glisse_ > 0.05 and a_terre:
		for i in 4:
			if i < 2 and glisse_ < 0.35: continue
			var a: Vector3 = avant[k][i]; var b: Vector3 = R[i]; var l := a.distance_to(b)
			if l < 0.03 or l > 3.0: continue
			var x := (b - a) / l; var z := x.cross(Vector3.UP)
			traces.multimesh.set_instance_transform(suivant, Transform3D(Basis(z * 0.21, Vector3.UP, x * (l + 0.005)), (a + b) / 2.0 + Vector3(0, 0.046 + 0.004 * (suivant % 4), 0)))
			traces.multimesh.set_instance_color(suivant, Color(1, 1, 1, glisse_ * 0.75)); suivant = (suivant + 1) % N
	avant[k] = R; glisse[k] = [glisse_ if a_terre else 0.0, d.length() * 25.0]
	if not pneus.has(k):
		pneus[k] = [jet(m_pneu, 2.9, 1.15, 26, 0.6, 0.3, 0.1), jet(m_moteur, 2.1, 1.5, 24, 2.4, 0.28, 0.22), jet(m_feu, 1.05, 0.62, 22, 3.2, 0.55, 0.55), mottes()]
		pneus[k][1].process_material.emission_box_extents = Vector3(0.38, 0.05, 0.25); pneus[k][2].process_material.emission_box_extents = Vector3(0.42, 0.04, 0.3); pneus[k][2].process_material.scale_curve = courbe([Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 0.35)])
	var pn: GPUParticles3D = pneus[k][0]; var ca: GPUParticles3D = pneus[k][1]; var fe: GPUParticles3D = pneus[k][2]
	var herbe := piste.size() > 0 and not piste.has(Abords.cle(t.origin.x, t.origin.z)); var fum := maxf(glisse_, 0.45 if herbe and vit > 7.0 else 0.0)
	pn.emitting = fum > 0.22 and a_terre and qualite >= 1; pn.amount_ratio = clampf(fum, 0.2, 1.0); var cf := terre.lerp(Color(0.6, 0.55, 0.48), 0.3) if herbe else teinte; pn.process_material.color = Color(cf.r, cf.g, cf.b, (0.05 + 0.17 * fum) * dose())
	var mal := 0.0
	if v.degat.size() == 103: for i in [36, 37, 44, 45, 52, 53, 54, 55]: mal += v.degat[i] / 8.0
	ca.emitting = mal > 0.11 or v.epave; ca.amount_ratio = clampf((mal - 0.08) * 5.0, 0.25, 1.0); var noir := 1.0 if v.epave else clampf((mal - 0.2) * 6.0, 0.0, 1.0); var n := lerpf(0.8, 0.06, noir); ca.process_material.color = Color(n, n, n * 1.02, lerpf(0.16, 0.42, noir) * dose())
	for q in v.coups: mal += maxf(0.0, -q.y - 1.0) * q.w * 0.1
	var mo: GPUParticles3D = pneus[k][3]; mo.emitting = a_terre and vit > 5.0 and (herbe or bosselee and glisse_ > 0.3); mo.amount_ratio = clampf(vit / 25.0, 0.2, 1.0); mo.process_material.direction = (-av * 0.8 + Vector3(0, 0.9, 0)).normalized(); mo.process_material.initial_velocity_max = clampf(vit * 0.4, 3.0, 9.0)
	v.salir(dt_jeu * ((0.05 if herbe else 0.006) if vit > 4.0 else 0.0))
	if v.traine and a_terre and vit > 3.0: racler(100 + k, t * v.traine.position * Vector3(1, 0, 1) + Vector3(0, 0.03, 0), -d.normalized() * vit, 0.1, clampf(vit / 20.0, 0.15, 0.7)); bruits.trainer(k, t.origin, vit)
	if mal > 0.085 and vit > 0.5:
		fuite[k] = fuite.get(k, 0.0) + d.length()
		if fuite[k] > 0.8: fuite[k] = randf_range(-0.8, 0.3); var ta := randf_range(0.1, 0.34); var ou := t * Vector3(randf_range(-0.3, 0.3), -1.4, 0); traces.multimesh.set_instance_transform(suivant, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(ta, 1, ta * randf_range(1.0, 1.9))), Vector3(ou.x, 0.05, ou.z))); traces.multimesh.set_instance_color(suivant, Color(0, 0, 0, 0.9)); suivant = (suivant + 1) % N
	fe.emitting = Reglages.v.feu > 0 and (v.epave or mal > (0.38 if Reglages.v.feu == 1 else 0.24)); fe.amount_ratio = 1.0 if v.epave else clampf((mal - 0.2) * 4.0, 0.3, 1.0)

func heurter(k: int, v: Voiture, vit: Vector3) -> void:
	var t0 := v.cible_t; var a: Vector3 = etats.get(k, [vit])[0]; etats[k] = [vit, v]; var dv := (vit - a) * Vector3(1, 0, 1); var f := dv.length()
	if f > 34.0: return
	if f > 0.9 and f < 3.0 and vit.length() > 6.0:
		if k == 0: bruits.frottement(f)
		var cote := t0.basis.x * signf(-dv.dot(t0.basis.x)); if absf(dv.normalized().dot(t0.basis.x)) > 0.55 and t0.origin.distance_to(get_viewport().get_camera_3d().global_position) < 60.0: racler(k, t0.origin + cote * 0.88 - t0.basis.y * randf_range(-1.6, 1.8) + Vector3(0, randf_range(0.25, 0.6), 0), -vit * 0.8 - cote * 2.0, 0.18, clampf(f / 2.5, 0.3, 1.0))
	if f < 3.0: return
	var t := v.cible_t; var ou := t.origin - dv / f * (0.9 + 1.1 * absf((dv / f).dot(t.basis.y))) + Vector3(0, 0.6, 0); bruits.choc(k, f, ou); choque.emit(k, f, ou); v.marquer(ou, dv / f, f)
	if ou.distance_to(get_viewport().get_camera_3d().global_position) < 75.0: eclater(ou, f, v.teinte_toit.srgb_to_linear()); if f > 3.4: gerbe(ou, -dv / f + vit.normalized() * 0.5, (f - 2.4) / 8.0)
signal choque(k: int, dv: float, ou: Vector3)

func foyer(k: int, fe: GPUParticles3D, ou: Vector3) -> void:
	if not fe.emitting:
		if foyers.has(k): foyers[k].visible = false
	else:
		if not foyers.has(k): var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.52, 0.18); l.omni_range = 9.0; l.distance_fade_enabled = true; l.distance_fade_begin = 45.0; l.distance_fade_length = 10.0; add_child(l); foyers[k] = l
		foyers[k].visible = true; foyers[k].global_position = ou; foyers[k].light_energy = 3.2 * fe.amount_ratio * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.021 + k) + 0.2 * sin(Time.get_ticks_msec() * 0.047))
func absente(k: int) -> void:
	avant.erase(k)
	etats.erase(k); glisse.erase(k)
	if pneus.has(k): for p in pneus[k]: p.emitting = false

func image(dt: float, vit: float, qualite: int) -> void:
	for k in pneus:
		if not etats.has(k): continue
		var v: Voiture = etats[k][1]
		if not is_instance_valid(v): continue
		var t := v.transform; var cote := t.basis.x; var B := Basis(cote, Vector3.UP, cote.cross(Vector3.UP)).orthonormalized()
		pneus[k][0].global_transform = Transform3D(B, t * Vector3(0, 1.35, 0) * Vector3(1, 0, 1) + Vector3(0, 0.22, 0)); pneus[k][1].global_transform = Transform3D(B, t * Vector3(0, -1.75, -0.75)); pneus[k][2].global_transform = Transform3D(B, t * Vector3(0, -1.65, -0.72)); pneus[k][3].global_transform = Transform3D(B, t * Vector3(0, 1.5, 0) * Vector3(1, 0, 1) + Vector3(0, 0.12, 0)); foyer(k, pneus[k][2], t * Vector3(0, -1.5, -1.2))
	for q in racleurs:
		q[2] -= dt
		if q[2] <= 0.0 and q[0].emitting: q[0].emitting = false; q[1] = -1
	for q in eclairs: q[1] = maxf(0.0, q[1] - dt * 7.0); q[0].light_energy = 14.0 * q[1] * q[1]; q[0].visible = q[1] > 0.0
	for q in boules: if q[3] < 2.0: q[3] += dt; q[2].light_energy = 26.0 * maxf(0.0, 1.0 - q[3] / 0.5) ** 1.5 + (3.0 * randf_range(0.7, 1.0) * maxf(0.0, 1.0 - q[3] / 1.4))
	var cam := get_viewport().get_camera_3d(); if cam: poussieres.global_position = cam.global_position - cam.global_basis.z * 9.0 * Vector3(1, 0, 1) + Vector3(0, 0.6, 0)
	if feu_artifice > 0.0:
		feu_artifice -= dt; fusee_t -= dt
		if fusee_t <= 0.0 and cam: fusee_t = randf_range(0.35, 1.0); var a := randf_range(-0.5, 0.5); var av := (-cam.global_basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, a); fusee(cam.global_position + av * randf_range(75.0, 120.0) + Vector3(0, randf_range(32.0, 55.0), 0))
	if Reglages.v.secousses == 0: secousse = 0.0
	secousse = maxf(0.0, secousse - dt * 2.6); var f := clampf((vit - 15.0) / 18.0, 0.0, 1.0)
	ecran.visible = qualite >= 4 and f > 0.7; ecran.material.set_shader_parameter("force", (f - 0.6) * 0.5)
