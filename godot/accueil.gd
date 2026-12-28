class_name Accueil extends CanvasLayer
# Menu de lancement : image disque, version, resolution, langue. Le jeu d'origine n'est pas fourni.
signal lancer(exe: String)
const MD5 := "404b066fdb3ca0e6df736693e3a302c7"      # piste 1 du disque europeen, SCES-00008
const TAILLE := 17505936
const RES := [0, 720, 900, 1080, 1440, 2160]
const LIGNES := ["jouer", "disque", "mode", "resolution", "qualite", "ecran", "speaker", "langue", "quitter"]
const OR := Color(1.0, 0.58, 0.12)
var ici := 0
var fond := ColorRect.new()
var rang: Array[Button] = []
var titre := TextureRect.new(); var scene := TextureRect.new(); var sous := Label.new(); var note := Label.new(); var aide := Label.new()
var occupe := false
var message := ""
var pid := -1
var boite: FileDialog
var axe := 0.0

func _ready() -> void:
	layer = 20; add_child(fond); fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); get_viewport().disable_3d = true; var m := ShaderMaterial.new(); m.shader = load("res://accueil.gdshader"); fond.material = m
	for l in [scene, titre, sous, note, aide]: add_child(l)
	scene.texture = load("res://menu_scene.png"); titre.texture = load("res://menu_logo.png")
	for q in [scene, titre]: q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; q.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sous.add_theme_color_override("font_color", OR); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; note.add_theme_color_override("font_color", Color(0.80, 0.80, 0.84)); aide.add_theme_color_override("font_color", Color(0.55, 0.55, 0.60))
	for k in LIGNES.size():
		var b := Button.new(); add_child(b); b.flat = true; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.focus_mode = Control.FOCUS_NONE; b.mouse_entered.connect(func(): if not occupe: ici = k; peindre())
		b.pressed.connect(func(): ici = k; valider()); rang.append(b)
	get_viewport().size_changed.connect(peindre); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Reglages.v.disque == "": Reglages.v.disque = deviner()
	peindre()

func deviner() -> String:      # disque deja connu du jeu recompile, ou pose dans le dossier « disc »
	for d in [base(), base() + "/disc", base() + "/build-release"]:
		if FileAccess.file_exists(d + "/game.toml"):
			for l in FileAccess.get_file_as_string(d + "/game.toml").split("\n"):
				if l.begins_with("disc ") and l.contains("\""): var p := l.get_slice("\"", 1).replace("\\\\", "/"); if FileAccess.file_exists(p): return p
		if DirAccess.dir_exists_absolute(d): for f in DirAccess.get_files_at(d): if f.to_lower().ends_with(".cue"): return d + "/" + f
	return ""
static func base() -> String:      # dossier qui contient le jeu recompile ou de quoi le fabriquer
	var e := OS.get_executable_path().get_base_dir()
	for c in ["", "/..", "/../.."]:
		if FileAccess.file_exists(e + c + "/build-release/" + NOM) or DirAccess.dir_exists_absolute(e + c + "/seeds"): return (e + c).simplify_path()
	return e
static var NOM := "DerbyOrNotDerby_Game.exe" if OS.has_feature("windows") else "DerbyOrNotDerby_Game"
static func executable() -> String:
	var b := base() + "/build-release/"
	if not FileAccess.file_exists(b + NOM): return ""
	if FileAccess.file_exists(base() + "/VERSION") and FileAccess.get_file_as_string(b + "version.txt").strip_edges() != FileAccess.get_file_as_string(base() + "/VERSION").strip_edges(): return ""      # mise a jour ou fabrication interrompue
	return b + NOM

func valeur(k: String) -> String:
	var v := Reglages.v
	match k:
		"disque": return v.disque.get_file() if v.disque != "" else Langue.t("aucun")
		"mode": return Langue.t(v.mode)
		"resolution": return Langue.t("auto_res") if v.lignes == 0 else "4K (2160p)" if v.lignes == 2160 else "%dp" % v.lignes
		"qualite": return Langue.t("auto") if v.qualite == 0 else Langue.t("q%d" % v.qualite)
		"ecran": return Langue.t("plein" if v.plein else "fenetre")
		"speaker": return Langue.t("arene" if v.speaker else "origine")
		"langue": return Langue.t("nom_langue")
	return ""

