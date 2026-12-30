class_name Menu4K extends Control
const P := [
	[1408, 0, 64, 64, "c_speedway"], [1472, 0, 64, 64, "c_crossover"], [1408, 64, 64, 64, "c_ocean"], [1472, 64, 64, 64, "c_cactus"], [1408, 128, 64, 64, "c_city"], [1472, 128, 64, 64, "c_bowl"], [1408, 192, 64, 64, "c_monastere"], [1472, 192, 54, 22, "exit"], [1472, 214, 54, 22, "save"],
	[1536, 0, 64, 32, "m_dd"], [1600, 0, 64, 32, "m_stock"], [1536, 32, 64, 32, "m_wreckin"], [1600, 32, 64, 32, "m_chrono"], [1536, 64, 64, 32, "m_libre"], [1600, 64, 64, 32, "m_championnat"], [1536, 96, 64, 32, "m_multi"], [1600, 96, 64, 32, "m_ko"], [1536, 128, 64, 32, "m_duel"], [1600, 128, 64, 32, "m_paires"], [1536, 160, 64, 32, "m_vide"], [1600, 160, 64, 32, "m_tag"], [1536, 192, 64, 32, "m_chasse"], [1600, 192, 64, 32, "m_total"],
	[1664, 0, 64, 64, "rookie"], [1728, 0, 64, 64, "medium"], [1664, 64, 64, 64, "pro"], [1728, 64, 64, 32, "go"], [1984, 0, 64, 64, "carte"], [640, 0, 112, 22, "erreur"], [640, 22, 54, 22, "ok"], [768, 0, 256, 22, "lien1"], [768, 22, 256, 22, "lien2"], [960, 44, 64, 22, "options"], [1312, 0, 64, 22, "replay"],
	[1152, 0, 64, 64, "dos"], [1216, 0, 64, 64, "?64"], [1152, 64, 64, 32, "?32"], [1152, 96, 64, 32, "?32"], [1216, 64, 16, 64, "bord"], [1232, 64, 16, 64, "bord"],
	[640, 164, 180, 22, "t_audio"], [640, 186, 180, 22, "t_centre"], [640, 208, 180, 22, "t_musique"], [640, 230, 180, 22, "t_effets"], [820, 186, 180, 22, "t_test"], [820, 208, 180, 22, "t_tours"],
	[1024, 361, 180, 22, "t_dd"], [1024, 383, 180, 22, "t_multi"], [1024, 405, 180, 22, "t_champ"], [1024, 427, 180, 22, "t_chrono"], [1024, 449, 180, 22, "t_libre"], [1024, 471, 180, 22, "t_wreckin"], [1204, 361, 180, 22, "t_stock"], [1204, 383, 180, 22, "t_joueurs"], [1204, 405, 180, 22, "t_duel"], [1204, 427, 180, 22, "t_paires"], [1204, 449, 180, 22, "t_equipes"], [1204, 471, 180, 22, "t_autres"],
	[1408, 384, 180, 22, "qqq"], [1408, 406, 180, 22, "t_chasse"], [1408, 428, 180, 22, "t_tag"], [1408, 450, 180, 22, "t_total"], [1664, 412, 180, 22, "t_pilotes"], [1664, 434, 180, 22, "t_manette"], [1664, 376, 165, 34, "tours"],
	[896, 298, 128, 25, "titre_speedway"], [896, 323, 128, 25, "titre_crossover"], [896, 348, 128, 25, "titre_ocean"], [896, 373, 128, 25, "titre_cactus"], [896, 398, 128, 25, "titre_city"], [896, 423, 128, 25, "titre_bowl"], [896, 448, 128, 25, "titre_monastere"],
	[1664, 128, 160, 120, "@speedway"], [1824, 128, 160, 120, "@crossover"], [1624, 256, 160, 120, "@ocean"], [1152, 128, 160, 120, "@city"], [640, 44, 160, 120, "@cactus"]]
