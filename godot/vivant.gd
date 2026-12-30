class_name Vivant extends Node3D
const LOIN := 95.0
var gens := []
var mm := {}
var dirigeable: Node3D
var oiseaux: MultiMeshInstance3D
var centre := Vector2.ZERO
var rayon := 150.0
var ferveur := 0.0
var ola := 0.0
var neuf := true
var drapeau := 0
var jaune := 0.0
var rythme := 0.0
static var formes := {}
static var corps_ := {}
static var fin := true
const PRES := 20.0
const OMBRE := 34.0


static func tube(s: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, c: Color, plat := 1.0) -> void:
	var d := (b - a).normalized(); var u := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.UP).normalized(); var v := d.cross(u); var L := []
	var nb := 3 if fin else 1
	for i in nb: var t := PI / 2 * (1.0 - i / float(nb)); L.append([a - d * ra * sin(t) * 0.8, ra * cos(t), -sin(t)])
	L.append([a, ra, 0.0]); L.append([b, rb, 0.0])
	for i in range(1, nb + 1): var t := PI / 2 * i / float(nb); L.append([b + d * rb * sin(t) * 0.8, rb * cos(t), sin(t)])
	anneaux(s, L, u, v, d, c, plat)
static func anneaux(s: SurfaceTool, L: Array, u: Vector3, v: Vector3, d: Vector3, c: Color, plat: float) -> void:
	var N := 9 if fin else 5
	var pt := func(i: int, k: int) -> Array:
		var a := TAU * k / N; var r := u * cos(a) + v * sin(a); var p: Vector3 = L[i][0] + r * L[i][1]; p.z = L[i][0].z + (p.z - L[i][0].z) * plat
		return [p, (r * sqrt(maxf(0.0, 1.0 - L[i][2] * L[i][2])) + d * L[i][2]).normalized()]
	for i in L.size() - 1:
		for k in N:
			var q := [pt.call(i, k), pt.call(i, k + 1), pt.call(i + 1, k), pt.call(i + 1, k + 1)]
			for j in [0, 1, 2, 1, 3, 2]: s.set_color(c); s.set_normal(q[j][1]); s.add_vertex(q[j][0])
