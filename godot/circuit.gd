class_name Circuit extends RefCounted
const VERSION := 3
const S := 1.0 / 220.0
const M := 2097151
const EP := 0.45
const CH := 0.035
var b: PackedByteArray
var mem: Memoire
var lieu := ""
var bin := StreamPeerBuffer.new()
var acces := []; var vues := []; var mats := {}; var nom_mat := []; var zones := {}; var uvs := {}; var meshes := []; var noeuds := []; var fait := {}; var pages := {}; var gris_ := {}
signal avance(f: float)

static func dossier() -> String: return Reglages.racine() + "circuits/v%d/" % VERSION
static func chemin(n: String) -> String: return dossier() + n + ".bin"
static func pret(l: String) -> bool:
	if FileAccess.file_exists("res://data/" + l + ".bin"): return true
	for n in [l, l + "_ciel.png", l + "_herbe.png", "neutre"]: if not FileAccess.file_exists(chemin(n)): return false
	return true
static func lire(n: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(chemin(n) if FileAccess.file_exists(chemin(n)) else "res://data/" + n + ".bin")
static func existe(n: String) -> bool: return FileAccess.file_exists(chemin(n)) or FileAccess.file_exists("res://data/" + n + ".bin")

func w(a: int) -> int: return b.decode_u32(a & M)
func i(a: int) -> int: return b.decode_s32(a & M)
func h(a: int) -> int: return b.decode_s16(a & M)
func uh(a: int) -> int: return b.decode_u16(a & M)
func ok(p: int) -> bool: return p >= 2147549184 and p < 2149580800 and (p & 3) == 0
func pres(d: int) -> int:
	while ok(w(d + 28)): d = w(d + 28)
	return d
func som(vt: int, k: int) -> Vector3: return Vector3(h(vt + 8 * k), h(vt + 8 * k + 2), h(vt + 8 * k + 4))


func faces(d: int, genre: int) -> Array:
	var r := []; var vt := w(d); var q := w(d + 16)
	if genre == 0:
		var n := uh(d + 42)
		for k in n: r.append(face(q + 32 * k, q + 32 * k + 22, vt, 4))
		q += 32 * n
		for k in uh(d + 44): r.append(face(q + 24 * k, q + 24 * k + 18, vt, 3))
	elif genre == 2:
		for k in w(d + 20): r.append(face(q + 48 * k, q + 48 * k + 38, vt, 4))
	else:
		for k in w(d + 20):
			var a := q + 36 * k; var c := []
			for j in 4: var t := w(a + 4 + 4 * j); c.append([Vector3(h(a + 20 + 4 * j), -h(a + 22 + 4 * j), 0), t & 255, (t >> 8) & 255])
			r.append([w(a + 8) >> 16, w(a + 4) >> 16, c])
	return r
func face(a: int, ix: int, vt: int, n: int) -> Array:
	var c := []
	for j in n: var t := w(a + 4 + 4 * j); c.append([som(vt, uh(ix + 2 * j)), t & 255, (t >> 8) & 255])
	return [w(a + 8) >> 16, w(a + 4) >> 16, c]
func pos(o: int) -> Vector3: return Vector3(i(o + 8), i(o + 12), i(o + 16))
func rot(o: int) -> Array: return range(9).map(func(k): return h(o + 56 + 2 * k) / 4096.0)
func monde(R: Array, c: Vector3, p: Vector3) -> Vector3:
	return Vector3(R[0] * p.x + R[1] * p.y + R[2] * p.z + c.x, -(R[3] * p.x + R[4] * p.y + R[5] * p.z + c.y), -(R[6] * p.x + R[7] * p.y + R[8] * p.z + c.z)) * S
func valide(o: int) -> bool:
	var d := w(o + 88); var t := w(o + 96)
	if not (ok(d) and t in [0, 1, 2] and ok(w(d + 16)) and w(d + 20) > 0 and w(d + 20) < 500): return false
	if t != 1 and not (ok(w(d)) and w(d + 4) > 0 and w(d + 4) < 900): return false
	return absi(i(o + 8)) < 2000000 and absi(i(o + 16)) < 2000000

func page(tp: int, cl: int) -> Image:
	var k := Vector2i(tp & 415, cl)
	if not pages.has(k):
		var im := mem.decoder(k.x, cl, Rect2i(0, 0, 256, 256)); var o := im.get_data()
		for q in range(3, o.size(), 4): if o[q]: o[q] = 255
		im = Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, o)
		if im.detect_alpha() != Image.ALPHA_NONE: im.fix_alpha_edges()
		pages[k] = im
	return pages[k]
