class_name Abords extends Node3D
const PAS := 0.5
const TOUFFES := 40000
const CASE := 22.0
var piste := {}
var mur := {}
var terrain := {}
var pris := {}
var bords: Array = []
var pneus: Array[RigidBody3D] = []

func installer(decor: Node3D, lieu: String, teinte: Color, debris: Debris) -> void:
	Objets.lire()
	var g := RandomNumberGenerator.new(); g.seed = 11; var H := []; var somme := 0.0; var B := []
	for n in decor.find_children("*", "MeshInstance3D", true, false):
		if not n.mesh is ArrayMesh: continue
		var t: Transform3D = n.global_transform
		for i in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(i)
			if m == null: continue
			var k := m.resource_name.get_slice("_", 0); var voie: bool = k == "bitume" or (k == "sol" and (m.resource_name.ends_with("747f") or m.resource_name.ends_with("757e")))
			var eau := false
			if k == "sol" and not voie and m is StandardMaterial3D and m.emission_texture: var im: Image = m.emission_texture.get_image().duplicate(); im.resize(1, 1, Image.INTERPOLATE_LANCZOS); var te := im.get_pixel(0, 0); eau = te.b > te.r * 1.4
			if k == "arbre": var o := cle(t.origin.x, t.origin.z); for y in range(-2, 3): for x in range(-2, 3): pris[o + Vector2i(x, y)] = true
			if not (voie or k == "sol" or k == "muret" or k == "decor"): continue
			var A: Array = n.mesh.surface_get_arrays(i); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var I = A[Mesh.ARRAY_INDEX]; var nb: int = I.size() if I else V.size()
			for q in range(0, nb - 2, 3):
				var a := t * V[I[q] if I else q]; var b := t * V[I[q + 1] if I else q + 1]; var c := t * V[I[q + 2] if I else q + 2]
				if k == "decor":
					if minf(a.y, minf(b.y, c.y)) < 3.5 and maxf(a.distance_to(b), a.distance_to(c)) < 90.0: couvrir(pris, a, b, c)
					continue
				if k == "sol" and not voie and not eau and maxf(absf(a.y), maxf(absf(b.y), absf(c.y))) < 0.2: ajouter_sol(a, b, c)
				if voie: couvrir(piste, a, b, c)
				elif k == "sol": var s := (b - a).cross(c - a).length() / 2.0; H.append([a, b, c, s]); somme += s
				elif minf(a.y, minf(b.y, c.y)) < 0.2 and absf((b - a).cross(c - a).normalized().y) < 0.3: B.append([a, b, c]); couvrir(mur, a, b, c)
	if lieu in ["speedway", "ocean", "crossover", "cactus"]: herbe(H, somme, teinte, lieu, g)
	pousser_pneus(B, g, debris)

var sol_ := {}
func ajouter_sol(a: Vector3, b: Vector3, c: Vector3) -> void:
	var T := [Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)]; var lo: Vector2 = T[0].min(T[1]).min(T[2]) / 8.0; var hi: Vector2 = T[0].max(T[1]).max(T[2]) / 8.0
	for y in range(floori(lo.y), floori(hi.y) + 1):
		for x in range(floori(lo.x), floori(hi.x) + 1):
			var k := Vector2i(x, y)
			if not sol_.has(k): sol_[k] = []
			sol_[k].append(T)
func ferme(c: Vector2i) -> bool:
	if terrain.has(c): return terrain[c]
	var p := (Vector2(c) + Vector2(0.5, 0.5)) * PAS; var r := false
	for t in sol_.get(Vector2i((p / 8.0).floor()), []):
		if Geometry2D.point_is_inside_triangle(p, t[0], t[1], t[2]): r = true; break
	terrain[c] = r; return r

