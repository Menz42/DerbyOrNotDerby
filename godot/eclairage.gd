class_name Eclairage extends RefCounted
const VERSION := 1
const CASE := 2.0
const PAS := 0.4
const MAILLE := Vector3(2.5, 1.6, 2.5)
const SOURCE := "#version 450\nlayout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;\nstruct Tri { vec4 a, b, c; };      // a.w couleur, b.w sorte (1 piste, 2 sol, 3 muret, 4 decor, 5 arbre), c.w opacite\nlayout(set = 0, binding = 0, std430) readonly buffer A { Tri tri[]; };\nlayout(set = 0, binding = 1, std430) readonly buffer B { uint debut[]; };\nlayout(set = 0, binding = 2, std430) readonly buffer C { uint liste[]; };\nlayout(set = 0, binding = 3, std430) buffer D { vec4 sol[]; };\nlayout(set = 0, binding = 4, std430) buffer E { vec4 sol2[]; };\nlayout(set = 0, binding = 5, std430) buffer F { vec4 air[]; };\nlayout(set = 0, binding = 6, std430) buffer G { vec4 sortie[]; };\nlayout(set = 0, binding = 7, std430) readonly buffer H { vec4 origine; vec4 fin; ivec4 grille; ivec4 carte; ivec4 volume; vec4 maille; vec4 soleil; vec4 couleur; vec4 ciel; vec4 lampe[33]; };\nlayout(push_constant) uniform P { ivec4 coin; ivec4 mode; };      // mode.x : 0 sol, 1 lissage du sol, 2 air ; y rayons, z graine\nuint g;\nfloat al() { g = g * 747796405u + 2891336453u; uint w = ((g >> ((g >> 28u) + 4u)) ^ g) * 277803737u; return float((w >> 22u) ^ w) / 4294967296.0; }\nbool croise(uint i, vec3 o, vec3 d, out float t) {\n\tvec3 a = tri[i].a.xyz, e1 = tri[i].b.xyz - a, e2 = tri[i].c.xyz - a, p = cross(d, e2); float det = dot(e1, p); if (abs(det) < 1e-9) return false;\n\tfloat inv = 1.0 / det; vec3 s = o - a; float u = dot(s, p) * inv; if (u < -1e-4 || u > 1.0001) return false;\n\tvec3 q = cross(s, e1); float v = dot(d, q) * inv; if (v < -1e-4 || u + v > 1.0001) return false; t = dot(e2, q) * inv; return t > 0.0;\n}\nbool lancer(vec3 o, vec3 d, float loin, bool ombre, bool vise_sol, out float t, out uint id) {\n\tt = loin; id = 0xFFFFFFFFu; vec3 inv = 1.0 / mix(d, vec3(1e-7), lessThan(abs(d), vec3(1e-7))), t0 = (origine.xyz - o) * inv, t1 = (fin.xyz - o) * inv, lo = min(t0, t1), hi = max(t0, t1);\n\tfloat e = max(max(lo.x, max(lo.y, lo.z)), 0.0), s = min(hi.x, min(hi.y, hi.z)); if (e >= s) return false;\n\tvec3 p = o + d * (e + 1e-4); ivec3 c = clamp(ivec3((p - origine.xyz) / origine.w), ivec3(0), grille.xyz - 1), pas = ivec3(sign(d)); vec3 delta = abs(origine.w * inv), suiv = (origine.xyz + (vec3(c) + step(vec3(0.0), d)) * origine.w - o) * inv;\n\tfor (int k = 0; k < 600; k++) {\n\t\tint n = (c.y * grille.z + c.z) * grille.x + c.x; float bord = min(suiv.x, min(suiv.y, suiv.z));\n\t\tfor (uint j = debut[n]; j < debut[n + 1]; j++) {\n\t\t\tuint i = liste[j]; float q; if (!croise(i, o, d, q)) continue;\n\t\t\tif (vise_sol) { bool piste = tri[i].b.w == 1.0; if (tri[i].b.w == 5.0 || !(q < t - 0.03 || (piste && q < t + 0.03))) continue; }\n\t\t\telse { if (q >= t || q < 0.004) continue; if (tri[i].c.w < 1.0 && al() > tri[i].c.w) continue; }\n\t\t\tt = q; id = i; if (ombre) return true;\n\t\t}\n\t\tif (id != 0xFFFFFFFFu && t <= bord + (vise_sol ? 0.05 : 0.0)) return true;\n\t\tif (bord > loin) break;\n\t\tif (suiv.x <= suiv.y && suiv.x <= suiv.z) { c.x += pas.x; suiv.x += delta.x; } else if (suiv.y <= suiv.z) { c.y += pas.y; suiv.y += delta.y; } else { c.z += pas.z; suiv.z += delta.z; }\n\t\tif (any(lessThan(c, ivec3(0))) || any(greaterThanEqual(c, grille.xyz))) break;\n\t}\n\treturn id != 0xFFFFFFFFu;\n}\nvec3 boule() { float z = al() * 2.0 - 1.0, a = al() * 6.2831853, r = sqrt(max(0.0, 1.0 - z * z)); return vec3(r * cos(a), z, r * sin(a)); }\nvec3 vers(vec3 n) { return normalize(n + boule() * 0.999); }      // reparti comme la lumiere diffuse\nvec3 direct(vec3 p, vec3 n) {\n\tvec3 l = vec3(0.0); float q; uint j; vec3 s = normalize(soleil.xyz + boule() * 0.02); float c = dot(n, s);\n\tif (c > 0.0 && couleur.w > 0.5 && !lancer(p, s, 400.0, true, false, q, j)) l += couleur.rgb * c;\n\tint nb = int(lampe[32].x); if (nb > 0) {\n\t\tvec3 v = lampe[int(al() * float(nb)) % nb].xyz - p; float d = length(v); v /= d; float k = max(dot(n, v), 0.0) * pow(max(1.0 - pow(d / 34.0, 4.0), 0.0), 2.0) * pow(max(d, 1.0), -1.2);\n\t\tif (k > 0.0 && !lancer(p, v, d - 0.1, true, false, q, j)) l += vec3(1.0, 0.86, 0.66) * 7.0 * k * float(nb);\n\t}\n\treturn l;\n}\n// ce qui arrive de la direction d : a = 1 si c'est le ciel, sinon rgb = la lumiere renvoyee par ce qu'on touche\nvec4 chemin(vec3 o, vec3 d) {\n\tvec3 l = vec3(0.0), f = vec3(1.0);\n\tfor (int r = 0; r < 3; r++) {\n\t\tfloat t; uint i; if (!lancer(o, d, 400.0, false, false, t, i)) return r == 0 ? vec4(0.0, 0.0, 0.0, 1.0) : vec4(l + f * ciel.rgb, 0.0);\n\t\tvec3 n = normalize(cross(tri[i].b.xyz - tri[i].a.xyz, tri[i].c.xyz - tri[i].a.xyz)); if (dot(n, d) > 0.0) n = -n; if (tri[i].b.w == 5.0) n = normalize(boule() + vec3(0.0, 0.5, 0.0) - d * 0.5);\n\t\to += d * t + n * 0.02; f *= unpackUnorm4x8(floatBitsToUint(tri[i].a.w)).rgb; l += f * direct(o, n); d = vers(n);\n\t}\n\treturn vec4(l, 0.0);\n}\nvoid main() {\n\tivec2 z = ivec2(gl_GlobalInvocationID.xy) + coin.xy; if (z.x >= coin.z || z.y >= coin.w) return;\n\tif (mode.x == 0) {\n\t\tint k = z.y * carte.x + z.x; g = uint(k) * 9781u + uint(mode.z) * 6271u + 77u; float q; uint i; vec4 s = vec4(0.0), s2 = vec4(0.0); int n = mode.y, bons = 0;\n\t\tfor (int e = 0; e < 16; e++) {\n\t\t\tvec2 u = (vec2(z) + (vec2(e & 3, e >> 2) + 0.5) / 4.0) * maille.w + origine.xz; vec3 p = vec3(u.x, 1.4, u.y); if (!lancer(p, vec3(0.0, -1.0, 0.0), 6.0, false, true, q, i)) { q = 1.4; bons++; } else if (tri[i].b.w > 2.5 && q < 1.25) continue; else { bons++; if (tri[i].b.w == 1.0) s2.x += 1.0 / 16.0; }\n\t\t\tp.y = 1.4 - q + 0.03; float q2; uint j; if (couleur.w < 0.5 || !lancer(p, normalize(soleil.xyz + boule() * 0.01), 400.0, true, false, q2, j)) s2.y += 1.0;\n\t\t\tfor (int r = 0; r < n / 16; r++) s += chemin(p, vers(vec3(0.0, 1.0, 0.0)));\n\t\t}\n\t\tfloat w = float(max(bons, 1)); sol[k] = s / (w * float(n / 16)); s2.y /= w; s2.w = float(bons) / 16.0; sol2[k] = s2;\n\t} else if (mode.x == 1) {\n\t\tvec4 s = vec4(0.0), s2 = vec4(0.0); float w = 0.0, w2 = 0.0, w3 = 0.0;\n\t\tfor (int y = -4; y <= 4; y++) for (int x = -4; x <= 4; x++) {\n\t\t\tivec2 c = clamp(z + ivec2(x, y), ivec2(0), carte.xy - 1); int k = c.y * carte.x + c.x; float d = float(x * x + y * y), v = sol2[k].w;\n\t\t\tfloat a = exp(-d * 0.35) * (v + 1e-4); s += sol[k] * a; w += a; float h = exp(-d * 1.4) * (v + 1e-4); s2.y += sol2[k].y * h; w2 += h; float m = exp(-d * 0.22); s2.x += sol2[k].x * m; w3 += m;\n\t\t}\n\t\tint k = z.y * carte.x + z.x; sortie[k * 2] = s / w; sortie[k * 2 + 1] = vec4(s2.x / w3, s2.y / w2, 0.0, 1.0);\n\t} else {\n\t\tivec3 c = ivec3(z.x, z.y / volume.z, z.y % volume.z); int k = z.y * volume.x + z.x; g = uint(k) * 9781u + uint(mode.z) * 6271u + 131u; vec4 v = vec4(0.0); vec3 b = vec3(0.0); float h = 0.0; int n = mode.y;\n\t\tfor (int r = 0; r < n; r++) {\n\t\t\tvec3 p = origine.xyz + (vec3(c) + 0.5 + (vec3(al(), al(), al()) - 0.5) * 0.5) * maille.xyz, d = boule(); p.y = max(p.y, 0.15); vec4 l = chemin(p, d); v += vec4(d, 1.0) * l.a; b += l.rgb; h += dot(l.rgb, vec3(0.33)) * d.y;\n\t\t}\n\t\tair[k * 2] = v / float(n); b /= float(n); air[k * 2 + 1] = vec4(b, h / float(n) / max(dot(b, vec3(0.33)), 1e-4));\n\t}\n}"