var vu := Vector2.ZERO
func _process(_dt: float) -> void: if get_viewport().get_visible_rect().size != vu: peindre()      # fenetre redimensionnee
func peindre() -> void:
	var t := get_viewport().get_visible_rect().size; vu = t; var u := t.y / 100.0; var x := maxf(t.x * 0.09, u * 6.0); var L := minf(u * 104.0, t.x - 2.0 * x)
	var lt := minf(u * 76.0, t.x - 2.0 * x); titre.position = Vector2(x - lt * 0.008, u * 6.5); titre.size = Vector2(lt, lt * 330.0 / 2400.0)
	var ls := clampf(t.x - x - L - u * 1.0, 0.0, u * 84.0); scene.size = Vector2(ls, ls * 10.0 / 14.0); scene.position = Vector2(t.x - ls, t.y - scene.size.y); scene.visible = ls > u * 25.0
	sous.position = Vector2(x + u * 0.4, u * 19.5); sous.add_theme_font_size_override("font_size", int(u * 3.2)); sous.text = "ENHANCED   /   ORIGINAL 1995"
	for k in rang.size():
		var b := rang[k]; var n: String = LIGNES[k]; var s := k == ici and not occupe; var y := u * (28.0 + 6.0 * k)
		if n == "quitter": y += u * 1.5
		if n != "jouer": y += u * 1.5
		b.position = Vector2(x, y); b.size = Vector2(L, u * 5.6); b.add_theme_font_size_override("font_size", int(u * 3.1)); b.visible = not occupe
		b.text = ("   " + Langue.t(n)) if valeur(n) == "" else ""
		var st := StyleBoxFlat.new(); st.bg_color = OR if s else Color(1, 1, 1, 0.045); st.set_corner_radius_all(int(u * 0.8))
		for e in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(e, st)
		b.flat = false; for e in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(e, Color(0.06, 0.04, 0.02) if s else Color(0.92, 0.92, 0.94))
		for c in b.get_children(): c.free()
		if valeur(n) != "":
			for q in 2:
				var l := Label.new(); b.add_child(l); l.text = Langue.t(n) if q == 0 else ("%s" if n == "disque" else "‹  %s  ›") % valeur(n); l.position = Vector2(u * 2.0 if q == 0 else L * 0.34, 0); l.size = Vector2(L * (0.3 if q == 0 else 0.64), u * 5.6); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.clip_text = true
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if q == 0 else HORIZONTAL_ALIGNMENT_RIGHT; l.add_theme_font_size_override("font_size", int(u * 2.9)); l.add_theme_color_override("font_color", Color(0.06, 0.04, 0.02) if s else Color(0.92, 0.92, 0.94) if q == 0 else OR); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.position = Vector2(x, u * (45.0 if occupe else 87.0)); note.size = Vector2(L, u * 8.0); note.add_theme_font_size_override("font_size", int(u * (3.0 if occupe else 2.3))); note.text = message if message != "" else Langue.t("d_" + LIGNES[ici])
	note.add_theme_color_override("font_color", OR if message != "" and not occupe else Color(0.80, 0.80, 0.84))
	aide.position = Vector2(x, u * 95.0); aide.add_theme_font_size_override("font_size", int(u * 1.9)); aide.text = "" if occupe else Langue.t("aide")

func changer(d: int) -> void:
	var v := Reglages.v; message = ""
	match LIGNES[ici]:
		"mode": v.mode = "original" if v.mode == "enhanced" else "enhanced"
		"resolution":
			var r := RES.filter(func(q): return q <= DisplayServer.screen_get_size().y); v.lignes = r[posmod(r.find(v.lignes) + d, r.size())]
		"qualite": v.qualite = posmod(v.qualite + d, 5)
		"ecran": v.plein = not v.plein; fenetre()
		"speaker": v.speaker = not v.speaker
		"langue": v.langue = "en" if v.langue == "fr" else "fr"; Langue.fr = v.langue == "fr"
	Reglages.garder(); peindre()
static func fenetre() -> void:
	var w: Window = Engine.get_main_loop().root; w.mode = Window.MODE_FULLSCREEN if Reglages.v.plein else Window.MODE_WINDOWED
	if not Reglages.v.plein: var s := DisplayServer.screen_get_size() * 2 / 3; w.size = s; w.position = DisplayServer.screen_get_position() + (DisplayServer.screen_get_size() - s) / 2

const PIECES := 930.0      # fichiers compiles, a peu pres
func avancement(j: String) -> String:
	if FileAccess.get_file_as_string(j).rfind("Step 2 of 2") < 0: return Langue.t("etape1")
	return "%s     %d %%" % [Langue.t("etape2"), mini(99, int(100.0 * FileAccess.get_file_as_string(base() + "/build-release/.ninja_log").count("\n") / PIECES))]

func valider() -> void:
	if occupe: return
	match LIGNES[ici]:
		"jouer": jouer()
		"disque": choisir()
		"quitter": get_tree().quit()
		_: changer(1)
