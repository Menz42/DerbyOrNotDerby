class_name Carrosserie extends Node3D
const MINI := Vector3(-1.05, -2.55, -1.3); const MAXI := Vector3(1.05, 2.65, 0.05)
const NX := 10; const NY := 22; const NZ := 7
const PANS := ["capot", "malle", "porteD", "porteG", "av", "ar"]
static var formes := {}
static var plis: ImageTexture3D
static var suit: Array = []
static var noeuds := PackedVector3Array()
var mat := ShaderMaterial.new()
var pans: Array[MeshInstance3D] = []
var corps: MeshInstance3D
var jeu := PackedVector3Array()
var marques := PackedVector3Array()
var poids := PackedFloat32Array()
var _vu := PackedVector3Array()
var champ: ImageTexture3D

static func ouvrir(n: String) -> PackedByteArray:
	var b := FileAccess.get_file_as_bytes("res://data/" + n + ".bin"); return b.slice(4).decompress(b.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)
static func preparer() -> void:
	if formes.size(): return
	var b := ouvrir("auto"); var nh := b.decode_u32(0); var e: Dictionary = JSON.parse_string(b.slice(4, 4 + nh).get_string_from_utf8()); var d := b.slice(4 + nh)
	for k in e:
		var n := int(e[k][0]); var m := int(e[k][1]); var o := int(e[k][2]); var f := d.slice(o, o + n * 28).to_float32_array(); var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array()
		for i in n: P.append(Vector3(f[3 * i], f[3 * i + 1], f[3 * i + 2])); N.append(Vector3(f[3 * (n + i)], f[3 * (n + i) + 1], f[3 * (n + i) + 2])); U.append(Vector2(f[6 * n + i], 0))
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = P; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_INDEX] = d.slice(o + n * 28, o + n * 28 + m * 4).to_int32_array()
		var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, A); im.generate_lods(50.0, 25.0, []); formes[k] = im.get_mesh()
	var q := ouvrir("froisse"); var l: Array[Image] = []; var g := 48 * 48 * 4
	for z in 48: l.append(Image.create_from_data(48, 48, false, Image.FORMAT_RGBA8, q.slice(z * g, (z + 1) * g)))
	plis = ImageTexture3D.new(); plis.create(Image.FORMAT_RGBA8, 48, 48, 48, false, l)
static func relier(neutre: PackedVector3Array) -> void:
	if suit.size(): return
	for i in neutre.size(): suit.append([PackedInt32Array(), PackedFloat32Array()])
	for z in NZ: for y in NY: for x in NX: noeuds.append(MINI + (MAXI - MINI) * Vector3(x / float(NX - 1), y / float(NY - 1), z / float(NZ - 1)))
	for n in noeuds.size():
		var v := []; var s := 0.0
		for i in range(32, neutre.size() - 1): if i < 76 or (i > 83 and i < 94): v.append([Voiture.pt(neutre[i]).distance_squared_to(noeuds[n]) + 0.004, i])
		v.sort_custom(func(a, b): return a[0] < b[0]); v = v.slice(0, 4)
		for q in v: s += 1.0 / (q[0] * q[0])
		for q in v: suit[q[1]][0].append(n); suit[q[1]][1].append(1.0 / (q[0] * q[0]) / s)

func _init() -> void:
	preparer(); mat.shader = load("res://auto.gdshader"); mat.set_shader_parameter("plis", plis); corps = morceau("corps"); var d := morceau("dedans"); d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; d.visibility_range_end = 60.0
	for n in PANS: pans.append(morceau(n))
	neuf()
func morceau(n: String) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.name = n; m.mesh = formes[n]; m.material_override = mat; m.layers = 2; m.extra_cull_margin = 0.5; m.lod_bias = 0.6; add_child(m); return m
func neuf() -> void:
	var n := NX * NY * NZ; jeu.resize(n); jeu.fill(Vector3.ZERO); marques.resize(n); marques.fill(Vector3.ZERO); poids.resize(n); poids.fill(0.0); _vu.clear(); envoyer()
	for p in pans: p.visible = true; p.transform = Transform3D.IDENTITY

func deformer(som: PackedVector3Array, neutre: PackedVector3Array) -> void:
	relier(neutre); if _vu.size() != som.size(): _vu.resize(som.size()); _vu.fill(Vector3.ZERO); jeu.fill(Vector3.ZERO)
	var change := false
	for i in range(32, som.size()):
		var d := Voiture.pt(som[i] - neutre[i]); var e := d - _vu[i]
		if e.length_squared() < 4.0e-06: continue
		_vu[i] = d; change = true; var a: PackedInt32Array = suit[i][0]; var w: PackedFloat32Array = suit[i][1]
		for k in a.size(): jeu[a[k]] += e * w[k]
	if change: envoyer()
func marquer(ou: Vector3, vers: Vector3, creux: float, ray: float) -> void:
	var a := ((ou - Vector3.ONE * ray - MINI) / (MAXI - MINI) * Vector3(NX - 1, NY - 1, NZ - 1)).ceil().clamp(Vector3.ZERO, Vector3(NX - 1, NY - 1, NZ - 1)); var b := ((ou + Vector3.ONE * ray - MINI) / (MAXI - MINI) * Vector3(NX - 1, NY - 1, NZ - 1)).floor().clamp(Vector3.ZERO, Vector3(NX - 1, NY - 1, NZ - 1))
	for z in range(int(a.z), int(b.z) + 1): for y in range(int(a.y), int(b.y) + 1): for x in range(int(a.x), int(b.x) + 1):
		var n := x + NX * (y + NY * z); var d := noeuds[n].distance_to(ou) / ray if noeuds.size() else 1.0
		if d < 1.0: var k := 1.0 - d * d; marques[n] = (marques[n] + vers * creux * k * k * (0.7 + 0.6 * fposmod(sin(n * 12.9898) * 43758.5, 1.0))).limit_length(0.2)
	envoyer()
func envoyer() -> void:
	var l: Array[Image] = []; var d := PackedFloat32Array(); d.resize(NX * NY * 4)
	for z in NZ:
		var o := z * NX * NY
		for i in NX * NY: var p := jeu[o + i] + marques[o + i]; d[4 * i] = p.x; d[4 * i + 1] = p.y; d[4 * i + 2] = p.z; d[4 * i + 3] = p.length()
		var im := Image.create_from_data(NX, NY, false, Image.FORMAT_RGBAF, d.to_byte_array()); im.convert(Image.FORMAT_RGBAH); l.append(im)
	if champ == null: champ = ImageTexture3D.new(); champ.create(Image.FORMAT_RGBAH, NX, NY, NZ, false, l); mat.set_shader_parameter("champ", champ)
	else: champ.update(l)
func detacher(j: int) -> MeshInstance3D:
	var m := morceau(PANS[j]); m.transform = pans[j].transform; pans[j].visible = false; var s: ShaderMaterial = mat.duplicate(); var c := ImageTexture3D.new(); c.create(Image.FORMAT_RGBAH, NX, NY, NZ, false, champ.get_data()); s.set_shader_parameter("champ", c); m.material_override = s; return m

static var _roue := {}
static func roue() -> Dictionary:
	if _roue.size(): return _roue
	preparer(); var p := ShaderMaterial.new(); p.shader = load("res://pneu_derby.gdshader"); var j: ShaderMaterial = p.duplicate(); j.set_shader_parameter("jante", 1.0); _roue = {pneu = formes.pneu, jante = formes.jante, ecrous = formes.ecrous, mpneu = p, mjante = j, mecrous = Roue.mat(Color(0.3, 0.29, 0.28), 0.8, 0.42)}
	return _roue
