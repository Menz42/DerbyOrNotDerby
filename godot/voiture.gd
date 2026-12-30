class_name Voiture extends Node3D
const S := 1.0 / 220.0
const RAY := 68.0 * S

const ROUES := [[28, 29, -1, true], [16, 17, 1, true], [0, 1, -1, false], [12, 13, 1, false]]

const AILES := [[5, [[31, 22, 49], [30, 66, 49], [57, 24, 24], [56, 64, 24]]], [5, [[18, 67, 49], [19, 23, 49], [71, 65, 24], [72, 25, 24]]],
	[6, [[2, 52, 49], [3, 8, 49], [64, 48, 24], [63, 11, 24]]], [6, [[14, 51, 49], [15, 8, 49], [73, 48, 24], [68, 11, 24]]]]
var faces: Array = []
var som := PackedVector3Array()
var corps := MeshInstance3D.new()
var pieces: Array[Node3D] = []
var roues: Array = []
var pots: Array[Node3D] = []; var langues: Array[Node3D] = []
var enrichie := false
var detail := true
var _surf: Array = []
var moteur := Moteur.new()
var feux: Array[ShaderMaterial] = []
var lueur := OmniLight3D.new()
var avant_t := Transform3D()
var cible_t := Transform3D()
var neuve := true
var arriere: Array[ShaderMaterial] = []
var angle := 0.0
var braque := 0.0
var freins := 1.5
var numero := 0
var coups := PackedVector4Array(); var sens := PackedVector4Array(); var crasse := 0.0
var battants := {}
var traine: Node3D
var epave := false
var annonce := [false, false, false, false, false, false, false, false]
var nuit := false
var neuve_caisse: Carrosserie

var teinte_toit := Color(0.8, 0.8, 0.8)
static var cache := {}

func _init() -> void:
	add_child(corps); corps.layers = 2; lueur.light_color = Color(1.0, 0.55, 0.2); lueur.omni_range = 5.0; lueur.light_energy = 0.0; lueur.visible = false; lueur.position = Vector3(0, 2.7, -0.4); add_child(lueur)

func viser(t: Transform3D) -> void:
	avant_t = cible_t; cible_t = t
	if neuve or not visible or avant_t.origin.distance_to(t.origin) > 6.0: avant_t = t; neuve = false
	visible = true

func animer(f: float, dt: float) -> void:
	transform = avant_t.interpolate_with(cible_t, f)
	var d := cible_t.origin - avant_t.origin; var av := -cible_t.basis.y; var pas := d.dot(av); var vit := pas * 25.0
	var lac := cible_t.basis.z.cross(Vector3.ZERO).x; var g := (-avant_t.basis.y).signed_angle_to(av, Vector3.UP)
	var br := clampf(atan(g * 2.7 / maxf(absf(pas), 0.04)), -0.5, 0.5) if absf(vit) > 0.7 else 0.0
	if roues.size(): tourner(vit * dt, lerpf(braque, br, 1.0 - exp(-dt * 9.0)) + lac)
	moteur.avancer(absf(vit), dt); flammes(); if battants.size(): battre(vit, g * vit * 25.0, dt)
	freins = lerpf(freins, 5.0 if moteur.a < -3.5 else 1.5, 1.0 - exp(-dt * 18.0))
	for s in arriere: s.set_shader_parameter("feux", freins)
	for j in bouts.size(): if neuve_caisse and bouts[j] != null: balancer(j, vit)


func marquer(ou: Vector3, vers: Vector3, dv: float) -> void:
	if not enrichie: return
	var t := transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY; var l := t * ou; var d := (t.basis * vers).normalized(); d.z *= 0.3; d = d.normalized()
	l = Vector3(clampf(l.x, -0.86, 0.86), clampf(l.y, -2.3, 2.25), clampf(l.z, -0.95, -0.3)); var creux := clampf((dv - 2.0) * 0.0125, 0.012, 0.13); var ray := clampf(0.38 + dv * 0.035, 0.42, 0.95)
	if neuve_caisse: neuve_caisse.marquer(l, d, creux, ray); return
	for i in coups.size():
		if Vector3(coups[i].x, coups[i].y, coups[i].z).distance_to(l) < 0.35 and Vector3(sens[i].x, sens[i].y, sens[i].z).dot(d) > 0.5: coups[i].w = minf(0.17, coups[i].w + creux * 0.55); sens[i].w = maxf(sens[i].w, ray); envoyer(); return
	if coups.size() < 14: coups.append(Vector4(l.x, l.y, l.z, creux)); sens.append(Vector4(d.x, d.y, d.z, ray))
	else:
		var k := 0
		for i in 14: if coups[i].w < coups[k].w: k = i
		if creux > coups[k].w: coups[k] = Vector4(l.x, l.y, l.z, creux); sens[k] = Vector4(d.x, d.y, d.z, ray)
	envoyer()
func envoyer() -> void:
	if neuve_caisse: neuve_caisse.mat.set_shader_parameter("crasse", crasse); return
	for s in _surf: s[0].set_shader_parameter("nb_coups", coups.size()); s[0].set_shader_parameter("coups", coups); s[0].set_shader_parameter("sens", sens); s[0].set_shader_parameter("crasse", crasse)
