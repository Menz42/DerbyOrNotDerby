class_name Objets extends Node3D
const PAS := 0.5
static var formes := {}
static var matiere_: ShaderMaterial
var boites: Array = []
var pose := {}
var volants: Array = []

static func tableaux(nom: String) -> Dictionary:
	var R := {}; var o := Circuit.lire(nom); var d := o.slice(4).decompress(o.decode_u32(0), FileAccess.COMPRESSION_DEFLATE); var n := d.decode_u32(0); var J: Array = JSON.parse_string(d.slice(4, 4 + n).get_string_from_utf8()); var p := 4 + n
	for q in J:
		var k := int(q.n); var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = d.slice(p, p + 12 * k).to_vector3_array(); p += 12 * k; A[Mesh.ARRAY_NORMAL] = d.slice(p, p + 12 * k).to_vector3_array(); p += 12 * k; A[Mesh.ARRAY_COLOR] = d.slice(p, p + 16 * k).to_color_array(); p += 16 * k; A[Mesh.ARRAY_INDEX] = d.slice(p, p + 4 * int(q.i)).to_int32_array(); p += 4 * int(q.i)
		R[q.nom] = A
	return R
static func lire() -> void:
	if formes.size(): return
	var T := tableaux("objets")
	for n in T: var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, T[n]); im.generate_lods(60.0, 25.0, []); formes[n] = im.get_mesh()
	matiere_ = ShaderMaterial.new(); matiere_.shader = load("res://objet.gdshader")


const PARTOUT := [["tour_tv", 3, 3.0, 7.0, 1.8, 0.0], ["pompiers", 1, 4.0, 11.0, 3.2, 1.3], ["ambulance", 2, 4.0, 11.0, 3.2, 1.2], ["depanneuse", 2, 4.0, 11.0, 3.2, 1.4], ["van_tv", 2, 5.0, 13.0, 3.2, 1.5], ["tente_rouge", 2, 5.0, 13.0, 3.0, 0.0], ["tente_bleue", 2, 5.0, 13.0, 3.0, 0.0], ["pile_epaves", 3, 4.0, 13.0, 3.0, 0.8], ["epave", 5, 2.2, 12.0, 2.7, 0.6], ["epave2", 5, 2.2, 12.0, 2.7, 2.0],
	["banderole", 6, 1.6, 3.2, 1.3, 0.0], ["groupe", 4, 2.5, 10.0, 1.8, 0.3], ["cabinet", 4, 4.0, 13.0, 0.9, 0.0], ["caisses", 6, 1.5, 9.0, 1.3, 0.2], ["barils", 9, 1.3, 9.0, 1.0, 0.0], ["gros_pneus", 7, 1.5, 9.0, 1.9, 0.0]]
const NATUREL := {speedway = 130, crossover = 150, ocean = 110, cactus = 60, bowl = 40, city = 0}
const ROCHES := {crossover = 26, cactus = 60, ocean = 16, bowl = 8, speedway = 0, city = 0}

