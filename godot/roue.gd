class_name Roue
# Roue en relief : pneu, jante a cinq branches (le dessin d'origine), disque et etrier. Axe = X, exterieur = +X. Rayon 1.
const JR := 0.60       # rayon de la jante
const L := 0.40        # demi-largeur
static var _m := {}

static func tour(prof: Array, n: int, st: SurfaceTool, t0 := 0.0, arc := TAU) -> void:      # profil [x, r] revolu autour de X
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]; var b: Vector2 = prof[i + 1]
		var d := (b - a).normalized(); var nn := Vector2(-d.y, d.x)      # normale du profil
		for k in n:
			var t := [t0 + arc * k / n, t0 + arc * (k + 1) / n]; var P := []; var N := []; var U := []
			for q in [[a, 0], [b, 0], [b, 1], [a, 1]]:
				var c := cos(t[q[1]]); var s := sin(t[q[1]])
				P.append(Vector3(q[0].x, q[0].y * c, q[0].y * s)); N.append(Vector3(nn.x, nn.y * c, nn.y * s)); U.append(Vector2(q[0].y * c, q[0].y * s))
			for j in [0, 2, 1, 0, 3, 2]: st.set_normal(N[j]); st.set_uv(U[j]); st.add_vertex(P[j])

static func bloc(st: SurfaceTool, poly: PackedVector2Array, x0: float, x1: float, rot: float, bis := 0.02) -> void:   # contour (r, t) extrude selon X, arete cassee
	var c := Vector2.ZERO
	for p in poly: c += p
	c /= poly.size(); var F := func(p: Vector2, x: float) -> Vector3: var r := p.rotated(rot); return Vector3(x, r.x, r.y)
	var n := poly.size(); var haut := PackedVector2Array()
	for p in poly: haut.append(p + (c - p).normalized() * bis)
	var quad := func(a: Vector3, b: Vector3, d: Vector3, g: Vector3) -> void:
		var nn := (b - a).cross(d - a).normalized(); var m: Vector3 = (a + b + d + g) / 4.0 - F.call(c, (x0 + x1) / 2.0)
		var o := [a, b, d, a, d, g]
		if nn.dot(m) < 0.0: nn = -nn
		else: o = [a, d, b, a, g, d]
		for v in o: st.set_normal(nn); st.set_uv(Vector2.ZERO); st.add_vertex(v)
	for i in n:
		var j := (i + 1) % n
		quad.call(F.call(poly[i], x0), F.call(poly[j], x0), F.call(poly[j], x1 - bis), F.call(poly[i], x1 - bis))
		quad.call(F.call(poly[i], x1 - bis), F.call(poly[j], x1 - bis), F.call(haut[j], x1), F.call(haut[i], x1))
		for v in [F.call(c, x1), F.call(haut[j], x1), F.call(haut[i], x1)]: st.set_normal(Vector3.RIGHT); st.set_uv(Vector2.ZERO); st.add_vertex(v)
		for v in [F.call(c, x0), F.call(poly[i], x0), F.call(poly[j], x0)]: st.set_normal(Vector3.LEFT); st.set_uv(Vector2.ZERO); st.add_vertex(v)