const LOGO := [[1792, 0, 192, 64, 0.0, 0.6], [1792, 64, 128, 64, 0.6, 1.0]]
const FLECHES := {80: "gauche", 112: "droite", 144: "bas"}
var mem: Memoire
var cases := {}
var images := {}
var liste: Array = []
var decor := "fond"
var etire := true

func _init(m: Memoire) -> void:
	mem = m; set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; visible = false
	for q in P:
		for x in range(q[0] >> 3, ((q[0] + q[2] - 1) >> 3) + 1):
			for y in range(q[1] >> 3, ((q[1] + q[3] - 1) >> 3) + 1): var c := Vector2i(x, y); if not cases.has(c): cases[c] = []; cases[c].append(q); if not cases[c].has(q): cases[c].append(q)
	for i in 20: cases["n%d" % (i + 1)] = true

static func photo(l: String) -> String: return Circuit.dossier() + "vue_%s.webp" % l
static func complet() -> bool: return FileAccess.file_exists("res://data/menu/fond.bin")
func tex(n: String) -> Texture2D:
	if images.has(n): return images[n]
	if n[0] == "@":
		var g := photo(n.substr(1)); if not FileAccess.file_exists(g): return null
		var k := Image.new(); if k.load_webp_from_buffer(FileAccess.get_file_as_bytes(g)) != OK: return null
		k.generate_mipmaps(); images[n] = ImageTexture.create_from_image(k); return images[n]
	var f := "res://data/menu/%s.bin" % n; var t: Texture2D = null
	if FileAccess.file_exists(f): var i := Image.new(); if i.load_webp_from_buffer(FileAccess.get_file_as_bytes(f)) == OK: i.generate_mipmaps(); t = ImageTexture.create_from_image(i)
	images[n] = t; return t

func pareil(a: Vector2i, b: Vector2i, h: int) -> bool:
	for l in [4, h >> 1, h - 6]: if mem.v.slice((a.y + l) * 2048 + a.x + 8, (a.y + l) * 2048 + a.x + 56) != mem.v.slice((b.y + l) * 2048 + b.x + 8, (b.y + l) * 2048 + b.x + 56): return false
	return true
func copie(q: Array) -> String:
	var h: int = q[3]
	for r in P: if r[2] == 64 and r[3] == h and r[0] >= 1408 and r[0] < 1664 and pareil(Vector2i(q[0], q[1]), Vector2i(r[0], r[1]), h): return r[4]
	return "dos" if h == 64 else "m_vide"

func trouver(tp: int, cl: int, u0: int, v0: int, u1: int, v1: int) -> Array:
	var prof := (tp >> 7) & 3; var X := (tp & 15) * 128; var Y := ((tp >> 4) & 1) * 256
	if prof == 0 and (tp & 31) == 28 and v1 <= 27 and FLECHES.has(u0): return [FLECHES[u0], u0, v0, 32, 26]
	if prof == 0 and (tp & 31) == 30 and cl == 29245 and v0 >= 16 and v1 <= 97: return ["police", 0, 0, 256, 96]
	if prof != 1: return []
	var cx := X + (u0 + u1) * 0.5; var cy := Y + (v0 + v1) * 0.5
	for q in LOGO: if cx > q[0] and cx < q[0] + q[2] and cy > q[1] and cy < q[1] + q[3] and Y == 0: return ["logo", q[0] - X - q[4] * 320.0, q[1] - Y, 320, 64]
	if X + u0 >= 1920 and Y == 256 and cy < 410: var n := int(cx - 1920) / 40 + 3 * (int(cy - 256) / 22) + 1; if n <= 20 and u1 - u0 <= 40: return ["n%d" % n, (n - 1) % 3 * 40 + 1920 - X, (n - 1) / 3 * 22, 40, 22]
	for q in cases.get(Vector2i(int(cx) >> 3, int(cy) >> 3), []):
		if cx < q[0] or cx > q[0] + q[2] or cy < q[1] or cy > q[1] + q[3] or u1 - u0 > q[2] + 2 or v1 - v0 > q[3] + 2: continue
		var n: String = q[4]; if n[0] == "?" and n != "?": n = copie(q)
		return [n, q[0] - X, q[1] - Y, q[2], q[3]]
	return []