func salir(d: float) -> void:
	var a := int(crasse * 40.0); crasse = minf(1.0, crasse + d)
	if int(crasse * 40.0) != a: envoyer()
func remettre_a_neuf() -> void:
	if neuve_caisse:
		neuve_caisse.neuf(); bouts = [null, null]
		if traine: traine.queue_free()
		traine = null
	coups.clear(); sens.clear(); crasse = 0.0; epave = false; envoyer(); fermer_tout(); arrache = [false, false, false, false, false, false, false, false]; annonce = arrache.duplicate()
	if enrichie: depouiller()


const CHARNIERES := [[Vector3(0, -0.78, -0.86), Vector3(1, 0, 0), 0.1, 1.15], [Vector3(0, 1.66, -0.9), Vector3(-1, 0, 0), 0.16, 1.05], [Vector3(-0.8, -0.74, -0.45), Vector3(0, 0, 1), 0.14, 1.1], [Vector3(0.8, -0.74, -0.45), Vector3(0, 0, -1), 0.14, 1.1]]
func fermer_tout() -> void:
	for j in battants: battants[j][0].queue_free()
	battants.clear()
func entrouvrir(j: int) -> void:
	if battants.has(j): return
	var q := panneau(j); if q == null: return
	var p := Node3D.new(); add_child(p); var bo: AABB = q.mesh.get_aabb(); bo.position += q.position; p.position = CHARNIERES[j][0]; p.position.y = bo.end.y if j == 0 else bo.position.y; if j < 2: p.position.z = clampf(bo.position.z, -1.0, -0.6)
	q.reparent(p); battants[j] = [p, CHARNIERES[j][2], 0.0, q]; depouiller()
	if j == 0: for e in epingles: e.visible = false
var tape := 0.0
func battre(vit: float, lat: float, dt: float) -> void:
	tape = maxf(0.0, tape - dt * 8.0)
	for j in battants:
		var q: Array = battants[j]; var c: Array = CHARNIERES[j]; var air := clampf(absf(vit) / 28.0, 0.0, 1.0); var secoue := sin(Time.get_ticks_msec() * 0.019 + j * 2.0) * 0.6 + sin(Time.get_ticks_msec() * 0.043 + numero) * 0.4
		var vise: float = c[2] + (air * (0.55 + 0.35 * secoue) if j == 0 else air * 0.12 * (1.0 + secoue) - moteur.a * 0.02 if j == 1 else clampf((lat if j == 2 else -lat) * 0.1 - moteur.a * 0.035, -0.2, 1.0) + air * 0.05 * secoue)
		q[2] += ((vise - q[1]) * 95.0 - q[2] * 7.0) * dt; q[1] += q[2] * dt
		if q[1] < 0.03: q[1] = 0.03; tape = maxf(tape, minf(1.0, absf(q[2]) * 0.25)); q[2] = absf(q[2]) * 0.35
		elif q[1] > c[3]: q[1] = c[3]; tape = maxf(tape, minf(1.0, absf(q[2]) * 0.25)); q[2] = -absf(q[2]) * 0.3
		q[0].basis = Basis(c[1], q[1])

func flammes() -> void:
	var f := moteur.flamme
	for i in feux.size(): feux[i].set_shader_parameter("force", clampf(f * (1.0 if i < 2 else 0.9), 0.0, 1.0)); langues[i].visible = f > 0.02
	lueur.visible = f > 0.05; lueur.light_energy = f * 6.5

static func genre(p: int, uv: Array, y: float) -> String:
	var u0 := 999; var u1 := 0; var v0 := 999
	for q in uv: u0 = mini(u0, q.x); u1 = maxi(u1, q.x); v0 = mini(v0, q.y)
	match p:
		13: return "pneu"
		7: return "vitre"
		6:
			if v0 > 103 and u1 - u0 < 2 and uv[0].x < 200: return "dessous"
			return "toit" if u1 - u0 < 2 else "vitrecote"
		8: return "arriere" if y < -480.0 else "voiture"
	return "voiture"