static func mat(a: Color, metal: float, rug: float, vernis := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = a; m.metallic = metal; m.roughness = rug; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.metallic_specular = 0.5
	if vernis > 0.0: m.clearcoat_enabled = true; m.clearcoat = vernis; m.clearcoat_roughness = 0.1
	return m

static func pieces() -> Dictionary:      # maillages partages par toutes les roues
	if _m.size(): return _m
	var st := SurfaceTool.new(); var N := 44
	# pneu : flanc arrondi, epaule, bande de roulement avec trois rainures
	st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	var p := [Vector2(-L + 0.05, JR), Vector2(-L, 0.70), Vector2(-L - 0.015, 0.80), Vector2(-L + 0.01, 0.90), Vector2(-L + 0.06, 0.965), Vector2(-L + 0.13, 0.99)]
	for x in [-0.14, 0.0, 0.14]: p += [Vector2(x - 0.022, 1.0), Vector2(x - 0.016, 0.965), Vector2(x + 0.016, 0.965), Vector2(x + 0.022, 1.0)]
	p += [Vector2(L - 0.13, 0.99), Vector2(L - 0.06, 0.965), Vector2(L - 0.01, 0.90), Vector2(L + 0.015, 0.80), Vector2(L, 0.70), Vector2(L - 0.05, JR)]
	tour(p, N, st); _m.pneu = st.commit()
	# jante : rebord, creux, fond
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tour([Vector2(L - 0.06, JR + 0.02), Vector2(L - 0.015, JR + 0.01), Vector2(L - 0.015, JR - 0.03), Vector2(L - 0.05, JR - 0.055), Vector2(L - 0.16, JR - 0.075), Vector2(-L + 0.05, JR - 0.06), Vector2(-L + 0.02, JR)], N, st)
	for k in 5:      # branches en etoile, plus larges au moyeu
		bloc(st, PackedVector2Array([Vector2(0.10, -0.115), Vector2(0.30, -0.075), Vector2(JR - 0.05, -0.095), Vector2(JR - 0.05, 0.095), Vector2(0.30, 0.075), Vector2(0.10, 0.115)]), L - 0.24, L - 0.09, TAU * k / 5.0, 0.028)
	tour([Vector2(L - 0.24, 0.21), Vector2(L - 0.10, 0.20), Vector2(L - 0.075, 0.17), Vector2(L - 0.075, 0.09), Vector2(L - 0.03, 0.075), Vector2(L - 0.02, 0.055), Vector2(L - 0.02, 0.0)], 24, st)
	_m.jante = st.commit()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)      # ecrous
	for k in 5:
		var c := Vector2(0.135, 0).rotated(TAU * (k + 0.5) / 5.0); var h := PackedVector2Array()
		for j in 6: h.append(c + Vector2(0.024, 0).rotated(TAU * j / 6.0))
		bloc(st, h, L - 0.09, L - 0.045, 0.0, 0.004)
	tour([Vector2(L - 0.36, 0.20), Vector2(L - 0.33, 0.22), Vector2(L - 0.33, 0.47), Vector2(L - 0.38, 0.47), Vector2(L - 0.38, 0.20)], N, st)      # disque
	_m.disque = st.commit()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	bloc(st, PackedVector2Array([Vector2(0.30, -0.17), Vector2(0.48, -0.20), Vector2(0.52, 0.0), Vector2(0.48, 0.20), Vector2(0.30, 0.17)]), L - 0.44, L - 0.27, 0.6, 0.02); _m.etrier = st.commit()
	_m.mjante = mat(Color(0.62, 0.63, 0.65), 0.85, 0.30, 0.6); _m.mdisque = mat(Color(0.42, 0.40, 0.38), 0.9, 0.38); _m.metrier = mat(Color(0.45, 0.05, 0.03), 0.2, 0.45)
	_m.mglace = mat(Color(0.75, 0.78, 0.82), 1.0, 0.04); _m.mfond = mat(Color(0.012, 0.012, 0.013), 0.0, 1.0); _m.mnoir = mat(Color(0.02, 0.02, 0.022), 0.1, 0.45); _m.mtube = mat(Color(0.35, 0.33, 0.31), 0.95, 0.32)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)      # passage de roue : rayon 1, du flanc (x=0) vers l'interieur (x=-1)
	tour([Vector2(0.0, 1.0), Vector2(-1.0, 1.0), Vector2(-1.0, 0.0)], 24, st, PI, PI); _m.fond = st.commit()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)      # sortie d'echappement : tube creux, le long de -X vers +X
	tour([Vector2(-1.0, 1.0), Vector2(0.0, 1.0), Vector2(0.02, 0.92), Vector2(0.0, 0.84), Vector2(-0.6, 0.84), Vector2(-0.6, 0.0)], 18, st); _m.tube = st.commit()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)      # retroviseur
	bloc(st, PackedVector2Array([Vector2(-0.5, -0.34), Vector2(-0.38, -0.5), Vector2(0.38, -0.5), Vector2(0.5, -0.34), Vector2(0.46, 0.36), Vector2(0.3, 0.5), Vector2(-0.3, 0.5), Vector2(-0.46, 0.36)]), -0.5, 0.5, 0.0, 0.12); _m.retro = st.commit()
	var cy := CylinderMesh.new(); cy.top_radius = 0.034; cy.bottom_radius = 0.034; cy.height = 1.0; cy.radial_segments = 14; cy.rings = 1; _m.barre = cy
	var bo := SphereMesh.new(); bo.radius = 0.036; bo.height = 0.072; bo.radial_segments = 14; bo.rings = 8; _m.boule = bo
	var ep := BoxMesh.new(); ep.size = Vector3(0.05, 0.05, 0.016); _m.epingle = ep
	return _m