func hud(tp: int, cl: int, r: Rect2i, rang: int) -> Array:
	var x := r.position.x; var y := r.position.y; var T := Rect2(0, 0, 1, 1); var n := ""
	if (tp & 415) == 14 and cl == 30269:
		if y == 124 and r.size.x == 80: n = "h_points"
		elif y == 134 and r.size.x == 56: n = "h_tour"
		elif y == 144 and r.size.x == 32 and rang > 0: n = "h%d" % (rang / 10 if x == 0 else rang % 10)
		elif x == 144 and r.size.x == 16 and r.size.y == 16 and y <= 160: n = "h_barre" if y == 0 else "h%d" % (y / 16 - 1)
	elif (tp & 415) == 15 and x == 64 and r.size == Vector2i(48, 32): n = {128: "r1", 160: "r2", 192: "r3", 224: "r4"}.get(y, "")
	elif (tp & 415) == 142 and y == 174 and r.size == Vector2i(32, 64) and tex("h_degats"): return [tex("h_degats"), T, true]
	elif (tp & 415) == 30 and cl == 29245 and y >= 16 and r.end.y <= 97: return [tex("police"), Rect2(x / 256.0, y / 96.0, r.size.x / 256.0, r.size.y / 96.0)]
	return [tex(n), T] if n != "" and tex(n) else []

const ZONES := [[44, 7.5, 3.5, 1.2], [33, 24.5, 3.5, 1.94], [99, 5.0, 14.0, 0.0], [121, 27.0, 14.0, PI], [77, 5.0, 36.0, 0.0], [88, 27.0, 36.0, PI], [110, 5.0, 52.0, 0.0], [132, 27.0, 52.0, PI], [66, 7.5, 60.0, -1.2], [55, 24.5, 60.0, -1.94]]
func fleches(cl: int, P: PackedVector2Array, bloc: Array) -> void:
	var t := tex("h_fleche"); var b := (((cl >> 6) & 511) * 1024 + (cl & 63) * 16) * 2; var u := (P[2] - P[0]) / Vector2(32, 64)
	for z in ZONES:
		var m := 0; var q := Color.WHITE
		for i in 11: var c := mem.v.decode_u16(b + 2 * (z[0] + i)); var R := c & 31; var G := (c >> 5) & 31; var B := (c >> 10) & 31; var k := maxi(R, maxi(G, B)) * 4 + absi(R - B) + absi(G - B); if k > m: m = k; q = Color(minf(1, R / 26.0), minf(1, G / 26.0), minf(1, B / 26.0))
		var Q := PackedVector2Array(); for a in [Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4)]: Q.append(P[0] + (Vector2(z[1], z[2]) + a.rotated(z[3])) * u)
		bloc.append([[t, t], Q, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), q, false, true])