func modele(f: Array, mem: Memoire, relief: bool) -> void:
	faces = f; detail = relief; enrichie = relief and f.size() == 122 and som.size() == 103
	var nouvelle: bool = enrichie and Reglages.v.voitures == "nouvelles"
	if neuve_caisse and not nouvelle: neuve_caisse.queue_free(); neuve_caisse = null; pieces_a_refaire = true
	if nouvelle: refaire(mem); return
	var g := {}; var ref := {}
	for q in f:
		var p: int = q[0] & 31; var y := 0.0
		for i in q[2]: y += som[i].y / q[2].size()
		var k := genre(p, q[3], y); if p == 5 or (p == 6 and k == "vitrecote" and not ref.has(6)): ref[p] = [q[0], q[1]]
		if enrichie:
			var roue := false
			for i in q[2]: roue = roue or i < 32
			if k == "pneu" or (k == "dessous" and roue): continue
		var c := [q[0] & 415, q[1], k]
		if enrichie and q[2].size() == 3 and (46 in q[2] and 47 in q[2] and 45 in q[2] or 37 in q[2] and 38 in q[2] and 39 in q[2]):
			for z in f:
				if (z[0] & 31) == 5: c = [z[0] & 415, z[1], "voiture"]; break
			q = [q[0], q[1], q[2], []]
			for i in q[2]: q[3].append({45: Vector2i(90, 8), 46: Vector2i(45, 4), 47: Vector2i(1, 1), 37: Vector2i(92, 8), 38: Vector2i(45, 4), 39: Vector2i(1, 1)}[i])
		if not g.has(c): g[c] = [PackedInt32Array(), []]
		for t in ([[0, 2, 1]] if q[2].size() == 3 else [[0, 2, 1], [1, 2, 3]]):
			for j in t: g[c][0].append(q[2][j]); g[c][1].append(q[3][j])
	if enrichie:
		for q in f:
			if (q[0] & 31) == 6 and q[1] == ref.get(5, [0, 0])[1]: ref[6] = [q[0], q[1]]
		for a in AILES:
			if not ref.has(a[0]): continue
			var c := [ref[a[0]][0] & 415, ref[a[0]][1], "voiture" if a[0] == 5 else "vitrecote"]
			if not g.has(c): g[c] = [PackedInt32Array(), []]
			for j in [0, 2, 1, 1, 2, 3]: g[c][0].append(a[1][j][0]); g[c][1].append(Vector2i(a[1][j][1], a[1][j][2]))
	_surf.clear(); arriere.clear()
	for q in f:
		if (q[0] & 31) == 6 and q[3][0].x > 230 and q[3][0] == q[3][1]: teinte_toit = mem.decoder(q[0], q[1], Rect2i(q[3][0], Vector2i.ONE), true).get_pixel(0, 0); break
	for c in g:
		var r := Rect2i(g[c][1][0], Vector2i.ONE)
		for u in g[c][1]: r = r.expand(u).merge(Rect2i(u, Vector2i.ONE))
		var tx := mem.textures(c[0], c[1], r)
		var uv := PackedVector2Array()
		for u in g[c][1]: uv.append((Vector2(u - r.position) + Vector2(0.5, 0.5)) / Vector2(r.size))
		_surf.append([materiau(c[2], tx, c[0] & 31, r, c[1] == ref.get(5, [0, -1])[1]), g[c][0], uv])
	var avant := arrache.duplicate(); var usee := false
	if enrichie and neutre.size() == som.size():
		for i in range(32, som.size()): usee = usee or som[i].distance_to(neutre[i]) * S > 0.1
	if not usee: annonce = [false, false, false, false, false, false, false, false]
	arrache = avant if usee else [false, false, false, false, false, false, false, false]
	if not usee: fermer_tout()
	monter(mem)
	if enrichie: preparer(); depouiller(); envoyer()
	else: mailler()

var pieces_a_refaire := false
var bouts := [null, null]
func lire_neutre() -> void:
	if neutre.is_empty():
		for p in JSON.parse_string(Circuit.lire("neutre").get_string_from_utf8()): neutre.append(Vector3(p[0], p[1], p[2]))
func refaire(mem: Memoire) -> void:
	lire_neutre(); var debut := neuve_caisse == null
	if debut: corps.mesh = null; _surf.clear(); neuve_caisse = Carrosserie.new(); add_child(neuve_caisse); monter(mem)
	var m := neuve_caisse.mat; arriere = [m]; var art := {}; var ton := []; var deux_tons := []; var page := {}
	for q in faces:
		if (q[0] & 31) >= 16: var g := neutre[q[2][0]].x < 0.0; page[g] = mini(page.get(g, 99), q[0] & 31)
	for q in faces:
		var p: int = q[0] & 31
		if p == 6 and q[3][0].x > 230 and q[3][0] == q[3][1]: teinte_toit = mem.decoder(q[0], q[1], Rect2i(q[3][0], Vector2i.ONE), true).get_pixel(0, 0)
		if p == 14 and ton.is_empty(): ton = [q[0], q[1]]
		if p == 5 and deux_tons.is_empty(): deux_tons = [q[0], q[1]]
		if p < 16: continue
		var x := 0.0
		for i in q[2]: x += neutre[i].x
		var c := "art_g" if x < 0.0 else "art_d"
		var dec := Vector2i((p - page[x < 0.0]) * 128, 0)
		if not art.has(c): art[c] = [(q[0] & 384) | page[x < 0.0], q[1], Rect2i(q[3][0] + dec, Vector2i.ONE), []]
		for i in q[2].size(): var a := pt(neutre[q[2][i]]); var u: Vector2i = q[3][i] + dec; art[c][2] = art[c][2].expand(u).merge(Rect2i(u, Vector2i.ONE)); art[c][3].append([a.y, -a.z, u])
	for c in art:
		var r: Rect2i = art[c][2]; var t := mem.textures(art[c][0], art[c][1], r); m.set_shader_parameter(c, t[0]); m.set_shader_parameter(c + "0", t[1])
		m.set_shader_parameter(c.replace("art", "pose"), Vector4(droite(art[c][3], 0, r.position.x, r.size.x).x, droite(art[c][3], 0, r.position.x, r.size.x).y, droite(art[c][3], 1, r.position.y, r.size.y).x, droite(art[c][3], 1, r.position.y, r.size.y).y))
	if ton.size(): m.set_shader_parameter("capot", moyenne(mem.decoder(ton[0], ton[1], Rect2i(175, 20, 45, 40), true)))
	if deux_tons.size(): m.set_shader_parameter("haut_aile", moyenne(mem.decoder(deux_tons[0], deux_tons[1], Rect2i(2, 4, 14, 14), true))); m.set_shader_parameter("bas_aile", moyenne(mem.decoder(deux_tons[0], deux_tons[1], Rect2i(2, 28, 12, 14), true)))
	m.set_shader_parameter("toit", teinte_toit); m.set_shader_parameter("combi", Color.from_hsv(fposmod(numero * 0.381, 1.0), 0.75, 0.55)); m.set_shader_parameter("allumes", 1.0 if nuit else 0.0); m.set_shader_parameter("graine", numero * 3.7)
	var usee := false
	for i in range(32, som.size()): usee = usee or som[i].distance_to(neutre[i]) * S > 0.1
	if not usee: annonce = [false, false, false, false, false, false, false, false]; arrache = annonce.duplicate(); fermer_tout(); neuve_caisse.neuf(); bouts = [null, null]
	depouiller(); envoyer(); deformer()
