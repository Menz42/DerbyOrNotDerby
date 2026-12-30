class_name Lettres extends Node3D
const RECUL := 1.6
var modeles := {}
var noeuds := {}
var figures: Array = []
var S := load("res://lettres.gdshader")

var glyphes := {}
var reflet: ImageTexture
var rayures: ImageTexture
const DU_JEU := {2148692940: "GO!", 2148692892: "360!", 2148692844: "RACE OVER"}

func _init() -> void:
	var b := FileAccess.get_file_as_bytes("res://data/lettres.bin"); var d := b.slice(4).decompress(b.decode_u32(0), FileAccess.COMPRESSION_DEFLATE); var o := 4
	for q in d.decode_u32(0):
		var nv := d.decode_u32(o + 16); var ni := d.decode_u32(o + 20); var c := String.chr(d.decode_u32(o)); var a := d.decode_float(o + 4); o += 24
		glyphes[c] = [a, d.slice(o, o + 12 * nv).to_vector3_array(), d.slice(o + 12 * nv, o + 24 * nv).to_vector3_array(), d.slice(o + 24 * nv, o + 24 * nv + 4 * ni).to_int32_array()]; o += 24 * nv + 4 * ni
	var i := Image.new(); i.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://data/reflet.webp.bin")); i.generate_mipmaps(); reflet = ImageTexture.create_from_image(i)

var mots := {}
func relief(t: String) -> ArrayMesh:
	if mots.has(t): return mots[t]
	var V := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var x := 0.0
	for c in t:
		if not glyphes.has(c): x += 0.22; continue
		var g: Array = glyphes[c]; var b := V.size()
		for v in g[1]: V.append(v + Vector3(x, -0.5, 0))
		N.append_array(g[2]); x += g[0] + 0.015
		for k in g[3]: I.append(k + b)
	for k in V.size(): V[k].x -= x / 2.0
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); mots[t] = m; return m

func matiere(teinte: Color) -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = S; s.set_shader_parameter("teinte", Vector3(teinte.r, teinte.g, teinte.b)); s.set_shader_parameter("reflet", reflet); s.set_shader_parameter("rayures", rayures); s.render_priority = 20; return s

func modele(d: PackedByteArray, p: int) -> void:
	var nv := d.decode_u32(p + 4); var nf := d.decode_u32(p + 8); var V := PackedVector3Array(); var o := p + 12
	for i in nv: V.append(Vector3(d.decode_s16(o), d.decode_s16(o + 2), d.decode_s16(o + 4))); o += 6
	var T := []; var L := Vector3(-1000000000.0, 0, 0); var x0 := 1000000000.0
	for v in V: x0 = minf(x0, v.x); L.x = maxf(L.x, v.x)
	for f in nf:
		var q := [d.decode_u16(o), d.decode_u16(o + 2), d.decode_u16(o + 4), d.decode_u16(o + 6)]; o += 8
		if q.max() >= nv: continue
		T.append([q[0], q[1], q[2]])
		if q[3] != q[2]: T.append([q[1], q[3], q[2]])
	var N := []; var par := {}
	for t in T:
		var n: Vector3 = (V[t[1]] - V[t[0]]).cross(V[t[2]] - V[t[0]]); N.append(n)
		for k in t: var c := V[k]; if not par.has(c): par[c] = []; par[c].append(n)
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in T.size():
		var n: Vector3 = N[i]; if n.length() < 1.0: continue
		var u := n.normalized()
		for k in T[i]:
			var a := Vector3.ZERO
			for m in par[V[k]]: if m.length() > 1.0 and absf(m.normalized().dot(u)) > 0.78: a += m * signf(m.dot(u))
			s.set_normal(a.normalized() if a.length() > 0.0 else u); s.set_uv2(Vector2((V[k].x - x0) / maxf(L.x - x0, 1.0), 0)); s.add_vertex(V[k])
	var m := s.commit(); modeles[d.decode_u32(p)] = m
	if DU_JEU.has(d.decode_u32(p)): m.set_meta("mot", DU_JEU[d.decode_u32(p)])