static func boule(s: SurfaceTool, m: Vector3, r: Vector3, c: Color, bas := -1.0) -> void:
	var ni := 7 if fin else 4; var nk := 10 if fin else 6
	for i in ni:
		for k in nk:
			var q := []
			for e in [[i, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]:
				var t: float = lerpf(asin(clampf(bas, -1, 1)), PI / 2, e[0] / float(ni)); var a: float = TAU * e[1] / float(nk); var n := Vector3(cos(t) * cos(a), sin(t), cos(t) * sin(a)); q.append([m + n * r, (n / r).normalized()])
			for j in [0, 1, 2, 1, 3, 2]: s.set_color(c); s.set_normal(q[j][1]); s.add_vertex(q[j][0])
static func boite(s: SurfaceTool, m: Vector3, h: Vector3, c: Color) -> void:
	for a in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[a] = sg; var u := Vector3.ZERO; u[(a + 1) % 3] = h[(a + 1) % 3]; var v := Vector3.ZERO; v[(a + 2) % 3] = h[(a + 2) % 3] * sg; var o := m + n * h[a]
			for p in [o - u - v, o - u + v, o + u - v, o + u - v, o - u + v, o + u + v]: s.set_color(c); s.set_normal(n); s.add_vertex(p)


static func forme(genre: String, f := true) -> ArrayMesh:
	var cle := genre + ("" if f else "-simple")
	if formes.has(cle): return formes[cle]
	fin = f
	if f:
		if corps_.is_empty(): corps_ = Objets.tableaux("gens")
		var A: Array = corps_[genre]; var z := SurfaceTool.new(); z.begin(Mesh.PRIMITIVE_TRIANGLES); z.set_uv(Vector2.ZERO)
		for i in A[Mesh.ARRAY_INDEX]: z.set_color(A[Mesh.ARRAY_COLOR][i]); z.set_normal(A[Mesh.ARRAY_NORMAL][i]); z.add_vertex(A[Mesh.ARRAY_VERTEX][i])
		if genre == "drapeau": tube(z, Vector3(0.36, 1.74, -0.12), Vector3(0.38, 2.72, -0.18), 0.012, 0.012, Color(0.5, 1, 0)); toile(z, Vector3(0.38, 2.7, -0.18), 0.85, 0.62, 1.0, 6)
		else:
			var pe := 0.3 if genre == "accroupi" else 0.06; var m := Vector3(0, 0.95, 0) + Vector3(0, 0.79, -0.26).rotated(Vector3.RIGHT, -pe)
			for q in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: z.set_color(Color(0.8, q.x * 0.5 + 0.5, q.y * 0.5 + 0.5)); z.set_normal(Vector3.BACK); z.add_vertex(m)
		z.index(); formes[cle] = z.commit(); fin = true; return formes[cle]
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_uv(Vector2.ZERO)
	var P := func(i: int, g := 0.0, b := 0.0) -> Color: return Color(i / 10.0, g, b)
	var pench := 0.34 if genre == "accroupi" else 0.05
	var H := func(v: Vector3) -> Vector3: return Vector3(0, 0.95, 0) + (v - Vector3(0, 0.95, 0)).rotated(Vector3.RIGHT, -pench)
	for x in [-1.0, 1.0]:
		var ec: float = 0.1 if x < 0 else 0.13
		tube(s, Vector3(0.095 * x, 0.9, 0.0), Vector3(ec * x * 1.1, 0.5, -0.05 * x - 0.02), 0.092, 0.068, P.call(0)); tube(s, Vector3(ec * x * 1.1, 0.5, -0.05 * x - 0.02), Vector3(ec * x * 1.2, 0.1, 0.03 - 0.06 * x), 0.066, 0.05, P.call(0))
		tube(s, Vector3(ec * x * 1.2, 0.045, 0.06 - 0.06 * x), Vector3(ec * x * 1.35, 0.04, -0.12 - 0.06 * x), 0.048, 0.042, P.call(3))
	tube(s, H.call(Vector3(0, 0.98, 0)), H.call(Vector3(0, 1.2, 0)), 0.155, 0.175, P.call(1), 0.72); tube(s, H.call(Vector3(0, 1.2, 0)), H.call(Vector3(0, 1.38, 0)), 0.175, 0.165, P.call(1), 0.72)
	tube(s, H.call(Vector3(0, 1.42, 0)), H.call(Vector3(0, 1.54, -0.02)), 0.055, 0.052, P.call(2)); boule(s, H.call(Vector3(0, 1.635, -0.03)), Vector3(0.082, 0.118, 0.098), P.call(2))
	boule(s, H.call(Vector3(0, 1.665, -0.022)), Vector3(0.094, 0.105, 0.11), P.call(4), 0.05); boite(s, H.call(Vector3(0, 1.675, -0.15)), Vector3(0.065, 0.008, 0.055), P.call(4))
	if genre == "drapeau":
		tube(s, Vector3(-0.2, 1.38, 0), Vector3(-0.27, 1.12, 0.02), 0.062, 0.048, P.call(1)); tube(s, Vector3(-0.27, 1.12, 0.02), Vector3(-0.25, 0.88, -0.06), 0.046, 0.036, P.call(1)); boule(s, Vector3(-0.25, 0.82, -0.08), Vector3(0.038, 0.055, 0.038), P.call(2))
		tube(s, Vector3(0.2, 1.38, 0), Vector3(0.33, 1.58, -0.06), 0.062, 0.048, P.call(1, 1.0)); tube(s, Vector3(0.33, 1.58, -0.06), Vector3(0.36, 1.82, -0.12), 0.046, 0.036, P.call(1, 1.0)); boule(s, Vector3(0.365, 1.88, -0.13), Vector3(0.042, 0.05, 0.042), P.call(2, 1.0))
		tube(s, Vector3(0.36, 1.78, -0.12), Vector3(0.38, 2.72, -0.18), 0.012, 0.012, P.call(5, 1.0)); toile(s, Vector3(0.38, 2.7, -0.18), 0.85, 0.62, 1.0, 6)
	else:
		for x in [-1.0, 1.0]:
			tube(s, H.call(Vector3(0.2 * x, 1.39, 0)), H.call(Vector3(0.27 * x, 1.24, -0.17)), 0.06, 0.047, P.call(1)); tube(s, H.call(Vector3(0.27 * x, 1.24, -0.17)), H.call(Vector3(0.075 * x, 1.53 - 0.03 * x, -0.25)), 0.045, 0.034, P.call(1)); boule(s, H.call(Vector3(0.062 * x, 1.555 - 0.03 * x, -0.27)), Vector3(0.042, 0.045, 0.04), P.call(2))
		boite(s, H.call(Vector3(0, 1.6, -0.2)), Vector3(0.072, 0.052, 0.036), P.call(3)); boite(s, H.call(Vector3(0, 1.665, -0.2)), Vector3(0.03, 0.018, 0.028), P.call(3))
		var long := 0.62 if genre == "accroupi" else 0.44
		tube(s, H.call(Vector3(0, 1.595, -0.24)), H.call(Vector3(0, 1.595, -long)), 0.04, 0.052, P.call(5 if genre == "accroupi" else 3)); tube(s, H.call(Vector3(0, 1.595, -long)), H.call(Vector3(0, 1.595, -long - 0.05)), 0.06, 0.06, P.call(3))
		boite(s, H.call(Vector3(0, 1.735, -0.21)), Vector3(0.04, 0.03, 0.028), P.call(3)); boite(s, H.call(Vector3(0, 1.735, -0.242)), Vector3(0.036, 0.024, 0.006), P.call(7))
		var m: Vector3 = H.call(Vector3(0, 1.74, -0.26))
		for q in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: s.set_color(Color(0.8, q.x * 0.5 + 0.5, q.y * 0.5 + 0.5)); s.set_normal(Vector3.BACK); s.add_vertex(m)
	fin = true; s.index(); formes[cle] = s.commit(); return formes[cle]

static func toile(s: SurfaceTool, o: Vector3, l: float, h: float, g: float, mat: int) -> void:
	for i in 10:
		for j in 4:
			for e in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				var u: float = (i + e[0]) / 10.0; var v: float = (j + e[1]) / 4.0; s.set_uv(Vector2(u, v)); s.set_color(Color(mat / 10.0, g, u)); s.set_normal(Vector3.BACK); s.add_vertex(o + Vector3(u * l, -v * h, 0))

static func mat() -> ArrayMesh:
	if formes.has("mat"): return formes.mat
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_uv(Vector2.ZERO); tube(s, Vector3(0, -0.4, 0), Vector3(0, 3.4, 0), 0.035, 0.022, Color(0.5, 0, 0)); toile(s, Vector3(0.02, 3.35, 0), 1.9, 1.15, 0.0, 6); s.index(); formes["mat"] = s.commit(); return formes.mat

func installer(l: String, nuit: bool) -> void:
	for n in get_children(): n.queue_free()
	mm.clear(); gens.clear(); dirigeable = null; oiseaux = null; ferveur = 0.0; drapeau = 0
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + l + "_places.json")); var S := load("res://personne.gdshader"); var mn := Vector2.INF; var mx := -Vector2.INF
	for q in d.gens: var p := Vector3(q[0], 0, q[1]); var cap := randf() * TAU; gens.append([p, q[2], cap, randf(), -1.0, cap, 0.0]); mn = mn.min(Vector2(p.x, p.z)); mx = mx.max(Vector2(p.x, p.z))
	centre = (mn + mx) / 2.0; rayon = (mx - mn).length() / 2.0; RenderingServer.global_shader_parameter_set("centre", centre)
	for g in ["photo", "accroupi", "drapeau"]:
		for sorte in ["pres", "loin", "ombre"]:
			var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; m.mesh = forme(g, sorte == "pres"); m.instance_count = 40; m.visible_instance_count = 0
			var i := MultiMeshInstance3D.new(); i.multimesh = m; var s := ShaderMaterial.new(); s.shader = S; s.set_shader_parameter("commissaire", g == "drapeau"); i.material_override = s; i.custom_aabb = AABB(Vector3(-900, -1, -900), Vector3(1800, 5, 1800)); add_child(i); mm[g + sorte] = i
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if sorte == "ombre" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if d.drapeaux.size():
		var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; m.mesh = mat(); m.instance_count = d.drapeaux.size()
		for k in d.drapeaux.size(): var p: Array = d.drapeaux[k]; m.set_instance_transform(k, Transform3D(Basis(Vector3.UP, 0.5), Vector3(p[0], p[1], p[2]))); m.set_instance_custom_data(k, Color(fposmod(k * 0.381, 1.0), 0, 0, 1))
		var i := MultiMeshInstance3D.new(); i.multimesh = m; var s := ShaderMaterial.new(); s.shader = S; s.set_shader_parameter("tribune", true); i.material_override = s; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i)
	faire_dirigeable(nuit)
	if not nuit and l != "crossover": faire_oiseaux()

