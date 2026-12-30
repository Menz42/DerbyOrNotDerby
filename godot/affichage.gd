class_name Affichage extends CanvasLayer
var mem: Memoire
var fond := ColorRect.new()
var menu := ColorRect.new()
var hud := Control.new()
var plus := Control.new()
var bloc: Array = []
var cache := {}
var etire := true
var brut := false
var fin_m := ShaderMaterial.new()
var brut_m := ShaderMaterial.new()
var passes: Array = []
var zone := Rect2i()
var vue := -1
var apparition := 1.0
var neuf: Menu4K
var rang := 0
var original_hud := false
var conseil := Label.new()
var garde := false
var tour := 0; var tours := 0; var points := -1

func _init(m: Memoire) -> void:
	mem = m; layer = 5
	brut_m.shader = load("res://ecran.gdshader"); brut_m.set_shader_parameter("mem", mem.tex)
	fin_m.shader = load("res://ecran_hd.gdshader"); menu.material = fin_m
	var avant: Texture2D = mem.tex
	for q in [["hd_net", 1], ["hd_net", 1], ["hd_1", 2], ["hd_2", 2], ["hd_3", 2], ["hd_1", 4], ["hd_2", 4], ["hd_3", 4], ["hd_choc", 8], ["hd_choc", 8]]:
		var v := SubViewport.new(); v.disable_3d = true; v.render_target_update_mode = SubViewport.UPDATE_DISABLED; v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER; v.size = Vector2i(320, 256) * q[1]
		var c := ColorRect.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); var s := ShaderMaterial.new(); s.shader = load("res://%s.gdshader" % q[0]); c.material = s; v.add_child(c); add_child(v)
		s.set_shader_parameter("mem" if q[0] == "hd_net" else "src", avant)
		if q[0] == "hd_net": s.set_shader_parameter("premiere", passes.is_empty())
		passes.append([v, s, q[1], q[0]]); avant = v.get_texture()
	fin_m.set_shader_parameter("img", avant)
	fond.color = Color.BLACK; fond.set_anchors_preset(Control.PRESET_FULL_RECT); fond.visible = false; add_child(fond)
	add_child(menu); neuf = Menu4K.new(m); add_child(neuf); add_child(hud); add_child(plus)
	var a := CanvasItemMaterial.new(); a.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; plus.material = a
	for c in [hud, plus]: c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(conseil); conseil.visible = false; conseil.add_theme_color_override("font_color", Color(0.85, 0.85, 0.88, 0.75)); conseil.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); conseil.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; neuf.visibility_changed.connect(func(): conseil.visible = neuf.visible)
	hud.draw.connect(dessiner.bind(hud, false)); plus.draw.connect(dessiner.bind(plus, true)); menu.visible = false

func image(x: int, y: int, l: int, h: int, vraie: bool, noir: bool) -> void:
	var t := get_viewport().get_visible_rect().size; var z := Rect2i(x, y, maxi(l, 16), maxi(h, 16)); get_viewport().disable_3d = true
	neuf.etire = etire; neuf.visible = not brut and not noir and Menu4K.complet() and (neuf.fixe(x, y, l, h) or neuf.frais())
	if neuf.visible: conseil.text = Langue.t("reglages_ici"); conseil.add_theme_font_size_override("font_size", int(t.y / 46.0)); conseil.add_theme_constant_override("outline_size", int(t.y / 180.0)); conseil.size = Vector2(t.x * 0.97, t.y / 30.0); conseil.position = Vector2(0, t.y * 0.955)
	if neuf.visible: menu.visible = false; fond.visible = true; hud.visible = false; plus.visible = false; vue = -1; return
	if vue != mem.version or z != zone:
		mem.afficher(); vue = mem.version
		for q in passes:
			var s: ShaderMaterial = q[1]
			if z.size != zone.size: q[0].size = z.size * q[2]
			if q[3] == "hd_net": s.set_shader_parameter("zone", Vector4(z.position.x, z.position.y, z.size.x, z.size.y)); s.set_shader_parameter("vraie", vraie)
			else: s.set_shader_parameter("taille", Vector2(z.size * (q[2] if q[3] in ["hd_2", "hd_3"] else q[2] / 2 if q[3] == "hd_1" else q[2])))
			if not brut: q[0].render_target_update_mode = SubViewport.UPDATE_ONCE
		zone = z; brut_m.set_shader_parameter("zone", Vector4(x, y, z.size.x, z.size.y)); brut_m.set_shader_parameter("vraie", vraie)
	menu.material = brut_m if brut else fin_m
	var w := t.x if etire else minf(t.x, t.y * 4.0 / 3.0)
	menu.size = Vector2(w, t.y); menu.position = Vector2((t.x - w) / 2.0, 0); menu.color = Color.BLACK; menu.visible = not noir; fond.visible = true
	hud.visible = false; plus.visible = false