static func droite(L: Array, q: int, o: int, n: int) -> Vector2:
	var sx := 0.0; var su := 0.0; var xx := 0.0; var xu := 0.0; var k := float(L.size())
	for l in L: var u: float = (l[2][q] - o + 0.5) / n; sx += l[q]; su += u; xx += l[q] * l[q]; xu += l[q] * u
	var b := (k * xu - sx * su) / maxf(k * xx - sx * sx, 1.0e-06); return Vector2((su - b * sx) / k, b)
static func moyenne(im: Image) -> Color:
	var s := Vector3.ZERO; var n := 0
	for y in range(0, im.get_height(), 2): for x in range(0, im.get_width(), 2): var c := im.get_pixel(x, y).srgb_to_linear(); s += Vector3(c.r, c.g, c.b); n += 1
	s /= maxi(n, 1); return Color(s.x, s.y, s.z).linear_to_srgb()
func balancer(j: int, vit: float) -> void:
	var b: Array = bouts[j]; var p := neuve_caisse.pans[4 + j]; var t := Time.get_ticks_msec() * 0.001; var a: float = b[2] * (0.2 + 0.03 * clampf(absf(vit) / 15.0, 0.0, 1.0) * sin(t * 31.0 + numero)); var B := Basis(Vector3(0, 1, 0), a * b[1]); p.transform = Transform3D(B, b[0] - B * b[0])

func materiau(k: String, t: Array, page: int, r: Rect2i, t_corps := false) -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = load("res://tole.gdshader" if enrichie else "res://matiere.gdshader"); s.set_shader_parameter("img", t[0]); s.set_shader_parameter("orig", t[1]); if k == "arriere": arriere.append(s)
	var p := {}
	match k:
		"voiture": p = {rugosite = 0.42, reflet = 0.5, metal = 0.15, vernis = 1.0}
		"arriere": p = {rugosite = 0.42, reflet = 0.5, metal = 0.1, vernis = 1.0, feux = 1.7}
		"toit": p = {rugosite = 0.4, reflet = 0.5, metal = 0.1, vernis = 1.0}
		"vitre": p = {rugosite = 0.05, reflet = 0.9, vernis = 1.0}
		"vitrecote": p = {rugosite = 0.12, reflet = 0.8, vernis = 1.0}
		"pneu": p = {rugosite = 0.75, reflet = 0.4}
		"dessous": p = {rugosite = 1.0, reflet = 0.0}
	if enrichie:
		p.verre = 1.0 if k in ["vitre", "vitrecote"] and not (page == 6 and t_corps) else 0.0
		p.tole = 0.6 if k in ["voiture", "arriere"] else 0.0
		p.feu_bas = float(25 - r.position.y)
		p.genre = 2 if k == "vitre" else 1 if k == "vitrecote" and not t_corps else 6 if k == "arriere" else 5 if page == 8 else 4 if page == 14 else 3 if k in ["voiture", "vitrecote"] else 0
		if p.genre in [1, 2]: p.cadre = teinte_toit
		p.porte = page >= 16
		p.combi = Color.from_hsv(fposmod(numero * 0.381, 1.0), 0.75, 0.55); p.allumes = 1.0 if nuit else 0.0
	else: p.feu_bas = float(25 - r.position.y)
	for q in p: s.set_shader_parameter(q, p[q])
	return s

func bosseler(v: PackedVector3Array) -> void:
	if enrichie and v.size() == som.size() and not neuve:
		var pire := 0; var m := 0.0
		for i in range(32, v.size()):
			var e := v[i].distance_squared_to(som[i])
			if e > m: m = e; pire = i
		if m > 90.0: heurt.emit(self, global_transform * pt(v[pire]), sqrt(m) * S)
	som = v
	if enrichie: deformer()
	elif _surf.size(): mailler()