var sommets := PackedFloat32Array()
var bas := Vector3.INF
var haut := -Vector3.INF
signal avance(f: float)

static func chemin(l: String) -> String: return Circuit.dossier() + "lumiere%d_%s.bin" % [VERSION, l]
static func pret(l: String) -> bool: return FileAccess.file_exists(chemin(l))

static func creer(rd: RenderingDevice, d: PackedByteArray) -> RID: return rd.storage_buffer_create(d.size(), d)

func triangles(decor: Node3D, boites := []) -> PackedFloat32Array:
	var T := []; var clair := {}
	for n in decor.find_children("*", "MeshInstance3D", true, false):
		if not n.mesh is ArrayMesh: continue
		var t: Transform3D = n.global_transform
		for i in n.mesh.get_surface_count():
			var m := n.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null: continue
			var k: String = m.resource_name.get_slice("_", 0); var piste: bool = k == "bitume" or (k == "sol" and (m.resource_name.ends_with("747f") or m.resource_name.ends_with("757e")))
			var sorte := 1.0 if piste else 2.0 if k == "sol" else 3.0 if k == "muret" else 5.0 if k == "arbre" else 4.0
			if not clair.has(m):
				var im: Image = m.albedo_texture.get_image().duplicate() if m.albedo_texture else Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
				if im.is_compressed(): im.decompress()
				im.convert(Image.FORMAT_RGBA8); im.resize(16, 16, Image.INTERPOLATE_BILINEAR); clair[m] = im
			var im: Image = clair[m]; var A: Array = n.mesh.surface_get_arrays(i); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var U: PackedVector2Array = A[Mesh.ARRAY_TEX_UV]; var I = A[Mesh.ARRAY_INDEX]; var nb: int = I.size() if I else V.size()
			for q in range(0, nb - 2, 3):
				var a: int = I[q] if I else q; var b: int = I[q + 1] if I else q + 1; var c: int = I[q + 2] if I else q + 2
				var u := (U[a] + U[b] + U[c]) / 3.0; var co := im.get_pixel(clampi(int(u.x * 16.0), 0, 15), clampi(int(u.y * 16.0), 0, 15)).srgb_to_linear()
				var P := [t * V[a], t * V[b], t * V[c]]
				if piste: for p in P: bas = bas.min(p); haut = haut.max(p)
				if sorte == 5.0:
					var o := t.origin; for tour in 2: var R := Basis(Vector3.UP, PI / 2.0 * tour); T.append([o + R * (P[0] - o), o + R * (P[1] - o), o + R * (P[2] - o), Color(co.r * 0.5, co.g * 0.5, co.b * 0.5), sorte, 0.6])
				else: T.append([P[0], P[1], P[2], co, sorte, 1.0])
	for q in boites:
		var v: AABB = q[1].grow(-0.12); var C := []
		for i in 8: C.append(q[0] * v.get_endpoint(i))
		for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]: for z in [[0, 1, 2], [0, 2, 3]]: T.append([C[f[z[0]]], C[f[z[1]]], C[f[z[2]]], Color(0.2, 0.2, 0.2), 4.0, 0.85])
	bas = Vector3(bas.x - 45.0, -0.6, bas.z - 45.0); haut = Vector3(haut.x + 45.0, 25.0, haut.z + 45.0)
	var r := PackedFloat32Array(); var w := PackedByteArray(); w.resize(4)
	for q in T:
		var lo: Vector3 = q[0].min(q[1]).min(q[2]); var hi: Vector3 = q[0].max(q[1]).max(q[2])
		if lo.x > haut.x or lo.z > haut.z or hi.x < bas.x or hi.z < bas.z or lo.y > haut.y: continue
		var c: Color = q[3]; w.encode_u32(0, 16777216 | (int(clampf(c.b, 0, 1) * 255) << 16) | (int(clampf(c.g, 0, 1) * 255) << 8) | int(clampf(c.r, 0, 1) * 255))
		r.append_array([q[0].x, q[0].y, q[0].z, w.decode_float(0), q[1].x, q[1].y, q[1].z, q[4], q[2].x, q[2].y, q[2].z, q[5]])
	return r