func course(d: PackedByteArray, p: int, n: int) -> void:
	if garde: get_viewport().disable_3d = false; return
	if menu.visible or fond.visible: menu.visible = false; fond.visible = false; neuf.visible = false
	get_viewport().disable_3d = false; hud.visible = true; plus.visible = true; vue = -1
	bloc.clear(); var ch := {}
	for o in range(p, p + n, 32):
		var c := d.decode_u32(o); var tp := d.decode_u16(o + 4); var cl := d.decode_u16(o + 6); var op := c >> 24
		if cl == 30269 and d.decode_u16(o + 30) == 65535 and d[o + 24] == 144 and d.decode_s16(o + 10) == 14 and d[o + 25] >= 16: ch[d.decode_s16(o + 8)] = (d[o + 25] - 16) / 16
		if cl == 29631 or cl == 30079: continue
		if (op & 4) and ((tp >> 7) & 3) >= 2: continue
		var P := PackedVector2Array(); var U := PackedVector2Array(); var tex: Array = []; var droit := false
		for i in [0, 1, 3, 2]: P.append(Vector2(d.decode_s16(o + 8 + 4 * i), d.decode_s16(o + 10 + 4 * i)))
		if op & 4:
			var r: Rect2i
			if d.decode_u16(o + 30) == 65535: droit = true; r = Rect2i(d[o + 24], d[o + 25], d.decode_u16(o + 26), d.decode_u16(o + 28)); U = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			else:
				r = Rect2i(d[o + 24], d[o + 25], 1, 1)
				for i in 4: r = r.merge(Rect2i(d[o + 24 + 2 * i], d[o + 25 + 2 * i], 1, 1))
				for i in [0, 1, 3, 2]: U.append(Vector2(d[o + 24 + 2 * i] - r.position.x, d[o + 25 + 2 * i] - r.position.y) / Vector2(maxi(r.size.x - 1, 1), maxi(r.size.y - 1, 1)))
			if r.size.x < 1 or r.size.y < 1 or r.size.x > 256 or r.size.y > 256: continue
			var k := [tp & 415, cl, r, op & 2]; var a := mem.age(tp, cl, r); var h: Array = [] if brut or original_hud else neuf.hud(tp, cl, r if droit else Rect2i(r.position, r.size - Vector2i.ONE), rang)
			if h.size(): bloc.append([[h[0], h[0]], P, PackedVector2Array([h[1].position, Vector2(h[1].end.x, h[1].position.y), h[1].end, Vector2(h[1].position.x, h[1].end.y)]), Color.WHITE, false, droit]); if h.size() > 2: neuf.fleches(cl, P, bloc)
			if h.size(): continue
			if not cache.has(k) or cache[k][1] != a: cache[k] = [mem.textures(tp & 415, cl, r, false, not (op & 2)), a]
			tex = cache[k][0]
		var e := 128.0 if op & 4 else 255.0
		var q := Color.WHITE if (op & 1) and (op & 4) else Color((c & 255) / e, ((c >> 8) & 255) / e, ((c >> 16) & 255) / e)
		var mode := (tp >> 5) & 3
		if (op & 2) and mode == 2: q = Color(0, 0, 0, 0.5)
		if (op & 2) and not (op & 4) and mode == 0: q.a = 0.5
		bloc.append([tex, P, U, q, (op & 2) != 0 and (mode & 1) == 1, droit])
	tour = ch.get(241, 0) * 10 + ch.get(255, 0); tours = ch.get(283, 0) * 10 + ch.get(297, 0) if ch.has(297) else 0; points = ch.get(92, 0) * 10 + ch.get(104, 0) if ch.has(104) else -1
	hud.queue_redraw(); plus.queue_redraw()

func dessiner(c: Control, eclaire: bool) -> void:
	var t := get_viewport().get_visible_rect().size; var e := t.y / 256.0; var ex := t.y * 4.0 / 3.0 / 320.0; var marge := (t.x - ex * 320.0) / 2.0
	for b in bloc:
		if b[4] != eclaire: continue
		var x0 := INF; var x1 := -INF; var y0: float = b[1][0].y
		for p in b[1]: x0 = minf(x0, p.x); x1 = maxf(x1, p.x)
		var dx := marge
		if b[5] and not (y0 > 32 and y0 < 165): dx = 0.0 if x1 < 125.0 else (2.0 * marge if x0 > 180.0 else marge)
		var P := PackedVector2Array()
		for p in b[1]: P.append(Vector2(p.x * ex + dx, p.y * e))
		var tx: Texture2D = null
		if b[0].size(): tx = b[0][1 if brut else 0]
		c.draw_primitive(P, PackedColorArray([b[3]]), b[2], tx)


var sombre := true
var att: Attente
func attente(l: String, f: float) -> void:
	if att == null: att = Attente.new(); att.neuf = neuf; add_child(att); att.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if l != "" and l != att.lieu: att.premiere = not Eclairage.pret(l)
	att.visible = l != ""; att.lieu = l; att.f = f; att.queue_redraw()
	if l != "" and get_viewport(): get_viewport().disable_3d = sombre