signal tombe(v: Voiture, morceaux: Array)
var epingles: Array = []
signal heurt(v: Voiture, ou: Vector3, force: float)
static var neutre := PackedVector3Array()
const FIN := 6
var _tri: Array = []
var _coin: Array = []
var _forme: ImageTexture
var degat := PackedFloat32Array()
var arrache := [false, false, false, false, false, false, false, false]

func preparer() -> void:
	lire_neutre()
	_tri = []; _coin = []; var nf := []; var de := {}
	for s in _surf:
		for t in range(0, s[1].size(), 3):
			var f := [s[1][t], s[1][t + 1], s[1][t + 2]]; var n := (pt(neutre[f[1]]) - pt(neutre[f[0]])).cross(pt(neutre[f[2]]) - pt(neutre[f[0]])).normalized()
			for i in f:
				if not de.has(i): de[i] = []
				de[i].append(_tri.size())
			_tri.append(f); nf.append(n)
	var empreinte := []
	for s in _surf: empreinte.append([s[1], s[2]])
	var h := hash(empreinte)
	if gabarits.has(h):
		_coin = gabarits[h][1]; habiller(gabarits[h][0]); return
	var m := ArrayMesh.new(); var cle := {}; var k0 := 0
	for s in _surf:
		var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var W := PackedFloat32Array(); var B := PackedFloat32Array(); var I := PackedInt32Array()
		for t in range(0, s[1].size(), 3):
			var f: Array = _tri[k0]; var n: Vector3 = nf[k0]; var w := []
			for i in f:
				var pan := []
				for q in de[i]: if nf[q].dot(n) > 0.74: pan.append(q)
				var c := "%d %s" % [i, pan]
				if not cle.has(c): cle[c] = _coin.size(); _coin.append([i, pan, de[i]])
				w.append(cle[c])
			var base := P.size()
			for a in FIN + 1:
				for b in FIN + 1 - a:
					var z := Vector3(FIN - a - b, a, b) / FIN
					P.append(pt(neutre[f[0]]) * z.x + pt(neutre[f[1]]) * z.y + pt(neutre[f[2]]) * z.z); N.append(n)
					U.append(s[2][t] * z.x + s[2][t + 1] * z.y + s[2][t + 2] * z.z); W.append_array([w[0], w[1], w[2], 0.0]); B.append_array([z.x, z.y, z.z, 0.0])
			var o := func(a: int, b: int) -> int: return base + a * (FIN + 1) - a * (a - 1) / 2 + b
			for a in FIN:
				for b in FIN - a:
					I.append_array([o.call(a, b), o.call(a, b + 1), o.call(a + 1, b)])
					if a + b < FIN - 1: I.append_array([o.call(a + 1, b), o.call(a, b + 1), o.call(a + 1, b + 1)])
			k0 += 1
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = P; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_CUSTOM0] = W; A[Mesh.ARRAY_CUSTOM1] = B; A[Mesh.ARRAY_INDEX] = I
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	gabarits[h] = [m, _coin]; habiller(m)

static var gabarits := {}

const PANNEAUX := [[[45, 37, 52, 53, 46, 38], 0.17], [[42, 50, 32, 33, 74, 75], 0.17], [[88, 89, 90, 59, 62], 0.1], [[91, 92, 93, 70, 69], 0.1]]
func depouiller() -> void:
	if neuve_caisse:
		for j in 4: neuve_caisse.pans[j].visible = not (arrache[4 + j] or battants.has(j))
		return
	var o := Vector4(1.0 if arrache[4] or battants.has(0) else 0.0, 1.0 if arrache[5] or battants.has(1) else 0.0, 1.0 if arrache[6] or battants.has(2) else 0.0, 1.0 if arrache[7] or battants.has(3) else 0.0)
	for s in _surf: s[0].set_shader_parameter("ote", o)

func panneau(j: int) -> Node3D:
	if neuve_caisse: var z := neuve_caisse.detacher(j); z.reparent(self); return z
	var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var c := Vector3.ZERO; var m := ArrayMesh.new(); var mats := []; var lots := []
	for s in _surf:
		var g: int = s[0].get_shader_parameter("genre") if s[0].get_shader_parameter("genre") != null else 0; var po: bool = s[0].get_shader_parameter("porte") == true
		if (j < 2 and g != 4) or (j >= 2 and not po): continue
		P = PackedVector3Array(); N = PackedVector3Array(); U = PackedVector2Array()
		for t in range(0, s[1].size(), 3):
			var q := [pt(som[s[1][t]]), pt(som[s[1][t + 1]]), pt(som[s[1][t + 2]])]; var g0: Vector3 = (pt(neutre[s[1][t]]) + pt(neutre[s[1][t + 1]]) + pt(neutre[s[1][t + 2]])) / 3.0
			if [g0.y > 0.0, g0.y < 1.0, g0.x > 0.0, g0.x < 0.0][j]: continue
			var n: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]).normalized()
			for k in [0, 2, 1]: P.append(q[k]); N.append(n); U.append(s[2][t + k]); c += q[k]
		if P.size(): lots.append([P, N, U]); mats.append(s[0])
	var nb := 0
	for l in lots: nb += l[0].size()
	if nb == 0: return null
	c /= nb
	for l in lots:
		for i in l[0].size(): l[0][i] -= c
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = l[0]; A[Mesh.ARRAY_NORMAL] = l[1]; A[Mesh.ARRAY_TEX_UV] = l[2]; m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	var n := MeshInstance3D.new(); n.mesh = m; n.layers = 2; add_child(n); n.position = c
	for i in mats.size():
		var t := ShaderMaterial.new(); t.shader = load("res://matiere.gdshader"); t.set_shader_parameter("envers", 1.0); n.set_surface_override_material(i, t)
		for k in ["img", "orig", "rugosite", "reflet", "metal", "vernis"]: t.set_shader_parameter(k, mats[i].get_shader_parameter(k))
	return n