func recevoir(d: PackedByteArray, p: int, n: int) -> void:
	sans = 0
	if fige: return
	decor = "fond"; liste.clear(); connus = 0; vus = vus_la; vus_la = {}
	for o in range(p, p + n, 32):
		var c := d.decode_u32(o); var op := c >> 24; var pts := PackedVector2Array(); var uv := PackedVector2Array(); var t: Texture2D = null
		if op < 32 or op >= 128 or (op >= 64 and op < 96): continue
		for i in [0, 1, 3, 2]: pts.append(Vector2(d.decode_s16(o + 8 + 4 * i), d.decode_s16(o + 10 + 4 * i)))
		var e := 128.0 if op & 4 else 255.0; var q := Color((c & 255) / e, ((c >> 8) & 255) / e, ((c >> 16) & 255) / e); var sombre := (c & 16777215) == 0; var nous := false
		if op & 5 == 5: q = Color.WHITE; sombre = false
		if op & 4:
			var tp := d.decode_u16(o + 4); var cl := d.decode_u16(o + 6); var U := []; var u0 := 255; var v0 := 255; var u1 := 0; var v1 := 0
			if d.decode_u16(o + 30) == 65535: u0 = d[o + 24]; v0 = d[o + 25]; u1 = u0 + d.decode_u16(o + 26); v1 = v0 + d.decode_u16(o + 28); U = [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
			else: for i in [0, 1, 3, 2]: var a := Vector2(d[o + 24 + 2 * i], d[o + 25 + 2 * i]); U.append(a); u0 = mini(u0, int(a.x)); v0 = mini(v0, int(a.y)); u1 = maxi(u1, int(a.x)); v1 = maxi(v1, int(a.y))
			milieu = (pts[0].x + pts[1].x + pts[2].x + pts[3].x) / 4.0; var r := trouver(tp, cl, u0, v0, u1, v1)
			if r.size() and milieu > 20.0 and milieu < 300.0: vus_la[r[0]] = true
			if r.size(): t = tex(r[0]); if t: nous = true; for a in U: uv.append(Vector2((a.x - r[1]) / r[3], (a.y - r[2]) / r[4]))
			if t == null:
				var z := Rect2i(u0, v0, maxi(u1 - u0, 1), maxi(v1 - v0, 1)); uv.clear()
				if z.size.x > 256 or z.size.y > 256: continue
				t = mem.textures(tp & 415, cl, z, false, not (op & 2))[0]
				for a in U: uv.append((a - Vector2(z.position)) / Vector2(z.size))
		if op & 2 and (t == null or (nous and sombre)): q.a = 0.5
		if nous: connus += 1
		liste.append([t, pts, uv, q, (op & 4) == 0 and sombre])
	queue_redraw()


const FOND := [4094101263, 421571342]; const FIXES := {3544160138: "charge", 695181088: "boucle", 3306368193: "charge"}
var _vu := -1; var _fixe := ""
func ligne(x: int, y: int) -> int: return hash(mem.v.slice(y * 2048 + x * 2, y * 2048 + x * 2 + 640))
var fige := false
func fixe(x: int, y: int, l: int, h: int) -> bool:
	fige = _fixe_(x, y, l, h); return fige
func _fixe_(x: int, y: int, l: int, h: int) -> bool:
	if l != 320 or h != 256 or x > 704 or y > 256: return false
	if _vu != mem.version:
		_vu = mem.version; _fixe = ""
		if ligne(x, y + 4) == FOND[0] and ligne(x, y + 250) == FOND[1]: _fixe = FIXES.get(ligne(x, y + 120), "")
	if _fixe == "" or tex(_fixe) == null: return false
	if decor != _fixe or liste.size(): decor = _fixe; liste.clear(); queue_redraw()
	return true
var _ombre: Texture2D
func ombre() -> Texture2D:
	if _ombre == null: var i := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8); for y in 64: for x in 64: var a := Vector2(minf(x, 63 - x), minf(y, 63 - y)) / 9.0; i.set_pixel(x, y, Color(0, 0, 0, smoothstep(0, 1, a.x) * smoothstep(0, 1, a.y))); _ombre = ImageTexture.create_from_image(i)
	return _ombre
var vus := {}; var vus_la := {}
var milieu := 0.0
var connus := 0
var sans := 0
func frais() -> bool: return connus > 0 and sans < 18

func _draw() -> void:
	var t := size; var l := t.x if etire else minf(t.x, t.y * 4.0 / 3.0); var E := Vector2(l / 320.0, t.y / 256.0); var O := Vector2((t.x - l) / 2.0, 0); var f := tex(decor)
	if f: draw_texture_rect(f, Rect2(O, Vector2(l, t.y)), false)
	for b in liste:
		var Q := PackedVector2Array(); for a in b[1]: Q.append(a * E + O)
		if b[4]: var r := Rect2(Q[0], Q[2] - Q[0]).abs().grow(E.y * 1.2); draw_texture_rect(ombre(), r, false, Color(1, 1, 1, 0.62)); continue
		if b[0]: draw_primitive(Q, PackedColorArray([b[3]]), b[2], b[0])
		else: draw_primitive(Q, PackedColorArray([b[3]]), PackedVector2Array())
