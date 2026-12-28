class_name Affichage extends CanvasLayer
# Par-dessus la course : l'affichage d'origine (tours, points, degats, fleches). Hors course : le jeu, plein ecran.
var mem: Memoire
var fond := ColorRect.new()           # bandes noires en 4:3
var menu := ColorRect.new()
var hud := Control.new()
var plus := Control.new()            # pieces qui eclairent
var bloc: Array = []                 # [texture, 4 points, 4 uv, couleur, eclaire, rectangle]
var cache := {}
var etire := true                    # F10 : tout l'ecran / proportions 4:3
var brut := false                    # T : pixels d'origine
var fin_m := ShaderMaterial.new()    # image affinee x4
var brut_m := ShaderMaterial.new()
var passes: Array = []               # [vue, matiere, echelle]
var zone := Rect2i()
var vue := -1
var apparition := 1.0
var tour := 0; var tours := 0; var points := -1      # lus dans l'affichage du jeu

func _init(m: Memoire) -> void:
	mem = m; layer = 5
	brut_m.shader = load("res://ecran.gdshader"); brut_m.set_shader_parameter("mem", mem.tex)
	fin_m.shader = load("res://ecran_hd.gdshader"); menu.material = fin_m
	var avant: Texture2D = mem.tex      # chaque passe lit la precedente ; elles sont dessinees dans cet ordre
	for q in [["hd_net", 1], ["hd_net", 1], ["hd_1", 2], ["hd_2", 2], ["hd_3", 2], ["hd_1", 4], ["hd_2", 4], ["hd_3", 4]]:
		var v := SubViewport.new(); v.disable_3d = true; v.render_target_update_mode = SubViewport.UPDATE_DISABLED; v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER; v.size = Vector2i(320, 256) * q[1]
		var c := ColorRect.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); var s := ShaderMaterial.new(); s.shader = load("res://%s.gdshader" % q[0]); c.material = s; v.add_child(c); add_child(v)
		s.set_shader_parameter("mem" if q[0] == "hd_net" else "src", avant)
		if q[0] == "hd_net": s.set_shader_parameter("premiere", passes.is_empty())
		passes.append([v, s, q[1], q[0]]); avant = v.get_texture()
	fin_m.set_shader_parameter("img", avant)
	fond.color = Color.BLACK; fond.set_anchors_preset(Control.PRESET_FULL_RECT); fond.visible = false; add_child(fond)
	add_child(menu); add_child(hud); add_child(plus)
	var a := CanvasItemMaterial.new(); a.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; plus.material = a
	for c in [hud, plus]: c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud.draw.connect(dessiner.bind(hud, false)); plus.draw.connect(dessiner.bind(plus, true)); menu.visible = false

func image(x: int, y: int, l: int, h: int, vraie: bool, noir: bool) -> void:
	var t := get_viewport().get_visible_rect().size; var z := Rect2i(x, y, maxi(l, 16), maxi(h, 16)); get_viewport().disable_3d = true
	if vue != mem.version or z != zone:      # l'image a change : on refait la chaine, sinon rien
		mem.afficher(); vue = mem.version
		for q in passes:
			var s: ShaderMaterial = q[1]
			if z.size != zone.size: q[0].size = z.size * q[2]
			if q[3] == "hd_net": s.set_shader_parameter("zone", Vector4(z.position.x, z.position.y, z.size.x, z.size.y)); s.set_shader_parameter("vraie", vraie)
			else: s.set_shader_parameter("taille", Vector2(z.size * (q[2] if q[3] != "hd_1" else q[2] / 2)))
			if not brut: q[0].render_target_update_mode = SubViewport.UPDATE_ONCE
		zone = z; brut_m.set_shader_parameter("zone", Vector4(x, y, z.size.x, z.size.y)); brut_m.set_shader_parameter("vraie", vraie)
	menu.material = brut_m if brut else fin_m
	var w := t.x if etire else minf(t.x, t.y * 4.0 / 3.0)
	menu.size = Vector2(w, t.y); menu.position = Vector2((t.x - w) / 2.0, 0); menu.color = Color.BLACK; menu.visible = not noir; fond.visible = true
	hud.visible = false; plus.visible = false

func course(d: PackedByteArray, p: int, n: int) -> void:
	if menu.visible or fond.visible: menu.visible = false; fond.visible = false
	get_viewport().disable_3d = false; hud.visible = true; plus.visible = true; vue = -1
	bloc.clear(); var ch := {}
	for o in range(p, p + n, 32):
		var c := d.decode_u32(o); var tp := d.decode_u16(o + 4); var cl := d.decode_u16(o + 6); var op := c >> 24
		if cl == 0x763D and d.decode_u16(o + 30) == 0xFFFF and d[o + 24] == 144 and d.decode_s16(o + 10) == 14 and d[o + 25] >= 16: ch[d.decode_s16(o + 8)] = (d[o + 25] - 16) / 16      # chiffres du haut
		if cl == 0x73BF or cl == 0x757F: continue                              # le ciel
		if (op & 4) and ((tp >> 7) & 3) >= 2: continue                         # copies d'image du jeu
		var P := PackedVector2Array(); var U := PackedVector2Array(); var tex: Array = []; var droit := false
		for i in [0, 1, 3, 2]: P.append(Vector2(d.decode_s16(o + 8 + 4 * i), d.decode_s16(o + 10 + 4 * i)))
		if op & 4:
			var r: Rect2i
			if d.decode_u16(o + 30) == 0xFFFF: droit = true; r = Rect2i(d[o + 24], d[o + 25], d.decode_u16(o + 26), d.decode_u16(o + 28)); U = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			else:
				r = Rect2i(d[o + 24], d[o + 25], 1, 1)
				for i in 4: r = r.merge(Rect2i(d[o + 24 + 2 * i], d[o + 25 + 2 * i], 1, 1))
				for i in [0, 1, 3, 2]: U.append(Vector2(d[o + 24 + 2 * i] - r.position.x, d[o + 25 + 2 * i] - r.position.y) / Vector2(maxi(r.size.x - 1, 1), maxi(r.size.y - 1, 1)))
			if r.size.x < 1 or r.size.y < 1 or r.size.x > 256 or r.size.y > 256: continue
			var k := [tp & 0x19F, cl, r, op & 2]; var a := mem.age(tp, cl, r)
			if not cache.has(k) or cache[k][1] != a: cache[k] = [mem.textures(tp & 0x19F, cl, r, false, not (op & 2)), a]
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
		var dx := marge                              # compteurs contre les bords de l'ecran, fleches sur les voitures
		if b[5] and not (y0 > 32 and y0 < 165): dx = 0.0 if x1 < 125.0 else (2.0 * marge if x0 > 180.0 else marge)
		var P := PackedVector2Array()
		for p in b[1]: P.append(Vector2(p.x * ex + dx, p.y * e))
		var tx: Texture2D = null
		if b[0].size(): tx = b[0][1 if brut else 0]
		c.draw_polygon(P, PackedColorArray([b[3]]), b[2], tx)

# --- preparation d'un circuit, premiere visite ---
var att := Label.new(); var att_fond := ColorRect.new()
func attente(l: String, f: float) -> void:
	if att_fond.get_parent() == null:
		add_child(att_fond); att_fond.color = Color(0.03, 0.03, 0.04); att_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); att_fond.add_child(att); att.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		att.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; att.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	att.add_theme_font_size_override("font_size", int(get_viewport().get_visible_rect().size.y / 26.0))
	att_fond.visible = l != ""; att.text = Langue.t("prepare") % [l.to_upper() if l != "" else "", int(f * 100.0)]