func faire_dirigeable(nuit: bool) -> void:
	dirigeable = Node3D.new(); add_child(dirigeable); var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_uv(Vector2.ZERO); var L := []
	for i in 21: var t := i / 20.0; L.append([Vector3(lerpf(-17, 17, t), 0, 0), 4.6 * pow(sin(PI * pow(t, 0.8)), 0.62) if i > 0 and i < 20 else 0.02, cos(PI * t) * -0.9])
	var c := Color(1, 1, 1)
	for i in 20:
		for k in 24:
			var q := []
			for e in [[i, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]: var a: float = TAU * e[1] / 24; var r := Vector3(0, cos(a), sin(a)); q.append([L[e[0]][0] + r * L[e[0]][1], (r + Vector3(L[e[0]][2] * 0.6, 0, 0)).normalized(), a])
			for j in [0, 2, 1, 1, 2, 3]: s.set_color(c if absf(cos(q[j][2])) < 0.8 else Color(0.62, 0.03, 0.03)); s.set_normal(q[j][1]); s.add_vertex(q[j][0])
	for a in 4: var r := Vector3(0, cos(PI / 4 + a * PI / 2), sin(PI / 4 + a * PI / 2)); for q in [[r * 1.2 + Vector3(-15.5, 0, 0), r * 4.6 + Vector3(-15.8, 0, 0), r * 4.4 + Vector3(-13.0, 0, 0)], [r * 1.2 + Vector3(-15.5, 0, 0), r * 4.4 + Vector3(-13.0, 0, 0), r * 2.4 + Vector3(-10.5, 0, 0)]]: for v in q: s.set_color(Color(0.62, 0.03, 0.03)); s.set_normal(r.cross(Vector3.RIGHT)); s.add_vertex(v)
	boite(s, Vector3(1.5, -5.0, 0), Vector3(2.4, 0.6, 0.8), Color(0.12, 0.12, 0.14))
	s.index(); var m := MeshInstance3D.new(); m.mesh = s.commit(); var t := StandardMaterial3D.new(); t.vertex_color_use_as_albedo = true; t.roughness = 0.45; t.cull_mode = BaseMaterial3D.CULL_DISABLED
	if nuit: t.emission_enabled = true; t.emission = Color(0.2, 0.2, 0.22)
	m.material_override = t; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; dirigeable.add_child(m)
	for z in [-1.0, 1.0]: var x := Label3D.new(); x.text = "DERBY OR NOT DERBY"; x.font_size = 200; x.outline_size = 0; x.pixel_size = 0.01; x.modulate = Color(0.55, 0.02, 0.02); x.position = Vector3(1.0, 0, z * 4.72); x.rotation.y = 0.0 if z > 0 else PI; x.double_sided = false; x.shaded = not nuit; dirigeable.add_child(x)

func faire_oiseaux() -> void:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_uv(Vector2.ZERO)
	for x in [-1.0, 1.0]: for v in [Vector3(0, 0, -0.3), Vector3(0, 0, 0.3), Vector3(0.55 * x, 0, -0.02), Vector3(0, 0, 0.14), Vector3(1.25 * x, 0, 0.26), Vector3(0.55 * x, 0, -0.12)]: s.set_color(Color(0.9, 0, absf(v.x))); s.set_normal(Vector3.UP); s.add_vertex(v)
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; m.mesh = s.commit(); m.instance_count = 16; oiseaux = MultiMeshInstance3D.new(); oiseaux.multimesh = m; var t := ShaderMaterial.new(); t.shader = load("res://personne.gdshader"); oiseaux.material_override = t; oiseaux.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 16: m.set_instance_custom_data(k, Color(randf(), 0, 0, 1))
	oiseaux.custom_aabb = AABB(Vector3(-900, 0, -900), Vector3(1800, 200, 1800)); add_child(oiseaux)

var tour_n := 0
func image(dt: float, regard: Transform3D, voitures: Array) -> void:
	rythme += dt; ferveur = maxf(0.0, ferveur - dt * 0.14); ola = fposmod(ola + dt * 0.62, TAU * 2.2); jaune = maxf(0.0, jaune - dt)
	RenderingServer.global_shader_parameter_set("ambiance", Vector4(ferveur, ola - PI, 1.0 if jaune > 0.0 else float(drapeau), 0))
	var n := {}; var vv := []; tour_n = (tour_n + 1) % 4; var de := -regard.basis.z; var c := regard.origin
	for g in mm: n[g] = 0
	for v in voitures: if v.visible: vv.append(v.position)
	for ix in gens.size():
		var q: Array = gens[ix]; var p: Vector3 = q[0]; var o := p - c; var d2 := o.length_squared()
		if d2 > LOIN * LOIN: continue
		if ix % 4 == tour_n or q[4] < 0.0:
			var best := 60.0 * 60.0
			for v in vv: var e: float = p.distance_squared_to(v); if e < best: best = e; q[5] = atan2(p.x - v.x, p.z - v.z)
			q[6] = clampf(1.0 - sqrt(best) / 45.0, 0.0, 1.0)
		if absf(angle_difference(q[2], q[5])) > 0.002: q[2] = lerp_angle(q[2], q[5], 1.0 - exp(-dt * 6.0))
		q[4] = lerpf(maxf(q[4], 0.0), q[6], 1.0 - exp(-dt * 4.0))
		var devant := o.dot(de)
		if devant < -3.0: continue
		var t := Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3.ONE * (0.95 + q[3] * 0.1)), p); var cd := Color(q[3], q[4], 0, 1)
		for sorte in ["pres" if d2 < PRES * PRES else "loin", "ombre"]:
			if sorte == "ombre" and d2 > OMBRE * OMBRE: continue
			var g: String = q[1] + sorte
			if n[g] >= 40: continue
			var m: MultiMesh = mm[g].multimesh; m.set_instance_transform(n[g], t); m.set_instance_custom_data(n[g], cd); n[g] += 1
	for g in mm: mm[g].multimesh.visible_instance_count = n[g]; mm[g].visible = n[g] > 0
	if dirigeable:
		dirigeable.visible = not neuf; var a := rythme * 0.022; var r := rayon + 130.0; dirigeable.position = Vector3(centre.x + cos(a) * r, 62.0 + sin(rythme * 0.2) * 1.5, centre.y + sin(a) * r); dirigeable.rotation = Vector3(0, -a - PI / 2, sin(rythme * 0.31) * 0.03)
	if oiseaux:
		for k in 16:
			var a := -rythme * 0.075 - (k % 8) * 0.013 - k * 0.002; var r := rayon * 0.9 + 20.0 + (k % 8) * 2.2 * (1 if k < 8 else -1) + sin(rythme * 0.4 + k) * 1.2
			oiseaux.multimesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, -a + PI), Vector3(centre.x + cos(a) * r, 34.0 + sin(rythme * 0.5 + k * 1.7) * 1.4, centre.y + sin(a) * r)))