func etendue(v: Array) -> Rect2i:
	var r := Rect2i(v[0][1], v[0][2], 1, 1)
	for c in v: r = r.merge(Rect2i(c[1], c[2], 1, 1))
	return r
func gris(tp: int, cl: int, v: Array) -> bool:
	var k := Vector2i(tp & 415, cl)
	if not gris_.has(k):
		var o := page(tp, cl).get_region(etendue(v)).get_data(); var s := Vector3.ZERO
		for q in range(0, o.size(), 4): s += Vector3(o[q], o[q + 1], o[q + 2])
		s /= o.size() / 4.0; var g := maxf(s.x, maxf(s.y, s.z)); gris_[k] = (g - minf(s.x, minf(s.y, s.z))) / (g + 8.0) < 0.16
	return gris_[k]


func vue(d: PackedByteArray) -> int:
	while bin.get_position() & 3: bin.put_u8(0)
	vues.append({buffer = 0, byteOffset = bin.get_position(), byteLength = d.size()}); bin.put_data(d); return vues.size() - 1
func acc(a) -> int:
	var d: PackedByteArray = a.to_byte_array(); var t := "VEC3" if a is PackedVector3Array else "VEC2"; var lo = a[0]; var hi = a[0]
	for p in a: lo = lo.min(p); hi = hi.max(p)
	acces.append({bufferView = vue(d), componentType = 5126, count = a.size(), type = t, min = [lo.x, lo.y, lo.z] if t == "VEC3" else [lo.x, lo.y], max = [hi.x, hi.y, hi.z] if t == "VEC3" else [hi.x, hi.y]}); return acces.size() - 1
func matiere(tp: int, cl: int, genre: String, v: Array) -> int:
	var k := [tp & 415, cl, genre]
	if not mats.has(k): mats[k] = nom_mat.size(); nom_mat.append("%s_%03x_%04x" % [genre, k[0], cl]); zones[k] = {}
	zones[k][etendue(v)] = true; return mats[k]
func bloc(L: Dictionary, m: int) -> Array:
	if not L.has(m): L[m] = [PackedVector3Array(), PackedVector2Array(), PackedVector3Array()]
	return L[m]
func maillage(nom: String, L: Dictionary) -> int:
	var pr := []
	for m in L:
		if L[m][0].is_empty(): continue
		var t := uvs.size(); uvs[t] = [m, L[m][1]]
		pr.append({attributes = {POSITION = acc(L[m][0]), NORMAL = acc(L[m][2]), TEXCOORD_0 = -1 - t}, material = m})
	if pr.is_empty(): return -1
	meshes.append({name = nom, primitives = pr}); return meshes.size() - 1
func poser(nom: String, d: int, genre: String, o: int, forme: int, tourne: bool) -> void:
	var cle := [d, genre]
	if not fait.has(cle):
		var L := {}
		for f in faces(d, forme):
			var v: Array = f[2]; var P := []; var T := []
			for c in v: P.append(Vector3(c[0].x, -c[0].y, -c[0].z) * S); T.append(Vector2(c[1] + 0.5, c[2] + 0.5))
			var B := bloc(L, matiere(f[0], f[1], "bitume" if genre == "sol" and gris(f[0], f[1], v) else genre, v))
			for t in ([[0, 2, 1]] if v.size() == 3 else [[0, 2, 1], [1, 2, 3]]):
				var n: Vector3 = (P[t[1]] - P[t[0]]).cross(P[t[2]] - P[t[0]]); if n.length() < 1.0e-09: continue
				n = n.normalized()
				for q in t: B[0].append(P[q]); B[1].append(T[q]); B[2].append(n)
		if forme == 1 and L.size():
			var lo := Vector3.INF; var hi := -Vector3.INF
			for m in L: for p in L[m][0]: lo = lo.min(p); hi = hi.max(p)
			var c := (lo + hi) / 2.0; var e := (hi - lo) / 2.0 + Vector3.ONE * 1.0e-06
			for m in L: for q in L[m][0].size(): var k: Vector3 = (L[m][0][q] - c) / e; L[m][2][q] = Vector3(k.x * 0.95, k.y * 0.75 + 0.15, 0.55).normalized()
		fait[cle] = maillage("%s_%x" % [genre, d & 16777215], L)
	if fait[cle] < 0: return
	var R: Array = rot(o) if tourne else [1, 0, 0, 0, 1, 0, 0, 0, 1]; var c := pos(o)
	noeuds.append({name = nom, mesh = fait[cle], matrix = [R[0], -R[3], -R[6], 0, -R[1], R[4], R[7], 0, -R[2], R[5], R[8], 0, c.x * S, -c.y * S, -c.z * S, 1]})