func calculer(l: String, decor: Node3D, a: Dictionary, ciel: Color, lampes: Array, arbre: SceneTree, finesse := 1.0, boites := []) -> bool:
	var rd := RenderingServer.create_local_rendering_device()
	if rd == null: return false
	var t0 := Time.get_ticks_msec(); var T := triangles(decor, boites); if T.is_empty(): rd.free(); return false
	var G := Vector3i(((haut - bas) / CASE).ceil()); haut = bas + Vector3(G) * CASE; var N := G.x * G.y * G.z; var nb := T.size() / 12
	var compte := PackedInt32Array(); compte.resize(N + 1); var refs := PackedInt32Array()
	for i in nb:
		var p := [Vector3(T[12 * i], T[12 * i + 1], T[12 * i + 2]), Vector3(T[12 * i + 4], T[12 * i + 5], T[12 * i + 6]), Vector3(T[12 * i + 8], T[12 * i + 9], T[12 * i + 10])]
		var lo: Vector3 = p[0].min(p[1]).min(p[2]); var hi: Vector3 = p[0].max(p[1]).max(p[2]); var c0 := Vector3i(((lo - bas) / CASE - Vector3.ONE * 0.01).floor()).clamp(Vector3i.ZERO, G - Vector3i.ONE); var c1 := Vector3i(((hi - bas) / CASE + Vector3.ONE * 0.01).floor()).clamp(Vector3i.ZERO, G - Vector3i.ONE)
		var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]); var an := n.abs(); var X := an.max_axis_index(); var Y := (X + 1) % 3; var Z := (X + 2) % 3; var d := n.dot(p[0])
		var c := Vector3i.ZERO
		for y in range(c0[Y], c1[Y] + 1): for z in range(c0[Z], c1[Z] + 1):
			var x0 := c0[X]; var x1 := c1[X]
			if n[X] != 0.0 and x1 > x0:
				var m := (d - n[Y] * (bas[Y] + (y + 0.5) * CASE) - n[Z] * (bas[Z] + (z + 0.5) * CASE)) / n[X]; var e := (an[Y] + an[Z]) / an[X] * CASE * 0.51 + 0.02
				x0 = maxi(x0, int(floor((m - e - bas[X]) / CASE))); x1 = mini(x1, int(floor((m + e - bas[X]) / CASE)))
			for x in range(x0, x1 + 1): c[X] = x; c[Y] = y; c[Z] = z; var k := (c.y * G.z + c.z) * G.x + c.x; compte[k + 1] += 1; refs.append(k); refs.append(i)
		if i % 4000 == 3999: await arbre.process_frame
	for k in N: compte[k + 1] += compte[k]
	var liste := PackedInt32Array(); liste.resize(maxi(refs.size() / 2, 1)); var ou := compte.duplicate()
	for j in range(0, refs.size(), 2): liste[ou[refs[j]]] = refs[j + 1]; ou[refs[j]] += 1
	var t1 := Time.get_ticks_msec(); await arbre.process_frame
	var src := RDShaderSource.new(); src.source_compute = SOURCE; var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error(sp.compile_error_compute); rd.free(); return false
	var sh := rd.shader_create_from_spirv(sp); var pl := rd.compute_pipeline_create(sh)
	var C := Vector2i(int(ceil((haut.x - bas.x) / PAS)), int(ceil((haut.z - bas.z) / PAS))); var W := Vector3i(int(ceil((haut.x - bas.x) / MAILLE.x)), 12, int(ceil((haut.z - bas.z) / MAILLE.z)))
	var E := PackedFloat32Array([bas.x, bas.y, bas.z, CASE, haut.x, haut.y, haut.z, 0]).to_byte_array(); E.append_array(PackedInt32Array([G.x, G.y, G.z, 0, C.x, C.y, 0, 0, W.x, W.y, W.z, 0]).to_byte_array())
	var so: Vector3 = -a.dir.normalized(); var co: Color = a.sol; E.append_array(PackedFloat32Array([MAILLE.x, MAILLE.y, MAILLE.z, PAS, so.x, so.y, so.z, 0, co.r * a.force, co.g * a.force, co.b * a.force, 1.0, ciel.r, ciel.g, ciel.b, 0]).to_byte_array())
	for i in 32: var p: Vector3 = lampes[i] if i < lampes.size() else Vector3.ZERO; E.append_array(PackedFloat32Array([p.x, p.y, p.z, 0]).to_byte_array())
	E.append_array(PackedFloat32Array([mini(lampes.size(), 32), 0, 0, 0]).to_byte_array())
	var vide := func(n: int) -> PackedByteArray: var o := PackedByteArray(); o.resize(n * 16); return o
	var B := [creer(rd, T.to_byte_array()), creer(rd, compte.to_byte_array()), creer(rd, liste.to_byte_array()), creer(rd, vide.call(C.x * C.y)), creer(rd, vide.call(C.x * C.y)), creer(rd, vide.call(W.x * W.y * W.z * 2)), creer(rd, vide.call(C.x * C.y * 2)), creer(rd, E)]
	var U: Array[RDUniform] = []
	for i in 8: var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.binding = i; u.add_id(B[i]); U.append(u)
	var set_ := rd.uniform_set_create(U, sh, 0); var fait := 0.0

	for m in [[0, C, int(maxf(16.0, 192.0 * finesse)), 0.7], [1, C, 0, 0.02], [2, Vector2i(W.x, W.y * W.z), int(maxf(16.0, 256.0 * finesse)), 0.28]]:
		var cote := 64 if m[0] != 1 else 512; var z := Vector2i.ZERO; var total := float(m[1].x * m[1].y)
		while z.y < m[1].y:
			var h := cote; z.x = 0
			while z.x < m[1].x:
				var q := Time.get_ticks_msec(); var pc := PackedInt32Array([z.x, z.y, mini(z.x + cote, m[1].x), mini(z.y + h, m[1].y), m[0], m[2], 1, 0]).to_byte_array()
				var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, pl); rd.compute_list_bind_uniform_set(cl, set_, 0); rd.compute_list_set_push_constant(cl, pc, pc.size()); rd.compute_list_dispatch(cl, ceili(cote / 8.0), ceili(h / 8.0), 1); rd.compute_list_end(); rd.submit(); rd.sync()
				z.x += cote; q = Time.get_ticks_msec() - q
				avance.emit(clampf(fait + m[3] * (z.y * m[1].x + minf(z.x, m[1].x) * h) / total, 0.0, 0.99)); await arbre.process_frame
				if q > 120 and cote > 16 and z.x >= m[1].x: cote /= 2
				elif q < 25 and cote < 512 and z.x >= m[1].x: cote *= 2
			z.y += h
		fait += m[3]
	var ds := rd.buffer_get_data(B[6]); var da := rd.buffer_get_data(B[5])
	for x in B: rd.free_rid(x)
	rd.free_rid(pl); rd.free_rid(sh); rd.free()
	var f := FileAccess.open_compressed(chemin(l) + ".tmp", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD); if f == null: return false
	f.store_var([bas, haut, C, W, demis(ds), demis(da)]); f.close(); DirAccess.rename_absolute(chemin(l) + ".tmp", chemin(l))
	print("lumiere %s : %d triangles, %d references, %s et %s, preparation %d ms, calcul %d ms" % [l, nb, liste.size(), C, W, t1 - t0, Time.get_ticks_msec() - t1]); return true