static func cle(x: float, z: float) -> Vector2i: return Vector2i(floori(x / PAS), floori(z / PAS))
func couvrir(D: Dictionary, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := int(ceil(maxf(a.distance_to(b), maxf(b.distance_to(c), a.distance_to(c))) / (PAS * 0.8)))
	n = clampi(n, 1, 160)
	for i in n + 1:
		for j in n + 1 - i: var p := a + (b - a) * (i / float(n)) + (c - a) * (j / float(n)); D[cle(p.x, p.z)] = true

func pres_piste(p: Vector3, r: float) -> bool:
	for i in 8: var a := TAU * i / 8.0; if piste.has(cle(p.x + cos(a) * r, p.z + sin(a) * r)): return true
	return false

func herbe(H: Array, somme: float, teinte: Color, lieu: String, g: RandomNumberGenerator) -> void:
	if H.is_empty() or somme < 1.0: return
	var cases := {}; var n := 0; var essais := 0; var cumul := []; var s := 0.0
	for q in H: s += q[3]; cumul.append(s)
	var vise := TOUFFES if lieu != "cactus" else 3500
	while n < vise and essais < vise * 14:
		essais += 1; var q: Array = H[mini(cumul.bsearch(g.randf() * somme), H.size() - 1)]; var u := sqrt(g.randf()); var v := g.randf(); var p: Vector3 = q[0] * (1.0 - u) + q[1] * (u * (1.0 - v)) + q[2] * (u * v)
		if piste.has(cle(p.x, p.z)) or mur.has(cle(p.x, p.z)) or absf(p.y) > 1.5: continue
		if not (pres_piste(p, 3.0) or pres_piste(p, 7.0) or (g.randf() < 0.35 and pres_piste(p, 13.0))): continue
		var k := Vector2i(floori(p.x / CASE), floori(p.z / CASE))
		if not cases.has(k): cases[k] = []
		var e := g.randf_range(0.6, 1.25) * (1.4 if g.randf() < 0.08 else 1.0); cases[k].append(Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3(e, e * g.randf_range(0.7, 1.25), e)), p + Vector3(0, -0.01, 0))); n += 1
	var M := touffe(); var S := ShaderMaterial.new(); S.shader = load("res://touffe.gdshader"); S.set_shader_parameter("teinte", teinte)
	for k in cases:
		var L: Array = cases[k]; var o := Vector3((k.x + 0.5) * CASE, 0, (k.y + 0.5) * CASE); var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = M; m.instance_count = L.size()
		for i in L.size(): var t: Transform3D = L[i]; t.origin -= o; m.set_instance_transform(i, t)
		var x := MultiMeshInstance3D.new(); x.multimesh = m; x.material_override = S; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.visibility_range_end = 62.0; x.layers = 2; add_child(x); x.position = o

static func touffe() -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var g := RandomNumberGenerator.new(); g.seed = 3
	for i in 13:
		var a := TAU * i / 13.0 + g.randf_range(-0.3, 0.3); var d := Vector3(cos(a), 0, sin(a)); var c := d.cross(Vector3.UP); var h := g.randf_range(0.13, 0.3); var o := d * g.randf_range(0.0, 0.16); var l := 0.015
		var p := [o - c * l, o + c * l, o + d * h * 0.28 + Vector3(0, h * 0.62, 0) - c * l * 0.75, o + d * h * 0.28 + Vector3(0, h * 0.62, 0) + c * l * 0.75, o + d * h * 0.75 + Vector3(0, h, 0)]; var y := [0.0, 0.0, 0.62, 0.62, 1.0]
		for k in [0, 1, 2, 1, 3, 2, 2, 3, 4]: s.set_normal((Vector3.UP + d * 0.45).normalized()); s.set_uv(Vector2(i / 13.0, y[k])); s.add_vertex(p[k])
	return s.commit()

func pousser_pneus(B: Array, g: RandomNumberGenerator, debris: Debris) -> void:
	var places: Array[Vector3] = []; var T := pneu(); var F := CylinderShape3D.new(); F.radius = 0.358; F.height = 0.24; var gom := PhysicsMaterial.new(); gom.friction = 0.9; gom.bounce = 0.45
	var mats := []; for c in [Color(0.022, 0.022, 0.025), Color(0.42, 0.03, 0.022), Color(0.55, 0.55, 0.53)]: var s := StandardMaterial3D.new(); s.albedo_color = c; s.roughness = 0.82 if c.r < 0.1 else 0.6; mats.append(s)
	for i in B.size():
		if places.size() >= 30: break
		var q: Array = B[(i * 97) % B.size()]; var m: Vector3 = (q[0] + q[1] + q[2]) / 3.0; var n: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]); n.y = 0.0
		if n.length() < 0.01: continue
		n = n.normalized(); m.y = 0.0
		if not piste.has(cle((m + n * 1.2).x, (m + n * 1.2).z)): n = -n
		if not piste.has(cle((m + n * 1.2).x, (m + n * 1.2).z)) or not piste.has(cle((m + n * 5.0).x, (m + n * 5.0).z)): continue
		var loin := true
		for p in places: loin = loin and p.distance_to(m) > 26.0
		if not loin: continue
		places.append(m); var t := n.cross(Vector3.UP)
		var sorte := (places.size() - 1) % 4
		if sorte == 1:
			for j in 5: objet("cone", m + n * (0.55 + 0.1 * (j % 2)) + t * (j - 2) * 1.15, g.randf() * TAU, 3.0, Vector3(0.36, 0.7, 0.36), debris)
			continue
		if sorte == 2:
			for j in 5: objet("botte", m + n * 0.42 + t * ((j - 1) * 1.1 if j < 3 else (j - 3.5) * 1.1) + Vector3(0, 0.0 if j < 3 else 0.48, 0), atan2(n.x, n.z), 16.0, Vector3(1.04, 0.46, 0.52), debris)
			continue
		if sorte == 3:
			for j in 3: objet("baril", m + n * 0.45 + t * (j - 1) * 0.72, g.randf() * TAU, 14.0, Vector3(0.58, 0.88, 0.58), debris, j)
			continue
		for j in 3:
			for h in (4 if j == 1 else 3):
				var c := RigidBody3D.new(); var f := CollisionShape3D.new(); f.shape = F; c.add_child(f); var x := MeshInstance3D.new(); x.mesh = T; x.material_override = mats[1 if (j + h) % 3 == 1 else 2 if (j + h) % 3 == 2 else 0]; x.layers = 2; c.add_child(x)
				c.collision_layer = 4; c.collision_mask = 1 | 2 | 4; c.mass = 9.0; c.physics_material_override = gom; c.angular_damp = 0.4; c.linear_damp = 0.12; c.can_sleep = true; c.sleeping = true; debris.add_child(c); ecouter(c, "pneus")
				c.global_position = m + n * 0.46 + t * (j - 1) * 0.74 + Vector3(0, 0.12 + 0.242 * h, 0); pneus.append(c)