var grille := {}
func sur_piste(p: Vector2) -> bool:
	for t in grille.get(Vector2i((p / 8.0).floor()), []):
		var x: float = (t[1] - t[0]).cross(p - t[0]); var y: float = (t[2] - t[1]).cross(p - t[1]); var z: float = (t[0] - t[2]).cross(p - t[2])
		if (x >= -1.0e-06 and y >= -1.0e-06 and z >= -1.0e-06) or (x <= 1.0e-06 and y <= 1.0e-06 and z <= 1.0e-06): return true
	return false
static func plan(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
func coin(z: Array) -> Vector2: return Vector2(snappedf(z[0].x, 0.1), snappedf(z[0].z, 0.1))


var panneaux := {}
func panneau(tp: int, cl: int, A: Array, B: Array, Ah: Array, Bh: Array) -> Array:
	var cle := [tp & 415, cl, A[1], A[2], B[1], B[2], Ah[1], Ah[2], Bh[1], Bh[2]]
	if panneaux.has(cle): return panneaux[cle]
	var r := Rect2i(A[1], A[2], 1, 1)
	for z in [B, Ah, Bh]: r = r.merge(Rect2i(z[1], z[2], 1, 1))
	var im := mem.decoder(tp & 415, cl, r)
	var lire := func(x: float, y: float) -> Vector3:
		var a := Vector2(A[1], A[2]).lerp(Vector2(B[1], B[2]), x); var h := Vector2(Ah[1], Ah[2]).lerp(Vector2(Bh[1], Bh[2]), x); var u := a.lerp(h, y).round(); var c := im.get_pixel(int(u.x) - r.position.x, int(u.y) - r.position.y); return Vector3(c.r, c.g, c.b)
	var mieux := INF; var ligne := 1.0
	for y in [1.0, 0.97, 0.94, 0.9, 0.86, 0.0, 0.03, 0.06, 0.1]:
		var e: float = 0.02 * (1.0 - y)
		for i in 32: e += (lire.call((i + 1) / 32.0, y) - lire.call(i / 32.0, y)).length()
		if e < mieux: mieux = e; ligne = y
	var bords := 0.0
	for x in [0.0, 1.0]: for i in 16: bords = maxf(bords, (lire.call(x, 0.1 + 0.8 * (i + 1) / 16.0) - lire.call(x, 0.1 + 0.8 * i / 16.0)).length())
	var point := Vector2.INF
	if mieux > 2.2:
		var C := []
		for i in 14: for j in 8: C.append([lire.call(i / 13.0, j / 7.0), Vector2(A[1], A[2]).lerp(Vector2(B[1], B[2]), i / 13.0).lerp(Vector2(Ah[1], Ah[2]).lerp(Vector2(Bh[1], Bh[2]), i / 13.0), j / 7.0)])
		var plus := -1
		for a in C:
			var n := 0
			for q in C: n += int((a[0] - q[0]).length_squared() < 0.012)
			if n > plus: plus = n; point = a[1] + Vector2(0.5, 0.5)
	panneaux[cle] = [ligne, bords < 0.35, point]; return panneaux[cle]
func murets(murs: Array) -> void:
	var au: Array[Vector2] = []; var compte := {}; var sols := []
	for k in 20: var p := pos(2149475112 + 320 * k); for d in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]: au.append(Vector2(p.x, -p.z) * S + d)
	for k in h(2149358436):
		var o := 2148342836 + 128 * k; var R := rot(o); var c := pos(o)
		for f in faces(pres(w(o + 88)), 0):
			var P: Array[Vector2] = []
			for v in f[2]: P.append(plan(monde(R, c, v[0])))
			var lo := P[0]; var hi := P[0]
			for p in P: lo = lo.min(p); hi = hi.max(p)
			var cle := Vector2i(f[0] & 415, f[1]); var n := 0
			for a in au: if a.x >= lo.x and a.y >= lo.y and a.x <= hi.x and a.y <= hi.y: n += 1
			compte[cle] = compte.get(cle, 0) + n; sols.append([cle, P])
	var piste = null
	for k in compte: if piste == null or compte[k] > compte[piste]: piste = k
	for s in sols:
		if s[0] != piste: continue
		var P: Array = s[1]
		for t in ([[0, 1, 2]] if P.size() == 3 else [[0, 1, 2], [1, 3, 2]]):
			var T := [P[t[0]], P[t[1]], P[t[2]]]; var lo: Vector2 = T[0].min(T[1]).min(T[2]) / 8.0; var hi: Vector2 = T[0].max(T[1]).max(T[2]) / 8.0
			for x in range(int(floor(lo.x)), int(floor(hi.x)) + 1): for y in range(int(floor(lo.y)), int(floor(hi.y)) + 1): var g := Vector2i(x, y); if not grille.has(g): grille[g] = []
			for x in range(int(floor(lo.x)), int(floor(hi.x)) + 1): for y in range(int(floor(lo.y)), int(floor(hi.y)) + 1): grille[Vector2i(x, y)].append(T)
	var W := []; var V := {}
	for o in murs:
		var R := rot(o); var c := pos(o)
		for f in faces(pres(w(o + 88)), 2):
			var q := []
			for v in f[2]: q.append([monde(R, c, v[0]), v[1], v[2]])
			q.sort_custom(func(x, y): return x[0].y < y[0].y)
			var A: Array = q[0]; var B: Array = q[1]; var ha: Array = q[2]; var hb: Array = q[3]
			if plan(hb[0] - A[0]).length() < plan(ha[0] - A[0]).length(): var z := ha; ha = hb; hb = z
			var d := plan(B[0] - A[0])
			if d.length() < 0.001: continue
			var n := Vector2(-d.y, d.x) / d.length(); var m := plan(A[0] + B[0]) / 2.0; var cote := [false, false]
			for e in [0.6, 1.5, 2.5]: cote[0] = cote[0] or sur_piste(m + n * e); cote[1] = cote[1] or sur_piste(m - n * e)
			W.append({A = A, B = B, Ah = ha, Bh = hb, n = n, s = 0 if cote[0] == cote[1] else (-1 if cote[0] else 1), m = matiere(f[0], f[1], "muret", f[2]), pan = panneau(f[0], f[1], A, B, ha, hb)})
	for k in W.size(): for z in [W[k].A, W[k].B]: var c := coin(z); if not V.has(c): V[c] = []
	for k in W.size(): for z in [W[k].A, W[k].B]: V[coin(z)].append(k)
	for tour in 200:
		var change := false
		for q in W:
			if q.s: continue
			for z in [q.A, q.B]:
				for j in V[coin(z)]:
					var r: Dictionary = W[j]
					if r.s and absf(r.n.dot(q.n)) > 0.3: q.s = r.s * (1 if r.n.dot(q.n) > 0 else -1); change = true; break
				if q.s: break
		if not change: break
	for q in W:
		if not q.s: q.s = (-1 if lieu == "bowl" else 1) * (1 if q.n.dot(Vector2(0, 12) - plan(q.A[0] + q.B[0]) / 2.0) > 0 else -1)
		q.n = q.n * q.s
	var L := {}
	for q in W:
		var N := Vector3(q.n.x, 0, q.n.y); var e := []
		for z in [[q.A, q.Ah], [q.B, q.Bh]]:
			var lst: Array = V[coin(z[0])]; var r: Vector2 = W[lst[0]].n
			for j in lst: if absf(W[j].n.dot(q.n)) < 0.999: r = W[j].n
			var o: Vector2 = (q.n + r) / (1.0 + q.n.dot(r)) if q.n.dot(r) > 0.2 else q.n
			var O := Vector3(o.x, 0, o.y); var p0: Vector3 = z[0][0]; var H: float = z[1][0].y - p0.y; var rr := CH / H
			var uv := func(y: float) -> Vector2: return Vector2(z[0][1] + (z[1][1] - z[0][1]) * y + 0.5, z[0][2] + (z[1][2] - z[0][2]) * y + 0.5)
			var pt := func(x: float, y: float) -> Vector3: return p0 + Vector3(0, y, 0) + O * x
			e.append({P = [pt.call(0, 0), pt.call(0, H - CH), pt.call(CH, H), pt.call(EP - CH, H), pt.call(EP, H - CH), pt.call(EP, 0)], T = [uv.call(0), uv.call(1 - rr), uv.call(1), uv.call(0.62), uv.call(1 - rr), uv.call(0)], U = uv.call(q.pan[0]) if q.pan[2] == Vector2.INF else q.pan[2], bout = lst.size() == 1})
		var D := bloc(L, q.m)
		for k in 5:
			var P := [e[0].P[k], e[1].P[k], e[1].P[k + 1], e[0].P[k + 1]]; var T := [e[0].U, e[1].U, e[1].U, e[0].U]
			if k == 0: T = [e[0].T[0], e[1].T[0], e[1].T[1], e[0].T[1]]
			elif k == 4 and q.pan[1]: T = [e[1].T[4], e[0].T[4], e[0].T[5], e[1].T[5]]
			var ctr: Vector3 = (q.A[0] + q.B[0]) / 2.0 + N * EP / 2.0 + Vector3(0, 0.45, 0); var n: Vector3 = (P[1] - P[0]).cross(P[2] - P[0])
			if n.dot((P[0] + P[1] + P[2] + P[3]) / 4.0 - ctr) < 0: P.reverse(); T.reverse()
			quad(D, P, T)
		for x in e:
			if x.bout: for j in [[0, 1, 4, 5], [1, 2, 3, 4]]: quad(D, [x.P[j[0]], x.P[j[1]], x.P[j[2]], x.P[j[3]]], [x.U, x.U, x.U, x.U])
	var me := maillage("muret", L)
	if me >= 0: noeuds.append({name = "muret", mesh = me})
