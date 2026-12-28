class_name Effets extends Node3D
# Traces de gomme, fumee des pneus, moteur qui fume, etincelles au sol, vitesse. Tout part du mouvement reel des voitures.
const N := 3600                      # morceaux de trace gardes au sol
var traces := MultiMeshInstance3D.new()
var suivant := 0
var bouffee: Texture2D               # nuage doux et irregulier
var pneus := {}                      # voiture -> [particules roues, particules capot]
var avant := {}                      # voiture -> 4 positions de roue
var teinte := Color(0.78, 0.78, 0.80)
var ecran := ColorRect.new()
var secousse := 0.0

func _init() -> void:
	bouffee = nuage()
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; var q := PlaneMesh.new(); q.size = Vector2(1, 1); m.mesh = q; m.instance_count = N
	for i in N: m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
	traces.multimesh = m; traces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; traces.custom_aabb = AABB(Vector3(-600, -1, -600), Vector3(1200, 3, 1200))
	var s := ShaderMaterial.new(); s.shader = load("res://trace.gdshader"); traces.material_override = s; add_child(traces)
	var c := CanvasLayer.new(); c.layer = 2; add_child(c); c.add_child(ecran); ecran.set_anchors_preset(Control.PRESET_FULL_RECT); ecran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := ShaderMaterial.new(); v.shader = load("res://vitesse.gdshader"); ecran.material = v; ecran.visible = false

func nuage() -> Texture2D:
	var b := FastNoiseLite.new(); b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; b.frequency = 0.035; b.fractal_octaves = 4; b.seed = 7; var im := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var p := (Vector2(x, y) - Vector2(63.5, 63.5)) / 64.0; var n := b.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((1.0 - p.length()) * 1.7 - (1.0 - n) * 0.9, 0.0, 1.0); var l := clampf(0.62 + n * 0.45 - p.y * 0.22, 0.0, 1.0)
			im.set_pixel(x, y, Color(l, l, l, a * a * (3.0 - 2.0 * a)))
	im.generate_mipmaps(); return ImageTexture.create_from_image(im)

func vider() -> void:
	avant.clear()
	for k in pneus: for p in pneus[k]: if is_instance_valid(p): p.queue_free()
	pneus.clear()
	for i in N: traces.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))

func jet(taille: float, vie: float, nombre: int, montee: float) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = nombre; p.lifetime = vie; p.local_coords = false; p.emitting = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-25, -3, -25), Vector3(50, 15, 50)); var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(0.85, 0.12, 0.08); m.direction = Vector3(0, 1, 0); m.spread = 40.0; m.initial_velocity_min = 0.3; m.initial_velocity_max = 1.1
	m.gravity = Vector3(0.35, montee, 0.15); m.damping_min = 0.6; m.damping_max = 1.4; m.angle_min = -180; m.angle_max = 180; m.angular_velocity_min = -35; m.angular_velocity_max = 35; m.scale_min = 0.6; m.scale_max = 1.25
	var c := Curve.new(); c.add_point(Vector2(0, 0.25)); c.add_point(Vector2(0.35, 0.7)); c.add_point(Vector2(1, 1.0)); var ct := CurveTexture.new(); ct.curve = c; m.scale_curve = ct
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.10, Color(1, 1, 1, 0.55)); g.add_point(0.45, Color(1, 1, 1, 0.28)); var gt := GradientTexture1D.new(); gt.gradient = g; m.color_ramp = gt
	p.process_material = m; var q := QuadMesh.new(); q.size = Vector2(taille, taille); q.material = voile(); p.draw_pass_1 = q; add_child(p); return p

func voile() -> StandardMaterial3D:
	var s := StandardMaterial3D.new(); s.albedo_texture = bouffee; s.vertex_color_use_as_albedo = true; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	s.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; s.roughness = 1.0; s.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; s.proximity_fade_enabled = true; s.proximity_fade_distance = 0.7; s.backlight_enabled = true; s.backlight = Color(0.5, 0.5, 0.5); return s