func installer(ab: Abords, lieu: String, nuit: bool, depart := Vector2.INF) -> void:
	lire(); matiere_.set_shader_parameter("nuit", 1.0 if nuit else 0.0); var g := RandomNumberGenerator.new(); g.seed = 77 + lieu.hash() % 1000
	for q in JSON.parse_string(FileAccess.get_file_as_string("res://data/" + lieu + "_places.json")).gens:
		var c := Vector2i(floori(q[0] / PAS), floori(q[1] / PAS)); for y in range(-3, 4): for x in range(-3, 4): ab.pris[c + Vector2i(x, y)] = true
	var voie := ab.piste; var dur := {}
	if ab.sol_.is_empty() and depart != Vector2.INF:
		var c0 := Vector2i((depart / PAS).floor()); voie = {c0: true}; var f0: Array[Vector2i] = [c0]; var i0 := 0
		while i0 < f0.size():
			var c := f0[i0]; i0 += 1
			for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + v
				if ab.piste.has(n) and not voie.has(n) and not ab.mur.has(n): voie[n] = true; f0.append(n)
		for c in ab.piste: if not voie.has(c): dur[c] = true
	var ferme := func(c: Vector2i) -> bool: return dur.has(c) or (dur.is_empty() and ab.ferme(c))

	var vu := {}; var file: Array[Vector2i] = []; var debut := 0; var rang := {}
	for c in voie:
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not voie.has(c + v) and not vu.has(c): vu[c] = [0, c, false]; file.append(c)
	while debut < file.size():
		var c := file[debut]; debut += 1; var q: Array = vu[c]
		if q[0] > 30: continue
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + v
			if voie.has(n) or vu.has(n): continue
			var s: Vector2i = q[1]; vu[n] = [Vector2(n - s).length(), s, q[2] or ab.mur.has(n)]; file.append(n)
	for c in file:
		var q: Array = vu[c]
		if not q[2] or ab.pris.has(c) or ab.mur.has(c) or not ferme.call(c): continue
		var k := int(q[0] * PAS)
		if not rang.has(k): rang[k] = []
		rang[k].append(c)
	if OS.get_environment("DD_PHOTO") != "": print("objets : piste ", ab.piste.size(), " voie ", voie.size(), " mur ", ab.mur.size(), " terrain ", ab.terrain.size(), " pris ", ab.pris.size(), " vues ", vu.size(), " derriere ", file.filter(func(c): return vu[c][2]).size(), " rangs ", rang.size())
	if rang.is_empty(): return
	var libre := func(p: Vector2, r: float) -> bool:
		var k := int(ceil(r / PAS))
		for y in range(-k, k + 1): for x in range(-k, k + 1):
			if x * x + y * y > k * k: continue
			var c := Vector2i(floori(p.x / PAS) + x, floori(p.y / PAS) + y)
			if ab.pris.has(c) or ab.mur.has(c) or voie.has(c) or not ferme.call(c): return false
		return true
	var prendre := func(p: Vector2, r: float) -> void: var k := int(ceil(r / PAS)); for y in range(-k, k + 1): for x in range(-k, k + 1): if x * x + y * y <= k * k: ab.pris[Vector2i(floori(p.x / PAS) + x, floori(p.y / PAS) + y)] = true
	var tirer := func(d0: float, d1: float):
		var k := int(g.randf_range(d0, d1))
		if not rang.has(k): return null
		var c: Vector2i = rang[k][g.randi() % rang[k].size()]; var s: Vector2i = vu[c][1]; return [Vector2(c) * PAS + Vector2.ONE * PAS / 2.0, Vector2(s - c).normalized()]

	for sorte in [["barriere", 12, 2.32, 2.0, 3.4], ["botte", 16, 1.12, 0.6, 1.5]]:
		for i in int(sorte[1]):
			for essai in 12:
				var q = tirer.call(sorte[3], sorte[4])
				if q == null: continue
				var t := Vector2(-q[1].y, q[1].x); var bons := []
				for j in g.randi_range(3, 7):
					var p: Vector2 = q[0] + t * sorte[2] * j; if not libre.call(p, 0.55): break
					bons.append(p)
				if bons.size() < 2: continue
				for p in bons:
					var a: float = atan2(q[1].x, q[1].y) + PI + g.randf_range(-0.05, 0.05); poser(sorte[0], p, a, 0.0)
					if sorte[0] == "botte" and g.randf() < 0.45: poser("botte", p + t * 0.4, a + g.randf_range(-0.12, 0.12), 0.47)
				for p in bons: prendre.call(p, 0.55)
				break
	for q in PARTOUT:
		for i in int(q[1]):
			for essai in 40:
				var z = tirer.call(q[2], q[3])
				if z == null or not libre.call(z[0], q[4]): continue
				poser(q[0], z[0], atan2(z[1].x, z[1].y) + PI + q[5] * (1.0 if g.randf() < 0.5 else -1.0) + g.randf_range(-0.15, 0.15), 0.0); prendre.call(z[0], q[4]); break
	for i in 6:
		for essai in 40: var z = tirer.call(6.0, 13.0); if z != null and libre.call(z[0], 1.0) and loin("pylone", z[0], 42.0): poser("pylone", z[0], atan2(z[1].x, z[1].y) + PI, 0.0); prendre.call(z[0], 1.2); break
	for q in [["buisson", NATUREL.get(lieu, 0), 0.5], ["rocher", ROCHES.get(lieu, 0), 0.9]]:
		for i in int(q[1]):
			for essai in 6: var z = tirer.call(1.0, 15.0); if z != null and libre.call(z[0], q[2]): poser(q[0], z[0], g.randf() * TAU, 0.0, g.randf_range(0.6, 1.5)); prendre.call(z[0], q[2] * 0.7); break
	for n in pose:
		if not n in ["buisson", "barriere", "botte", "rocher"]:
			for t in pose[n]: var o := piece(n); o.transform = t; o.visibility_range_end = {cabinet = 170.0, caisses = 110.0, barils = 110.0, groupe = 120.0}.get(n, 0.0); add_child(o)
			continue
		var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = formes[n]; m.instance_count = pose[n].size(); for i in pose[n].size(): m.set_instance_transform(i, pose[n][i])
		var x := MultiMeshInstance3D.new(); x.multimesh = m; x.material_override = matiere_; if n in ["buisson"]: x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(x)
	if lieu == "cactus":
		var s: ShaderMaterial = matiere_.duplicate(); s.set_shader_parameter("teinte", Vector3(2.6, 1.15, 1.6))
		for i in 7: var x := MeshInstance3D.new(); x.mesh = formes.buisson; x.material_override = s; add_child(x); roulants.append([x, g.randf() * 90.0, g.randf_range(-70.0, 70.0), g.randf_range(2.2, 5.0), g.randf_range(0.5, 0.85)])
	dans_le_ciel(lieu)