static func demis(d: PackedByteArray) -> PackedByteArray:
	var r := PackedByteArray(); var n := d.size(); var p := 0
	while p < n: var k := mini(n - p, 8192 * 16); var im := Image.create_from_data(k / 16, 1, false, Image.FORMAT_RGBAF, d.slice(p, p + k)); im.convert(Image.FORMAT_RGBAH); r.append_array(im.get_data()); p += k
	return r


static var garde := []
static var voute := []
static func ciel_vu(p: Vector3) -> float:
	if voute.is_empty(): return 1.0
	var W: Vector3i = voute[1]; var c := Vector3i(((p - voute[0]) / MAILLE).floor())
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= W.x or c.y >= W.y or c.z >= W.z: return 1.0
	return clampf(voute[2].decode_half(((c.y * W.z + c.z) * W.x + c.x) * 16 + 6) * 2.0, 0.0, 1.0)
static func couche(d: PackedByteArray, n: int, q: int) -> PackedByteArray:
	var r := PackedInt64Array(); var s := d.to_int64_array(); r.resize(n)
	for i in n: r[i] = s[2 * i + q]
	return r.to_byte_array()
static func declarer() -> void:
	var un := Image.create_empty(1, 1, false, Image.FORMAT_RGBAH); un.fill(Color(0, 0, 0, 1)); var deux := un.duplicate(); deux.fill(Color(0, 1, 0, 1)); var v := ImageTexture3D.new(); v.create(Image.FORMAT_RGBAH, 1, 1, 1, false, [un]); var t := ImageTexture.create_from_image(un); var t2 := ImageTexture.create_from_image(deux); garde = [t, t2, v]
	RenderingServer.global_shader_parameter_add("lum_sol", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, t); RenderingServer.global_shader_parameter_add("lum_bord", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, t2)
	RenderingServer.global_shader_parameter_add("lum_air", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, v); RenderingServer.global_shader_parameter_add("lum_renvoi", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, v)
	RenderingServer.global_shader_parameter_add("lum_o", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO); RenderingServer.global_shader_parameter_add("lum_t", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ONE); RenderingServer.global_shader_parameter_add("poussiere", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0.3, 0.25, 0.18)); RenderingServer.global_shader_parameter_add("lum_z", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
static func installer(l: String) -> bool:
	RenderingServer.global_shader_parameter_set("lum_o", Vector4.ZERO); voute = []
	if not pret(l): return false
	var f := FileAccess.open_compressed(chemin(l), FileAccess.READ, FileAccess.COMPRESSION_ZSTD); if f == null: return false
	var q = f.get_var(); if not q is Array or q.size() < 6: return false
	var C: Vector2i = q[2]; var W: Vector3i = q[3]; var T := []
	for k in 2: T.append(ImageTexture.create_from_image(Image.create_from_data(C.x, C.y, false, Image.FORMAT_RGBAH, couche(q[4], C.x * C.y, k))))
	for k in 2:
		var d := couche(q[5], W.x * W.y * W.z, k); var I: Array[Image] = []; var p := W.x * W.y * 8; var o := PackedByteArray(); o.resize(p)
		for z in W.z:
			var s := PackedByteArray()
			for y in W.y: var e := (y * W.z + z) * W.x * 8; s.append_array(d.slice(e, e + W.x * 8))
			I.append(Image.create_from_data(W.x, W.y, false, Image.FORMAT_RGBAH, s))
		var v := ImageTexture3D.new(); v.create(Image.FORMAT_RGBAH, W.x, W.y, W.z, false, I); T.append(v)
	voute = [q[0], W, q[5]]; garde = T; var n := ["lum_sol", "lum_bord", "lum_air", "lum_renvoi"]; for k in 4: RenderingServer.global_shader_parameter_set(n[k], T[k])
	RenderingServer.global_shader_parameter_set("lum_o", Vector4(q[0].x, q[0].y, q[0].z, 1.0)); RenderingServer.global_shader_parameter_set("lum_t", Vector4(C.x * PAS, W.x * MAILLE.x, W.y * MAILLE.y, W.z * MAILLE.z)); RenderingServer.global_shader_parameter_set("lum_z", C.y * PAS); return true