func quad(D: Array, P: Array, T: Array) -> void:
	var n: Vector3 = (P[1] - P[0]).cross(P[2] - P[0]); if n.length() < 1.0e-09: return
	for q in [0, 1, 2, 0, 2, 3]: D[0].append(P[q]); D[1].append(T[q]); D[2].append(n.normalized())


func voisines(im: PackedByteArray, a: Rect2i, c: Rect2i) -> bool:
	if a.intersects(c): return true
	for q in [[a, c], [c, a]]:
		var x: Rect2i = q[0]; var y: Rect2i = q[1]
		if x.end.x == y.position.x and ecart(im, Vector2i(x.end.x - 1, maxi(x.position.y, y.position.y)), Vector2i(0, 1), Vector2i(1, 0), mini(x.end.y, y.end.y) - maxi(x.position.y, y.position.y)): return true
		if x.end.y == y.position.y and ecart(im, Vector2i(maxi(x.position.x, y.position.x), x.end.y - 1), Vector2i(1, 0), Vector2i(0, 1), mini(x.end.x, y.end.x) - maxi(x.position.x, y.position.x)): return true
	return false
func ecart(im: PackedByteArray, p: Vector2i, pas: Vector2i, saut: Vector2i, n: int) -> bool:
	if n <= 4: return false
	var s := 0
	for k in n:
		var u := ((p.y + pas.y * k) * 256 + p.x + pas.x * k) * 4; var v := u + (saut.y * 256 + saut.x) * 4
		s += absi(im[u] - im[v]) + absi(im[u + 1] - im[v + 1]) + absi(im[u + 2] - im[v + 2])
	return s / (3.0 * n) < 26.0