func objet(n: String, p: Vector3, a: float, masse: float, taille: Vector3, debris: Debris, teinte := 0) -> void:
	var c := RigidBody3D.new(); var f := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = taille; f.shape = b; f.position.y = taille.y / 2.0; c.add_child(f); var x := MeshInstance3D.new(); x.mesh = Objets.formes[n] if n != "baril" else baril(teinte); x.material_override = Objets.matiere_; c.add_child(x)
	c.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; c.center_of_mass = Vector3(0, taille.y * (0.25 if n == "cone" else 0.45), 0); c.collision_layer = 4; c.collision_mask = 1 | 2 | 4; c.mass = masse; c.angular_damp = 0.5; c.linear_damp = 0.15; c.sleeping = true; debris.add_child(c); c.global_transform = Transform3D(Basis(Vector3.UP, a), p); pneus.append(c); ecouter(c, {cone = "cone", botte = "paille", baril = "baril"}[n])
signal renverse(sorte: String, ou: Vector3, force: float)
func ecouter(c: RigidBody3D, sorte: String) -> void:
	c.contact_monitor = true; c.max_contacts_reported = 2; c.set_meta("t", 0)
	c.body_entered.connect(func(_b):
		var f := c.linear_velocity.length(); var t := Time.get_ticks_msec()
		if f < 1.6 or t - int(c.get_meta("t")) < 140: return
		c.set_meta("t", t); renverse.emit(sorte, c.global_position, f))
static var barils_ := []
static func baril(k: int) -> Mesh:
	if barils_.is_empty():
		for c in [Color(0.03, 0.1, 0.32, 0.1), Color(0.5, 0.03, 0.02, 0.1), Color(0.62, 0.4, 0.02, 0.1)]:
			var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var P := [Vector2(0.0, 0.86), Vector2(0.27, 0.86), Vector2(0.27, 0.885), Vector2(0.295, 0.885), Vector2(0.285, 0.86), Vector2(0.285, 0.6), Vector2(0.3, 0.585), Vector2(0.285, 0.57), Vector2(0.285, 0.31), Vector2(0.3, 0.295), Vector2(0.285, 0.28), Vector2(0.285, 0.03), Vector2(0.295, 0.0), Vector2(0.0, 0.0)]; s.set_smooth_group(-1)
			for i in 20: for j in P.size() - 1:
				var q := []; for e in [[P[j], i], [P[j + 1], i], [P[j], i + 1], [P[j + 1], i + 1]]: var w: float = TAU * e[1] / 20.0; q.append(Vector3(cos(w) * e[0].x, e[0].y, sin(w) * e[0].x))
				for v in [0, 1, 2, 1, 3, 2]: s.set_color(c); s.add_vertex(q[v])
			s.generate_normals(); barils_.append(s.commit())
	return barils_[k % 3]
static func pneu() -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var P := [Vector2(0.175, 0.075), Vector2(0.2, 0.1), Vector2(0.27, 0.105), Vector2(0.305, 0.08), Vector2(0.312, 0.0), Vector2(0.305, -0.08), Vector2(0.27, -0.105), Vector2(0.2, -0.1), Vector2(0.175, -0.075), Vector2(0.165, 0.0)]; var N := 22
	for i in N:
		for j in P.size():
			var a: Vector2 = P[j]; var b: Vector2 = P[(j + 1) % P.size()]; var nn := Vector2(b.y - a.y, a.x - b.x).normalized() * -1.0; var q := []
			for e in [[a, i], [b, i], [a, i + 1], [b, i + 1]]: var w: float = TAU * e[1] / N; q.append([Vector3(cos(w) * e[0].x, e[0].y, sin(w) * e[0].x) * 1.15, Vector3(cos(w) * nn.x, nn.y, sin(w) * nn.x)])
			for k in [0, 1, 2, 1, 3, 2]: s.set_normal(q[k][1]); s.add_vertex(q[k][0])
	s.index(); return s.commit()