# Une fois par image du jeu et par voiture.
func voiture(k: int, v: Voiture, qualite: int) -> void:
	var t := v.cible_t; var d := v.cible_t.origin - v.avant_t.origin
	if d.length() > 6.0: avant.erase(k); return
	var cote := t.basis.x; var av := -t.basis.y; var lat := absf(d.dot(cote)) * 25.0; var vit := absf(d.dot(av)) * 25.0
	var glisse := clampf((lat - 1.3) / 4.0, 0.0, 1.0)
	glisse = maxf(glisse, clampf((-v.moteur.a - 9.0) / 9.0, 0.0, 1.0) if vit > 4.0 else 0.0)            # roues bloquees
	glisse = maxf(glisse, clampf((v.moteur.a - 5.0) / 7.0, 0.0, 0.8) if vit < 9.0 and vit > 0.6 else 0.0)  # patinage au depart
	var a_terre := t.basis.z.dot(Vector3.DOWN) > 0.7 and t.origin.y < 1.0
	var R := []
	for r in Voiture.ROUES:
		var p := Voiture.pt((v.som[r[0]] + v.som[r[1]]) / 2.0) if v.som.size() == 103 else Vector3(r[2] * 0.7, -1.35 if r[3] else 1.35, 0); p.x -= r[2] * 0.15; var w := t * p; w.y = 0.0; R.append(w)
	if avant.has(k) and glisse > 0.05 and a_terre:
		for i in 4:
			if i < 2 and glisse < 0.35: continue
			var a: Vector3 = avant[k][i]; var b: Vector3 = R[i]; var l := a.distance_to(b)
			if l < 0.03 or l > 3.0: continue
			var x := (b - a) / l; var z := x.cross(Vector3.UP)
			traces.multimesh.set_instance_transform(suivant, Transform3D(Basis(z * 0.21, Vector3.UP, x * (l + 0.005)), (a + b) / 2.0 + Vector3(0, 0.046 + 0.004 * (suivant % 4), 0)))
			traces.multimesh.set_instance_color(suivant, Color(1, 1, 1, glisse * 0.75)); suivant = (suivant + 1) % N
	avant[k] = R
	if not pneus.has(k):
		pneus[k] = [jet(2.1, 1.5, 28, 0.6), jet(1.0, 1.8, 22, 1.7)]
		pneus[k][1].process_material.emission_box_extents = Vector3(0.35, 0.05, 0.25)
	var pn: GPUParticles3D = pneus[k][0]; var ca: GPUParticles3D = pneus[k][1]
	pn.emitting = glisse > 0.12 and a_terre and qualite >= 1; pn.amount_ratio = clampf(glisse, 0.15, 1.0)
	pn.global_transform = Transform3D(Basis(cote, Vector3.UP, cote.cross(Vector3.UP)).orthonormalized(), t * Vector3(0, 1.35, 0) * Vector3(1, 0, 1) + Vector3(0, 0.15, 0)); pn.process_material.color = Color(teinte.r, teinte.g, teinte.b, 0.25 + 0.4 * glisse)
	var mal := 0.0      # avant enfonce : le moteur fume, de plus en plus noir
	if v.degat.size() == 103: for i in [36, 37, 44, 45, 52, 53, 54, 55]: mal += v.degat[i] / 8.0
	ca.emitting = mal > 0.055; ca.amount_ratio = clampf((mal - 0.04) * 9.0, 0.2, 1.0); ca.global_transform = Transform3D(Basis(cote, Vector3.UP, cote.cross(Vector3.UP)).orthonormalized(), t * Vector3(0, -1.75, -0.75))
	var n := lerpf(0.85, 0.10, clampf((mal - 0.07) * 9.0, 0.0, 1.0)); ca.process_material.color = Color(n, n, n, 0.55)

func absente(k: int) -> void:
	avant.erase(k)
	if pneus.has(k): pneus[k][0].emitting = false; pneus[k][1].emitting = false

func image(dt: float, vit: float, qualite: int) -> void:
	secousse = maxf(0.0, secousse - dt * 2.6); var f := clampf((vit - 15.0) / 18.0, 0.0, 1.0)
	ecran.visible = qualite >= 2 and f > 0.7; ecran.material.set_shader_parameter("force", (f - 0.6) * 0.5)