func arracher() -> void:
	var neuf := false
	for j in 4:
		if arrache[4 + j]: continue
		var m := 0.0; var k := 0
		for i in PANNEAUX[j][0]:
			if degat[i] > PANNEAUX[j][1]: k += 1
			m = maxf(m, degat[i])
		if not is_inside_tree() or not visible: continue
		if k < 2 and m < PANNEAUX[j][1] * 1.8:
			if m > PANNEAUX[j][1] * 0.75: entrouvrir(j)
			continue
		var q: Node3D = battants[j][3] if battants.has(j) else panneau(j)
		if battants.has(j): q.reparent(self); battants[j][0].queue_free(); battants.erase(j)
		arrache[4 + j] = true; neuf = true
		if q: tombe.emit(self, [q])
		if j == 0: for e in epingles: e.visible = false
	if neuf: depouiller()

func habiller(m: ArrayMesh) -> void:
	corps.mesh = m; corps.extra_cull_margin = 0.6
	for i in _surf.size(): corps.set_surface_override_material(i, _surf[i][0])
	_forme = null; deformer()

func deformer() -> void:
	if neuve_caisse:
		degat.resize(som.size())
		for i in som.size(): degat[i] = som[i].distance_to(neutre[i]) * S
		neuve_caisse.deformer(som, neutre); placer(); arracher(); return
	var nt := PackedVector3Array(); var n := _coin.size(); var d := PackedFloat32Array(); d.resize(n * 12); degat.resize(som.size())
	for i in som.size(): degat[i] = som[i].distance_to(neutre[i]) * S
	for f in _tri: var a := pt(som[f[0]]); nt.append((pt(som[f[1]]) - a).cross(pt(som[f[2]]) - a).normalized())
	for k in n:
		var c: Array = _coin[k]; var p := pt(som[c[0]]); var a := Vector3.ZERO; var b := Vector3.ZERO
		for q in c[1]: a += nt[q]
		for q in c[2]: b += nt[q]
		a = a.normalized(); b = b.normalized(); if b == Vector3.ZERO: b = a
		d[4 * k] = p.x; d[4 * k + 1] = p.y; d[4 * k + 2] = p.z; d[4 * k + 3] = degat[c[0]]
		var o := 4 * (n + k); d[o] = a.x; d[o + 1] = a.y; d[o + 2] = a.z; o += 4 * n; d[o] = b.x; d[o + 1] = b.y; d[o + 2] = b.z
	var im := Image.create_from_data(n, 3, false, Image.FORMAT_RGBAF, d.to_byte_array())
	if _forme == null:
		_forme = ImageTexture.create_from_image(im)
		for s in _surf: s[0].set_shader_parameter("forme", _forme)
	else: _forme.update(im)
	placer(); arracher()

static func pt(p: Vector3) -> Vector3: return Vector3(p.x, -p.y, -p.z) * S

func mailler() -> void:
	var m := ArrayMesh.new(); var plan := {}
	for s in _surf:
		var ix: PackedInt32Array = s[1]
		for t in range(0, ix.size(), 3):
			var n := (pt(som[ix[t + 1]]) - pt(som[ix[t]])).cross(pt(som[ix[t + 2]]) - pt(som[ix[t]]))
			if n.length_squared() < 1.0e-14: continue
			n = n.normalized()
			for j in 3:
				var i := ix[t + j]
				if not plan.has(i): plan[i] = []
				plan[i].append(n)
	for s in _surf:
		var ix: PackedInt32Array = s[1]; var P := PackedVector3Array(); var N := PackedVector3Array(); P.resize(ix.size()); N.resize(ix.size()); var uv: PackedVector2Array = s[2].duplicate()
		for t in range(0, ix.size(), 3):
			for j in 3: P[t + j] = pt(som[ix[t + j]])
			var n := (P[t + 1] - P[t]).cross(P[t + 2] - P[t]).normalized()
			for j in 3:
				var q := Vector3.ZERO
				for a in plan.get(ix[t + j], []): if a.dot(n) > 0.74: q += a
				N[t + j] = q.normalized() if q != Vector3.ZERO else n
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = P; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_TEX_UV] = s[2]
		for t in range(0, ix.size(), 3):
			for a in [P, N, uv]: var x = a[t + 1]; a[t + 1] = a[t + 2]; a[t + 2] = x
		A[Mesh.ARRAY_VERTEX] = P; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_TEX_UV] = uv
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); m.surface_set_material(m.get_surface_count() - 1, s[0])
	corps.mesh = m
	for i in _surf.size(): corps.set_surface_override_material(i, null)
	placer()