var roulants := []
func rouler() -> void:
	for q in roulants:
		var u := fposmod(q[1] + temps * q[3], 180.0) - 90.0; var saut := absf(sin(u * 0.55 + q[1])) * 0.55; q[0].transform = Transform3D(Basis(Vector3(0, 0, -1), u / q[4] * 0.8).scaled(Vector3.ONE * q[4]), Vector3(u, 0.45 * q[4] + saut, q[2] + sin(u * 0.05 + q[1]) * 9.0)) * Transform3D(Basis(), Vector3(0, -0.35, 0))
func loin(n: String, p: Vector2, d: float) -> bool:
	for t in pose.get(n, []): if Vector2(t.origin.x, t.origin.z).distance_to(p) < d: return false
	return true
func poser(n: String, p: Vector2, a: float, y: float, e := 1.0) -> void:
	if not pose.has(n): pose[n] = []
	var t := Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * e), Vector3(p.x, y, p.y)); pose[n].append(t); if n not in ["buisson", "barriere", "pylone", "tour_tv", "banderole"]: boites.append([t, formes[n].get_aabb()])

func piece(n: String) -> MeshInstance3D: var x := MeshInstance3D.new(); x.mesh = formes[n]; x.material_override = matiere_; return x
func dans_le_ciel(lieu: String) -> void:
	var h := piece("helico"); add_child(h); var r := piece("rotor"); r.position = Vector3(0, 2.68, 0.2); h.add_child(r); var r2 := piece("rotor"); r2.scale = Vector3(0.18, 0.18, 0.18); r2.rotation.z = PI / 2.0; r2.position = Vector3(0.16, 1.95, -5.0); h.add_child(r2)
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; volants = [h, r, r2]
	if lieu != "city": var d := piece("dirigeable"); d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(d); volants.append(d)
	image(0.0)
var temps := 40.0
func image(dt: float) -> void:
	if volants.is_empty(): return
	temps += dt; rouler(); var a := temps * 0.085; var p := Vector3(cos(a) * 92.0, 30.0 + 5.0 * sin(temps * 0.13), sin(a * 1.0) * 62.0); var v := Vector3(-sin(a) * 92.0, 0, cos(a) * 62.0).normalized()
	volants[0].transform = Transform3D(Basis.looking_at(v) * Basis(Vector3.RIGHT, -0.13) * Basis(Vector3.BACK, 0.16 + 0.05 * sin(temps * 0.7)), p); volants[1].rotation.y = temps * 31.0; volants[2].rotation.x = temps * 47.0
	if volants.size() > 3: var b := temps * 0.012 + 2.2; volants[3].transform = Transform3D(Basis.looking_at(Vector3(-sin(b), 0, cos(b))), Vector3(cos(b) * 190.0, 72.0 + 2.0 * sin(temps * 0.21), sin(b) * 190.0))