func recevoir(d: PackedByteArray, p: int, n: int) -> void:
	for k in noeuds: noeuds[k][3] = false
	for o in range(p, p + n, 40):
		var k := d.decode_u32(o); var m: Mesh = modeles.get(d.decode_u32(o + 4))
		if m == null: continue
		var c := []
		for i in 9: c.append(d.decode_s16(o + 8 + 2 * i) / 4096.0)

		var B := Basis(Vector3(c[0], -c[3] / 1.1765, -c[6]), Vector3(c[1], -c[4] / 1.1765, -c[7]), Vector3(c[2], -c[5] / 1.1765, -c[8])).orthonormalized()
		var P := Vector3(d.decode_s32(o + 28), -d.decode_s32(o + 32) / 1.1765, -d.decode_s32(o + 36)) / 220.0
		if P.z > -0.05: continue
		if not noeuds.has(k) or noeuds[k][4] != m:
			if noeuds.has(k): noeuds[k][0].queue_free()
			var x := MeshInstance3D.new(); x.mesh = m; x.material_override = matiere(Color(0.95, 0.96, 1.0)); x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.custom_aabb = AABB(Vector3(-10000.0, -10000.0, -10000.0), Vector3(20000.0, 20000.0, 20000.0)); add_child(x)
			if m.has_meta("mot"):
				var b := m.get_aabb(); var r := relief(m.get_meta("mot")); var br := r.get_aabb(); var e := b.size.z / br.size.y; var y := MeshInstance3D.new(); y.mesh = r; y.material_override = x.material_override; y.custom_aabb = x.custom_aabb; y.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.mesh = null; x.add_child(y)
				y.transform = Transform3D(Basis(Vector3(minf(e, b.size.x / br.size.x), 0, 0), Vector3(0, 0, e), Vector3(0, -e, 0)), b.get_center())
			noeuds[k] = [x, [B, P], [B, P], true, m]
		else: noeuds[k][1] = noeuds[k][2]; noeuds[k][2] = [B, P]; noeuds[k][3] = true
	for k in noeuds.keys(): if not noeuds[k][3]: noeuds[k][0].queue_free(); noeuds.erase(k)

func vider() -> void:
	for k in noeuds: noeuds[k][0].queue_free()
	for q in figures: q[0].queue_free()
	noeuds.clear(); figures.clear()

func figure(quarts: int, gagnes: int) -> void:
	var t := "180!" if quarts == 2 else "270!" if quarts == 3 else ""
	for q in figures: q[2] = minf(q[2], q[1] + 0.15)
	if t != "": mot(t, 0.62, Vector3(0, 0.3, 0), Color(1.0, 0.98, 0.94), 1.9, true)
	mot("+%d" % gagnes, 0.34 if t != "" or quarts == 4 else 0.42, Vector3(0, -0.17 if t != "" else 0.1, 0), Color(1.0, 0.66, 0.16), 1.9, false)

func mot(t: String, taille: float, ou: Vector3, teinte: Color, duree: float, tourne: bool) -> void:
	var x := MeshInstance3D.new(); x.mesh = relief(t); x.material_override = matiere(teinte); x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.set_meta("ou", ou); x.set_meta("tourne", tourne); x.set_meta("taille", taille); x.custom_aabb = AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18)); add_child(x); x.visible = false
	figures.append([x, 0.0, duree])

func image(f: float, dt: float) -> void:
	for k in noeuds:
		var a: Array = noeuds[k][1]; var b: Array = noeuds[k][2]; var P: Vector3 = a[1].lerp(b[1], f); var e := RECUL / maxf(-P.z, 0.01)
		var x: MeshInstance3D = noeuds[k][0]; x.transform = Transform3D((a[0] as Basis).slerp(b[0], f).scaled(Vector3.ONE * e / 220.0), P * e)
	for q in figures.duplicate():
		var x: MeshInstance3D = q[0]; q[1] += dt; var t: float = q[1]
		if t >= q[2]: x.queue_free(); figures.erase(q); continue
		var e := 1.0 - pow(1.0 - clampf(t / 0.32, 0, 1), 3.0); var s := clampf((q[2] - t) / 0.28, 0, 1)
		var ou: Vector3 = x.get_meta("ou"); x.visible = true
		x.transform = Transform3D((Basis(Vector3.UP, (1.0 - e) * TAU * 0.5) if x.get_meta("tourne") else Basis.IDENTITY).scaled(Vector3.ONE * (x.get_meta("taille") * 0.62 * lerpf(2.6, 1.0, e) * (0.6 + 0.4 * s))), ou + Vector3(0, (1.0 - s) * 0.5, -RECUL * 1.55))
		x.rotation.z = 0.05; (x.material_override as ShaderMaterial).set_shader_parameter("vie", minf(1.0, s * 1.6))