func piece(m: Mesh, mt: Material, parent: Node3D, loin := 0.0) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mt; i.layers = 2; parent.add_child(i)
	if loin > 0.0: i.visibility_range_end = loin; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return i

func monter(mem: Memoire) -> void:
	for p in pieces: if is_instance_valid(p) and p.get_parent() == self: p.queue_free()
	pieces.clear(); roues.clear(); pots.clear()
	var pot := Node3D.new(); add_child(pot); pieces.append(pot); pots.append(pot)
	if not enrichie: return
	var m := Roue.pieces(); var cle := "pneu"; var z := Carrosserie.roue() if neuve_caisse else {}
	if not neuve_caisse and not cache.has(cle):
		var tp := 13; var cl := 29887
		for q in faces: if (q[0] & 31) == 13: tp = q[0]; cl = q[1]; break
		var s := ShaderMaterial.new(); s.shader = load("res://pneu.gdshader")
		s.set_shader_parameter("img", mem.textures(tp, cl, Rect2i(0, 0, 64, 64), true)[0]); s.set_shader_parameter("zone", Vector4(0, 0, 1.0 / 64, 1.0 / 64)); cache[cle] = s
	for r in ROUES:
		var base := Node3D.new(); add_child(base); pieces.append(base)
		var tourne := Node3D.new(); base.add_child(tourne)
		if r[2] < 0: tourne.rotation.y = PI
		var axe := Node3D.new(); tourne.add_child(axe)
		if neuve_caisse: piece(z.pneu, z.mpneu, axe).lod_bias = 0.45; piece(z.jante, z.mjante, axe, 90.0).lod_bias = 0.45; piece(z.ecrous, z.mecrous, axe, 25.0)
		else: piece(m.pneu, cache[cle], axe); piece(m.jante, m.mjante, axe, 130.0); piece(m.disque, m.mdisque, axe, 24.0); piece(m.etrier, m.metrier, tourne, 24.0)
		base.scale = Vector3.ONE * RAY
		var f := piece(m.fond, m.mfond, self, 60.0); pieces.append(f); f.visible = neuve_caisse == null
		roues.append({base = base, axe = axe, fond = f, r = r})
	var tub := piece(m.tube, m.mtube, pot, 45.0); tub.visible = neuve_caisse == null; tub.scale = Vector3(0.24, 0.047, 0.047); tub.rotation.z = PI / 2.0
	feux.clear(); langues.clear()
	for j in 3:
		var s := ShaderMaterial.new(); s.shader = load("res://flamme.gdshader"); s.set_shader_parameter("graine", j * 0.11); s.set_shader_parameter("boule", 1.0 if j == 2 else 0.0); feux.append(s)
		var q := QuadMesh.new(); q.size = Vector2(1.05, 0.46) if j < 2 else Vector2(0.85, 0.85); q.center_offset = Vector3(0.52, 0, 0) if j < 2 else Vector3.ZERO
		var t := piece(q, s, pot); t.visible = false; t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; langues.append(t)
		if j < 2: t.basis = Basis(Vector3(0, 1, 0), Vector3(0, 0, 1) if j == 0 else Vector3(1, 0, 0), Vector3(1, 0, 0) if j == 0 else Vector3(0, 0, -1)); t.position.y = 0.01
		else: t.position.y = 0.26
	barres = [[], []]; epingles.clear()
	if neuve_caisse: return
	for j in 2:
		barres[j] = []
		for i in PARE[j].size() - 1: var q := piece(m.barre, m.mnoir, self, 90.0); barres[j].append(q); pieces.append(q)
		for i in PARE[j].size() - 2: var q := piece(m.boule, m.mnoir, self, 35.0); barres[j].append(q); pieces.append(q)
	epingles.clear()
	for i in 2: var q := piece(m.epingle, m.mtube, self, 28.0); epingles.append(q); pieces.append(q)
	for i in 2:
		var t := piece(m.retro, m.mnoir, self, 70.0); pieces.append(t); t.scale = Vector3(0.09, 0.17, 0.11); t.rotation.z = PI / 2.0; var g := piece(m.retro, m.mglace, t, 40.0); g.scale = Vector3(0.1, 0.84, 0.84); g.position.x = 0.47; t.name = "retro%d" % i

const PARE := [[[44, -165, 440, 86], [44, -163, 482, 92], [54, -78, 497, 92], [55, 80, 497, 92], [36, 164, 482, 92], [36, 165, 440, 86]],
	[[86, -170, -470, 82], [86, -162, -516, 82], [87, 163, -516, 82], [87, 171, -470, 82]]]