class Attente extends Control:
	var neuf: Menu4K; var lieu := ""; var f := 0.0; var police: FontFile
	func _init() -> void: police = FontFile.new(); police.data = FileAccess.get_file_as_bytes("res://data/anton.bin"); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var t := size; var u := t.y / 1080.0; draw_rect(Rect2(Vector2.ZERO, t), Color(0.05, 0.05, 0.06)); var fo := neuf.tex("fond"); if fo: draw_texture_rect(fo, Rect2(Vector2.ZERO, t), false)
		var ti := neuf.tex("titre_" + lieu)
		if ti: var h := 230.0 * u; var w := h * ti.get_width() / ti.get_height(); draw_texture_rect(ti, Rect2((t.x - w) / 2.0, 300.0 * u, w, h), false)
		else: ecrit(lieu.to_upper(), 460.0 * u, int(120 * u), Color.WHITE)
		var L := 1000.0 * u; var r := Rect2((t.x - L) / 2.0, 640.0 * u, L, 46.0 * u)
		draw_rect(r.grow(10.0 * u), Color(0.02, 0.02, 0.02, 0.85)); draw_rect(r.grow(10.0 * u), Color(0.62, 0.62, 0.66), false, 3.0 * u); draw_rect(r, Color(0.1, 0.1, 0.11))
		var b := Rect2(r.position, Vector2(L * clampf(f, 0.0, 1.0), r.size.y)); draw_rect(b, Color(0.93, 0.62, 0.08)); draw_rect(Rect2(b.position, Vector2(b.size.x, b.size.y * 0.42)), Color(1.0, 0.83, 0.35, 0.75))
		ecrit("%d %%" % int(f * 100.0), 760.0 * u, int(50 * u), Color(1.0, 0.86, 0.45)); ecrit(Langue.t("prepare" if premiere else "charge"), 850.0 * u, int(40 * u), Color(0.92, 0.92, 0.94))
	var premiere := true
	func ecrit(s: String, y: float, h: int, c: Color) -> void:
		draw_string_outline(police, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, h, maxi(h / 6, 2), Color(0, 0, 0, 0.85)); draw_string(police, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, h, c)


const PAUSE := [[190, 94], [142, 96], [159, 98], [147, 99], [173, 99], [135, 100], [172, 100], [151, 101], [144, 102], [180, 102], [169, 103], [179, 104], [159, 105], [141, 106], [163, 106], [184, 106]]
var pau: Pause; var _pv := -1; var _pq := -1
func lire_pause(x: int, y: int) -> int:
	if _pv == mem.version: return _pq
	_pv = mem.version; _pq = -1
	for q in PAUSE: if (mem.v.decode_u16(((y + q[1]) * 1024 + x + q[0]) * 2) & 32767) < 31710: return -1
	var n := [0, 0]
	for r in 2: for b in range([115, 131][r], [131, 148][r]): for a in range(125, 195):
		var c := mem.v.decode_u16(((y + b) * 1024 + x + a) * 2)
		if (c & 31) >= 29 and ((c >> 5) & 31) >= 24 and ((c >> 10) & 31) <= 20: n[r] += 1
	_pq = 1 if n[1] > n[0] else 0; return _pq
func pause(q: int) -> void:
	if pau == null:
		if q < 0: return
		pau = Pause.new(); pau.att = Attente.new(); add_child(pau); pau.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pau.visible = q >= 0
	if q < 0: return
	menu.visible = false; fond.visible = false; neuf.visible = false; hud.visible = true; plus.visible = true; get_viewport().disable_3d = false; vue = -1; pau.choix = q; pau.queue_redraw()
class Pause extends Control:
	var choix := 0; var att: Attente
	func _draw() -> void:
		var u := size.y / 1080.0; var p := att.police; draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35)); var r := Rect2(size.x / 2.0 - 330.0 * u, 330.0 * u, 660.0 * u, 420.0 * u)
		draw_rect(r, Color(0.03, 0.03, 0.04, 0.78)); draw_rect(r, Color(0.62, 0.62, 0.66), false, 4.0 * u)
		var L := [[Langue.t("pause"), 455.0, 110, Color.WHITE], [Langue.t("continuer"), 590.0, 76 if choix == 0 else 58, Color(1.0, 0.83, 0.35) if choix == 0 else Color(0.7, 0.55, 0.36)], [Langue.t("reglages_ici"), 742.0, 30, Color(0.75, 0.75, 0.8)], [Langue.t("quitter_course"), 680.0, 76 if choix == 1 else 58, Color(1.0, 0.83, 0.35) if choix == 1 else Color(0.7, 0.55, 0.36)]]
		for q in L: draw_string_outline(p, Vector2(r.position.x, q[1] * u), q[0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(q[2] * u), int(10 * u), Color(0, 0, 0, 0.9)); draw_string(p, Vector2(r.position.x, q[1] * u), q[0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(q[2] * u), q[3])
	func _notification(q: int) -> void: if q == NOTIFICATION_PREDELETE and att: att.free()