func fusion(k: Array) -> Array:
	var im := page(k[0], k[1]).get_data(); var Z: Array = zones[k].keys(); var change := true
	while change:
		change = false
		for x in Z.size():
			for y in range(x + 1, Z.size()):
				if voisines(im, Z[x], Z[y]): Z[x] = Z[x].merge(Z[y]); Z.remove_at(y); change = true; break
			if change: break
	Z.sort_custom(func(x, y): return x.get_area() > y.get_area()); return Z
func marge(o: Image) -> Image:
	var W := o.get_width(); var H := o.get_height(); var q := Image.create_empty(W + 32, H + 32, false, Image.FORMAT_RGBA8)
	for y in 3: for x in 3:
		var s := Rect2i([0, 0, W - 1][x], [0, 0, H - 1][y], W if x == 1 else 1, H if y == 1 else 1); var t := o.get_region(s)
		t.resize(W if x == 1 else 16, H if y == 1 else 16, Image.INTERPOLATE_NEAREST); q.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i([0, 16, W + 16][x], [0, 16, H + 16][y]))
	return q
func opaque(im: Image) -> Image: im.convert(Image.FORMAT_RGB8); im.convert(Image.FORMAT_RGBA8); return im

func fabriquer(ram: PackedByteArray, m: Memoire, l: String, arbre: SceneTree) -> void:
	b = ram; mem = m; lieu = l; DirAccess.make_dir_recursive_absolute(dossier()); await arbre.process_frame
	var n := {}; var aire := {}; var suivant := func(g: String) -> String: n[g] = n.get(g, -1) + 1; return "%s_%d" % [g, n[g]]
	for k in h(2149358436):
		var o := 2148342836 + 128 * k; poser(suivant.call("sol"), pres(w(o + 88)), "sol", o, 0, true)
		for f in faces(w(o + 88), 0):
			if gris(f[0], f[1], f[2]): continue
			var r := etendue(f[2]); if r.size.x > 41 and r.size.y > 41: var c := [f[0], f[1], r]; aire[c] = aire.get(c, 0) + 1
		if k % 8 == 0: avance.emit(0.15 * k / h(2149358436)); await arbre.process_frame
	var vus := {}; var murs := []
	for z in [[2149388612, 2149466112], [2149481552, 2149481552 + 128 * h(2148364084)]]:
		for o in range(z[0], z[1], 128):
			if not valide(o): continue
			var c := [pos(o), pres(w(o + 88))]
			if vus.has(c): continue
			vus[c] = true
			match w(o + 96):
				1: poser(suivant.call("arbre"), c[1], "arbre", o, 1, false)
				0: poser(suivant.call("decor"), c[1], "decor", o, 0, true)
				_: murs.append(o)
	avance.emit(0.25); await arbre.process_frame
	murets(murs); avance.emit(0.35); await arbre.process_frame

	var Z := {}; var attente := []
	for k in mats:
		Z[k] = []
		for r in fusion(k): Z[k].append([r, mem.commander(k[0], k[1], r)]); attente.append(Z[k][-1][1])
		await arbre.process_frame
	var ciel := [mem.commander(13, 29631, Rect2i(0, 120, 256, 91), true), mem.commander(13, 30079, Rect2i(0, 211, 256, 45), true)]; var sol = null
	for k in aire: if sol == null or aire[k] > aire[sol]: sol = k
	var herbe := -1; if sol != null: herbe = mem.commander(sol[0], sol[1], Rect2i(sol[2].position, sol[2].size - Vector2i.ONE), true)
	attente.append_array(ciel); if herbe >= 0: attente.append(herbe)
	var total := attente.size(); var debut := Time.get_ticks_msec()
	while attente.size() and Time.get_ticks_msec() - debut < 120000:
		attente = attente.filter(func(q): return not mem.livrees.has(q)); avance.emit(0.35 + 0.35 * (1.0 - float(attente.size()) / total)); await arbre.process_frame
	var J := {asset = {version = "2.0"}, scene = 0, scenes = [{nodes = range(noeuds.size())}], nodes = noeuds, meshes = meshes, materials = [], textures = [], images = [], samplers = [{magFilter = 9728, minFilter = 9984, wrapS = 33071, wrapT = 33071}], extensionsUsed = ["EXT_texture_webp"]}
	var coupe := {}; var fini := 0
	for k in mats:
		var im := page(k[0], k[1]).duplicate() as Image; var G := Image.create_empty(1024, 1024, false, Image.FORMAT_RGBA8); var u := Rect2i(256, 256, 0, 0); var L := []
		for z in Z[k]:
			var r: Rect2i = z[0]; var o: Image = mem.livrees.get(z[1])
			if o == null: o = im.get_region(r); o.resize(r.size.x * 4, r.size.y * 4, Image.INTERPOLATE_CUBIC)
			if im.get_region(r).detect_alpha() == Image.ALPHA_NONE: o = opaque(o)
			L.append([r, o]); u = r if u.size.x == 0 else u.merge(r); G.blit_rect(marge(o), Rect2i(0, 0, o.get_width() + 32, o.get_height() + 32), r.position * 4 - Vector2i(16, 16)); mem.livrees.erase(z[1])
		for z in L: G.blit_rect(z[1], Rect2i(Vector2i.ZERO, z[1].get_size()), z[0].position * 4)
		u = Rect2i(u.position - Vector2i.ONE, u.size + Vector2i(2, 2)).intersection(Rect2i(0, 0, 256, 256)); coupe[mats[k]] = u
		im = im.get_region(u); G = G.get_region(Rect2i(u.position * 4, u.size * 4)); if im.detect_alpha() == Image.ALPHA_NONE: G.convert(Image.FORMAT_RGB8)
		J.images.append({bufferView = vue(G.save_webp_to_buffer(true, 0.93)), mimeType = "image/webp"}); J.images.append({bufferView = vue(im.save_png_to_buffer()), mimeType = "image/png"})
		var t: int = J.textures.size(); J.textures.append({sampler = 0, extensions = {EXT_texture_webp = {source = t}}}); J.textures.append({sampler = 0, source = t + 1})
		J.materials.append({name = nom_mat[mats[k]], doubleSided = true, alphaMode = "MASK", alphaCutoff = 0.5, emissiveFactor = [1, 1, 1], emissiveTexture = {index = t + 1}, pbrMetallicRoughness = {baseColorTexture = {index = t}, metallicFactor = 0, roughnessFactor = 1}})
		fini += 1; avance.emit(0.7 + 0.25 * fini / mats.size()); await arbre.process_frame
	for me in meshes: for p in me.primitives:
		var q: Array = uvs[-1 - p.attributes.TEXCOORD_0]; var u: Rect2i = coupe[q[0]]; var T: PackedVector2Array = q[1]
		for x in T.size(): T[x] = (T[x] - Vector2(u.position)) / Vector2(u.size)
		p.attributes.TEXCOORD_0 = acc(T)
	while bin.get_position() & 3: bin.put_u8(0)
	J.bufferViews = vues; J.accessors = acces; J.buffers = [{byteLength = bin.get_size()}]
	var js := JSON.stringify(J).to_utf8_buffer(); while js.size() & 3: js.append(32)
	if not FileAccess.file_exists(chemin("neutre")): ecrire("neutre", neutre())
	var c := Image.create_empty(1024, 544, false, Image.FORMAT_RGBA8)
	for q in 2: if mem.livrees.has(ciel[q]): c.blit_rect(mem.livrees[ciel[q]], Rect2i(0, 0, 1024, [364, 180][q]), Vector2i(0, [0, 364][q])); mem.livrees.erase(ciel[q])
	c.convert(Image.FORMAT_RGB8); ecrire(l + "_ciel.png", c.save_png_to_buffer())
	if mem.livrees.has(herbe): var t: Image = mem.livrees[herbe]; t.convert(Image.FORMAT_RGB8); ecrire(l + "_herbe.png", t.save_png_to_buffer()); mem.livrees.erase(herbe)
	else: ecrire(l + "_herbe.png", c.get_region(Rect2i(0, 0, 8, 8)).save_png_to_buffer())
	var o := StreamPeerBuffer.new(); for v in [1179937895, 2, 28 + js.size() + bin.get_size(), js.size(), 1313821514]: o.put_u32(v)
	o.put_data(js); o.put_u32(bin.get_size()); o.put_u32(5130562); o.put_data(bin.data_array); ecrire(l, o.data_array)
	avance.emit(1.0)
func neutre() -> PackedByteArray:
	var n := {}; var mieux := "[]"
	for k in 20:
		var d := w(2149475112 + 320 * k + 88)
		if not ok(d): continue
		d = pres(d); var r := []
		for q in w(d + 4): var p := som(w(d), q); r.append([p.x, p.y, p.z])
		var t := JSON.stringify(r); n[t] = n.get(t, 0) + 1
		if n[t] > n.get(mieux, 0): mieux = t
	return mieux.to_utf8_buffer()
func ecrire(n: String, d: PackedByteArray) -> void:
	var t := chemin(n) + ".tmp"; var f := FileAccess.open(t, FileAccess.WRITE); if f == null: return
	f.store_buffer(d); f.close(); DirAccess.rename_absolute(t, chemin(n))