var barres := [[], []]
func barre(q: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var y := (b - a).normalized(); var x := y.cross(Vector3(0, 0, 1)).normalized(); q.transform = Transform3D(Basis(x, y * (a.distance_to(b)), x.cross(y)), (a + b) / 2.0)

func placer() -> void:
	if neuve_caisse: pots[0].position = Vector3(0.93, 0.66, -0.225)
	else: pots[0].position = pt(som[43] if som.size() == 103 else Vector3(0, -490, 60)) + Vector3(-0.24, 0.015, 0.075)
	if not enrichie: return
	for q in roues:
		var a := pt(som[q.r[0]]); var b := pt(som[q.r[1]]); var c := (a + b) / 2.0; var cote: float = q.r[2]
		q.c = Vector3(c.x - cote * (0.095 if neuve_caisse else 0.155), c.y, minf(-RAY, c.z - RAY + 0.0))
		q.lacet = clampf(atan2((b - a).x, -(b - a).y) if (b - a).y < 0.0 else atan2(-(b - a).x, (b - a).y), -0.5, 0.5)
		q.base.position = q.c
		q.fond.position = Vector3(c.x - cote * 0.012, c.y, -47.0 * S); q.fond.scale = Vector3(0.4 * cote, 0.41, 0.41)
		var aile: Array = AILES[roues.find(q)][1]; var ecr := 0.0
		for j in aile: ecr = maxf(ecr, degat[j[0]])
		q.fond.position.x -= cote * minf(ecr * 1.3, 0.3); q.fond.scale.y = 0.41 - minf(ecr * 0.8, 0.12); q.fond.scale.z = q.fond.scale.y
	tourner(0.0, braque)
	for j in 2:
		if arrache[j]: continue
		if neuve_caisse: attache(j); continue
		var P := []; var mal := 0.0
		for c in PARE[j]: P.append(pt(Vector3(c[1], c[2], c[3]) + som[c[0]] - neutre[c[0]])); mal = maxf(mal, som[c[0]].distance_to(neutre[c[0]]) * S)
		if mal > 0.075:
			var g0: float = som[PARE[j][0][0]].distance_to(neutre[PARE[j][0][0]]); var g1: float = som[PARE[j][-1][0]].distance_to(neutre[PARE[j][-1][0]]); var f := smoothstep(0.075, 0.1, mal)
			for i in P.size(): var u := i / float(P.size() - 1); P[i] += Vector3(0, (0.16 if j == 1 else -0.1) * f, 0.33 * f) * (1.0 - u if g0 > g1 else u)
			if traine == null: traine = Node3D.new(); add_child(traine)
			traine.position = P[0] if g0 > g1 else P[P.size() - 1]; traine.set_meta("j", j)
		for i in barres[j].size():
			if i < P.size() - 1: barre(barres[j][i], P[i], P[i + 1])
			else: barres[j][i].position = P[i - P.size() + 2]
		if mal > 0.14 and is_inside_tree():
			arrache[j] = true; if traine and traine.get_meta("j") == j: traine.queue_free(); traine = null
			var bloc := Node3D.new(); add_child(bloc); bloc.position = (P[0] + P[P.size() - 1]) / 2.0
			for q in barres[j]: q.reparent(bloc)
			tombe.emit(self, [bloc]); barres[j] = []
	if neuve_caisse: return
	for i in 2:
		var a := som[45 if i == 0 else 37].lerp(som[52 if i == 0 else 53], 0.25)
		if epingles.size() > i: epingles[i].position = pt(a) + Vector3(0, 0.0, -0.012)
	for i in 2:
		var t := get_node_or_null("retro%d" % i)
		if t and degat[47 if i == 0 else 39] > 0.07 and not arrache[2 + i] and is_inside_tree(): arrache[2 + i] = true; t.name = "tombe"; tombe.emit(self, [t]); continue
		if t: t.position = pt(som[47 if i == 0 else 39]) + Vector3(-0.055 if i == 0 else 0.055, 0.16, 0.02)

func attache(j: int) -> void:
	var mal := 0.0; var pire := 0.0; var cote := 1.0
	for c in PARE[j]:
		var d := som[c[0]].distance_to(neutre[c[0]]) * S; mal = maxf(mal, d); if d > pire and absf(c[1]) > 100: pire = d; cote = signf(c[1])
	if mal > 0.14 and is_inside_tree():
		arrache[j] = true; bouts[j] = null; if traine and traine.get_meta("j") == j: traine.queue_free(); traine = null
		var q := panneau(4 + j); tombe.emit(self, [q])
	elif mal > 0.075:
		if bouts[j] == null: bouts[j] = [Vector3(-cote * 0.7, -2.0 if j == 0 else 2.2, -0.45), -cote, smoothstep(0.075, 0.1, mal)]
		if traine == null: traine = Node3D.new(); add_child(traine)
		traine.position = Vector3(cote * 0.8, -2.2 if j == 0 else 2.4, -0.05); traine.set_meta("j", j)

func perdre_roue(i: int) -> Node3D:
	if i >= roues.size() or roues[i].get("partie", false): return null
	var q: Dictionary = roues[i]; q.partie = true; var n := Node3D.new(); add_child(n); n.transform = q.base.transform
	for m in q.axe.get_children(): if not m.mesh == Roue.pieces().disque: var c: MeshInstance3D = m.duplicate(); n.add_child(c); m.visible = false
	return n
func tourner(d: float, br: float) -> void:
	angle = fposmod(angle + d / RAY, TAU); braque = br
	for q in roues:
		var s := -1.0 if q.r[2] > 0 else 1.0
		q.axe.rotation.x = angle * s
		q.base.basis = Basis(Vector3(0, 0, -1), q.lacet + (br if q.r[3] else 0.0)).scaled(Vector3.ONE * RAY)