var fetes := 0
func fete() -> void:
	ferveur = 1.0; ola = 0.0; fetes += 1

func accident() -> void: jaune = 7.0; ferveur = minf(1.0, ferveur + 0.45)

func confettis(ou: Vector3, cote: Vector3) -> void:
	for s in [-1.0, 1.0]:
		var p := GPUParticles3D.new(); var m := ParticleProcessMaterial.new(); m.direction = Vector3(-cote.x * s * 0.45, 1, -cote.z * s * 0.45); m.spread = 24.0; m.initial_velocity_min = 7.0; m.initial_velocity_max = 15.0; m.gravity = Vector3(0, -2.6, 0); m.damping_min = 2.5; m.damping_max = 4.5
		m.angle_min = 0; m.angle_max = 360; m.angular_velocity_min = -500; m.angular_velocity_max = 500; m.particle_flag_rotate_y = false; m.turbulence_enabled = true; m.turbulence_noise_strength = 1.6; m.turbulence_noise_scale = 3.0
		var g := Gradient.new(); g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT; g.offsets = PackedFloat32Array([0, 0.2, 0.4, 0.6, 0.8]); g.colors = PackedColorArray([Color(0.95, 0.12, 0.1), Color(0.98, 0.8, 0.08), Color(0.1, 0.45, 0.95), Color(0.95, 0.95, 0.95), Color(0.1, 0.75, 0.3)]); var gt := GradientTexture1D.new(); gt.gradient = g; m.color_initial_ramp = gt
		var q := QuadMesh.new(); q.size = Vector2(0.1, 0.06); var t := StandardMaterial3D.new(); t.vertex_color_use_as_albedo = true; t.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; t.roughness = 0.5; t.cull_mode = BaseMaterial3D.CULL_DISABLED; q.material = t
		p.process_material = m; p.draw_pass_1 = q; p.amount = 420; p.lifetime = 5.5; p.one_shot = true; p.explosiveness = 0.92; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_aabb = AABB(Vector3(-25, -2, -25), Vector3(50, 25, 50))
		add_child(p); p.global_position = ou + cote * s; p.emitting = true; get_tree().create_timer(7.0).timeout.connect(p.queue_free)