func choisir() -> void:
	if boite: boite.queue_free()
	boite = FileDialog.new(); boite.file_mode = FileDialog.FILE_MODE_OPEN_FILE; boite.access = FileDialog.ACCESS_FILESYSTEM; boite.use_native_dialog = true; boite.title = Langue.t("choisir"); boite.filters = PackedStringArray(["*.cue ; CUE"])
	if Reglages.v.disque != "": boite.current_dir = Reglages.v.disque.get_base_dir()
	add_child(boite); boite.file_selected.connect(func(p: String): Reglages.v.disque = p; message = ""; Reglages.garder(); peindre()); boite.popup_centered_ratio(0.7)

static func controler(cue: String) -> String:      # "" : c'est le bon disque
	if cue == "" or not FileAccess.file_exists(cue): return "absent"
	var t := FileAccess.get_file_as_string(cue); var bin := cue.get_base_dir() + "/" + t.get_slice("\"", 1)
	if not t.contains("\"") or not FileAccess.file_exists(bin): return "sans_bin"
	var f := FileAccess.open(bin, FileAccess.READ); if f == null or f.get_length() < TAILLE: return "mauvais"
	var h := HashingContext.new(); h.start(HashingContext.HASH_MD5); var reste := TAILLE
	while reste > 0: var d := f.get_buffer(mini(reste, 1 << 20)); h.update(d); reste -= d.size(); if d.is_empty(): break
	return "" if h.finish().hex_encode() == MD5 else "mauvais"

func jouer() -> void:
	occupe = true; message = Langue.t("verif"); peindre(); await get_tree().process_frame; await get_tree().process_frame
	var e := controler(Reglages.v.disque)
	if e != "": occupe = false; message = Langue.t(e); peindre(); return
	Reglages.garder()
	if executable() == "" and not await construire(): return
	lancer.emit(executable())

func construire() -> bool:      # premiere fois : le jeu est recompile sur la machine du joueur, a partir de son disque
	var win := OS.has_feature("windows"); var s := base() + ("/tools/build_game.cmd" if win else "/tools/build_game.sh"); var j := base() + "/build-log.txt"
	if not FileAccess.file_exists(s): occupe = false; message = Langue.t("pas_outil"); peindre(); return false
	pid = OS.create_process("cmd.exe", ["/c", "call", s.replace("/", "\\"), Reglages.v.disque.replace("/", "\\")]) if win else OS.create_process("/bin/sh", [s, Reglages.v.disque]); var t0 := Time.get_ticks_msec()
	Engine.max_fps = 12      # le processeur sert a la fabrication
	while pid > 0 and OS.is_process_running(pid):
		var m := (Time.get_ticks_msec() - t0) / 1000
		message = "%s\n\n%s\n%d:%02d" % [Langue.t("construire"), avancement(j), m / 60, m % 60]; peindre(); await get_tree().create_timer(0.5).timeout
	pid = -1; occupe = false; Engine.max_fps = 0
	if executable() != "": return true
	message = Langue.t("echec"); peindre(); return false

func _input(ev: InputEvent) -> void:
	if occupe or (boite and boite.visible) or not visible: return
	var d := Vector2i.ZERO; var ok := false
	if ev is InputEventKey and ev.pressed:
		match ev.keycode:
			KEY_UP: d.y = -1
			KEY_DOWN: d.y = 1
			KEY_LEFT: d.x = -1
			KEY_RIGHT: d.x = 1
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: ok = not ev.echo
			KEY_ESCAPE: get_tree().quit()
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_DPAD_UP: d.y = -1
			JOY_BUTTON_DPAD_DOWN: d.y = 1
			JOY_BUTTON_DPAD_LEFT: d.x = -1
			JOY_BUTTON_DPAD_RIGHT: d.x = 1
			JOY_BUTTON_A, JOY_BUTTON_START: ok = true
	elif ev is InputEventJoypadMotion and ev.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		if absf(ev.axis_value) < 0.3: axe = 0.0
		elif absf(ev.axis_value) > 0.6 and axe == 0.0: axe = 1.0; var g := int(signf(ev.axis_value)); d = Vector2i(g, 0) if ev.axis == JOY_AXIS_LEFT_X else Vector2i(0, g)
	if d.y: ici = posmod(ici + d.y, LIGNES.size()); message = ""; peindre(); get_viewport().set_input_as_handled()
	elif d.x and not LIGNES[ici] in ["jouer", "disque", "quitter"]: changer(d.x); get_viewport().set_input_as_handled()
	elif ok: get_viewport().set_input_as_handled(); valider()
