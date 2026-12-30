class_name Options extends CanvasLayer
signal change(quoi: String)
signal ferme
const LIGNES := ["ips", "qualite", "resolution", "voitures", "fumee", "etincelles", "feu", "secousses", "volume", "melange", "speaker", "langue", "mode", "fermer"]
const OR := Color(1.0, 0.58, 0.12)
var ici := 0
var page := Control.new()
var police := FontFile.new()
var axe := 0.0
func _init() -> void:
	layer = 30; visible = false; police.data = FileAccess.get_file_as_bytes("res://data/anton.bin"); add_child(page); page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); page.mouse_filter = Control.MOUSE_FILTER_IGNORE; page.draw.connect(dessiner)
func ouvrir() -> void: ici = 0; visible = true; page.queue_redraw()
func fermer() -> void: visible = false; Reglages.garder(); ferme.emit()
static func valeur(k: String) -> String:
	var v := Reglages.v
	match k:
		"ips": return Langue.t("ips%d" % v.ips)
		"qualite": return Langue.t("auto") if v.qualite == 0 else Langue.t("q%d" % v.qualite)
		"resolution": return Langue.t("auto") if v.lignes == 0 else "4K (2160p)" if v.lignes == 2160 else "%dp" % v.lignes
		"voitures": return Langue.t("v_" + v.voitures)
		"fumee", "etincelles", "feu", "secousses": return Langue.t(k + str(v[k]))
		"volume": return "%d %%" % v.volume
		"melange": return Langue.t("mel%d" % v.melange)
		"speaker": return Langue.t("arene" if v.speaker else "origine")
		"langue": return Langue.t("nom_langue")
		"mode": return Langue.t(v.mode)
	return ""
static func changer(k: String, d: int) -> void:
	var v := Reglages.v
	match k:
		"ips": v.ips = 60 if v.ips == 30 else 30
		"qualite": v.qualite = posmod(v.qualite + d, 5)
		"resolution": var r := Accueil.RES.filter(func(q): return q <= DisplayServer.screen_get_size().y); v.lignes = r[posmod(r.find(v.lignes) + d, r.size())]
		"voitures": v.voitures = "origine" if v.voitures == "nouvelles" else "nouvelles"
		"fumee", "etincelles", "feu": v[k] = posmod(v[k] + d, 3)
		"secousses": v.secousses = 1 - v.secousses
		"volume": v.volume = clampi(v.volume + d * 10, 0, 100)
		"melange": v.melange = posmod(v.melange + d, 3)
		"speaker": v.speaker = not v.speaker
		"langue": v.langue = "en" if v.langue == "fr" else "fr"; Langue.fr = v.langue == "fr"
		"mode": v.mode = "original" if v.mode == "enhanced" else "enhanced"
func dessiner() -> void:
	var t := page.size; var u := t.y / 1080.0; page.draw_rect(Rect2(Vector2.ZERO, t), Color(0.0, 0.0, 0.0, 0.72)); var L := 1120.0 * u; var x := (t.x - L) / 2.0
	page.draw_rect(Rect2(x - 40 * u, 50 * u, L + 80 * u, 980 * u), Color(0.035, 0.035, 0.045, 0.94)); page.draw_rect(Rect2(x - 40 * u, 50 * u, L + 80 * u, 980 * u), Color(0.55, 0.55, 0.6), false, 3.0 * u); page.draw_rect(Rect2(x, 158 * u, L, 5 * u), OR)
	page.draw_string(police, Vector2(x, 140 * u), Langue.t("options"), HORIZONTAL_ALIGNMENT_LEFT, L, int(76 * u), Color.WHITE)
	for k in LIGNES.size():
		var y := (182.0 + 53.0 * k) * u; var s := k == ici; var n: String = LIGNES[k]
		page.draw_rect(Rect2(x, y, L, 47 * u), OR if s else Color(1, 1, 1, 0.055)); var c := Color(0.06, 0.04, 0.02) if s else Color(0.93, 0.93, 0.95)
		page.draw_string(police, Vector2(x + 24 * u, y + 36 * u), Langue.t(n), HORIZONTAL_ALIGNMENT_LEFT, L * 0.5, int(31 * u), c)
		if valeur(n) != "": page.draw_string(police, Vector2(x + L * 0.45, y + 36 * u), "<   %s   >" % valeur(n), HORIZONTAL_ALIGNMENT_RIGHT, L * 0.55 - 24 * u, int(30 * u), c if s else OR)
	page.draw_string(ThemeDB.fallback_font, Vector2(x, 962 * u), Langue.t("d_" + LIGNES[ici]), HORIZONTAL_ALIGNMENT_CENTER, L, int(25 * u), Color(0.8, 0.8, 0.84)); page.draw_string(ThemeDB.fallback_font, Vector2(x, 1008 * u), Langue.t("aide_options"), HORIZONTAL_ALIGNMENT_CENTER, L, int(22 * u), Color(0.55, 0.55, 0.6))
func bouger(d: Vector2i) -> void:
	if d.y: ici = posmod(ici + d.y, LIGNES.size())
	elif d.x and LIGNES[ici] != "fermer": changer(LIGNES[ici], d.x); change.emit(LIGNES[ici])
	page.queue_redraw()
func _input(ev: InputEvent) -> void:
	if not visible: return
	var d := Vector2i.ZERO; var ok := false
	if ev is InputEventKey and ev.pressed:
		match ev.keycode:
			KEY_UP: d.y = -1
			KEY_DOWN: d.y = 1
			KEY_LEFT: d.x = -1
			KEY_RIGHT: d.x = 1
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: ok = not ev.echo
			KEY_ESCAPE, KEY_F1, KEY_BACKSPACE: get_viewport().set_input_as_handled(); fermer(); return
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_DPAD_UP: d.y = -1
			JOY_BUTTON_DPAD_DOWN: d.y = 1
			JOY_BUTTON_DPAD_LEFT: d.x = -1
			JOY_BUTTON_DPAD_RIGHT: d.x = 1
			JOY_BUTTON_A: ok = true
			JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START: get_viewport().set_input_as_handled(); fermer(); return
	elif ev is InputEventJoypadMotion and ev.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		if absf(ev.axis_value) < 0.3: axe = 0.0
		elif absf(ev.axis_value) > 0.6 and axe == 0.0: axe = 1.0; var g := int(signf(ev.axis_value)); d = Vector2i(g, 0) if ev.axis == JOY_AXIS_LEFT_X else Vector2i(0, g)
	if d != Vector2i.ZERO: bouger(d)
	elif ok:
		if LIGNES[ici] == "fermer": fermer()
		else: bouger(Vector2i(1, 0))
	get_viewport().set_input_as_handled()
