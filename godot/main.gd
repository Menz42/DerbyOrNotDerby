extends Node3D
var cam := Camera3D.new()
var args := OS.get_cmdline_user_args()
var e := Environment.new()
var soleil := DirectionalLight3D.new()
var texte := Label.new()
var appoint := DirectionalLight3D.new()
var ciel := ShaderMaterial.new()
var lieu := ""
var decor: Node3D
var voitures: Array[Voiture] = []
var mem := Memoire.new()
var relief := true
var nuit := false
const LIEUX := ["speedway", "crossover", "ocean", "cactus", "city", "bowl"]
const NOMS := {speedway = "Speedway", crossover = "Crossover", ocean = "Ocean Drive", cactus = "Cactus Creek", city = "City Heat", bowl = "The Bowl"}

const AMBIANCE := {
	speedway = {dir = Vector3(0.62, -0.5, 0.48), sol = Color(1.0, 0.89, 0.74), force = 2.5, amb = 1.7, ap = 0.42, brume = Color(0.8, 0.8, 0.78), haut = Color(0.04, 0.125, 0.4), hz = 1.0},
	crossover = {dir = Vector3(-0.7, -0.3, 0.55), sol = Color(1.0, 0.56, 0.3), force = 2.6, amb = 3.3, ap = 0.7, brume = Color(0.55, 0.33, 0.33), haut = Color(0.03, 0.012, 0.045), hz = 1.0},
	ocean = {dir = Vector3(-0.45, -0.72, -0.5), sol = Color(1.0, 0.95, 0.86), force = 2.6, amb = 1.5, ap = 0.35, brume = Color(0.72, 0.82, 0.88), haut = Color(0.2, 0.38, 0.58), hz = 0.682},
	cactus = {dir = Vector3(0.6, -0.26, -0.72), sol = Color(1.0, 0.66, 0.42), force = 2.7, amb = 1.0, fixe = Color(0.74, 0.58, 0.55), ap = 0.55, brume = Color(0.42, 0.16, 0.07), poussiere = Color(0.72, 0.5, 0.38), haut = Color(0.012, 0.002, 0.002), hz = 0.683, phares = true},
	city = {dir = Vector3(0.4, -0.7, 0.55), sol = Color(0.72, 0.8, 1.0), force = 0.75, amb = 1.0, fixe = Color(0.62, 0.65, 0.8), ap = 0.25, lampes = true, brume = Color(0.05, 0.06, 0.09), haut = Color(0.002, 0.002, 0.005), hz = 1.0, phares = true},
	bowl = {dir = Vector3(0.5, -0.74, -0.4), sol = Color(1.0, 0.95, 0.84), force = 2.4, amb = 1.7, ap = 0.4, brume = Color(0.75, 0.8, 0.86), haut = Color(0.13, 0.34, 0.58), hz = 1.0}}
var qualite := 2
var auto := true
var brut := false
var chrono := 0.0
var lent := 0.0

func _init() -> void:
	Eclairage.declarer()
	for n in ["bruit", "grain_bitume", "grain_beton", "grain_herbe", "grand", "foule"]:
		var t := image(n + ".png"); grains.append(t)
		RenderingServer.global_shader_parameter_add("bruit_tex" if n == "bruit" else n, RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, t)
		if n in ["grain_bitume", "grain_herbe"]: RenderingServer.global_shader_parameter_add(n + "_l", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, t)
	var h := Image.new(); h.load_webp_from_buffer(Circuit.lire("details.webp")); h.convert(Image.FORMAT_RGB8); var couches: Array[Image] = []
	for i in h.get_height() / 1024: var c := h.get_region(Rect2i(0, 1024 * i, 1024, 1024)); c.generate_mipmaps(); couches.append(c)
	details = Texture2DArray.new(); details.create_from_images(couches); RenderingServer.global_shader_parameter_add("details", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2DARRAY, details); lettres.rayures = ImageTexture.create_from_image(couches[4])
	h = Image.new(); h.load_webp_from_buffer(Circuit.lire("arbres.webp")); couches = []
	for i in h.get_height() / 1024: var c := h.get_region(Rect2i(0, 1024 * i, 1024, 1024)); c.generate_mipmaps(); couches.append(c)
	arbres = Texture2DArray.new(); arbres.create_from_images(couches); RenderingServer.global_shader_parameter_add("arbres", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2DARRAY, arbres)
var arbres: Texture2DArray
var scene_lieu: Node3D
var objets: Objets
var ambiance: Ambiance
var fete_fin := false
var details: Texture2DArray
var grains: Array = []

func _ready() -> void:
	add_child(cam); cam.add_child(lettres); reflets(); lumiere(); regler(2); fx = Effets.new(); add_child(fx); fx.choque.connect(cogner)
	Reglages.lire(); var tout_droit := Reglages.arguments(args) and not get_tree().root.has_meta("message")
	if Reglages.ephemere: args = PackedStringArray(Array(args).filter(func(a): return a.begins_with("essai=")))
	if args.is_empty(): Accueil.fenetre(); var r := get_tree().root; ouvrir_accueil(Langue.t(r.get_meta("message")) if r.has_meta("message") else ""); r.remove_meta("message") if r.has_meta("message") else null; if tout_droit: accueil.jouer.call_deferred()
	if args.is_empty(): return
	var l := "speedway"
	for x in args:
		if x in LIEUX: l = x
	aff = Affichage.new(mem); add_child(aff)
	if demarrer():
		if args.has("tir"): tirer()
		return
	charger(l)
	if args.has("demandes"): demandes_ecrire()
	elif args.has("mesure"): mesurer()
	elif args.size(): photo()
	else: aide()

var bati := ""
var vivant: Vivant
var speaker: Speaker
func modele(nom: String) -> Node3D:
	bati = nom
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_buffer(Circuit.lire(nom), "", st)
	var sc: Node3D = doc.generate_scene(st); var faits := {}
	for n in sc.find_children("*", "MeshInstance3D", true, false):
		if n.name.begins_with("arbre"): n.extra_cull_margin = 8.0
		if n.name.begins_with("sol"): n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in n.mesh.get_surface_count():
			var m: StandardMaterial3D = n.mesh.surface_get_material(i)
			if m == null: continue
			if not faits.has(m): faits[m] = matiere(m)
			n.set_surface_override_material(i, faits[m])
	return sc

var pret := {}
func preparer(l: String) -> void:
	if l == lieu or pret.has(l) or not Circuit.pret(l): return
	for k in pret: pret[k].free()
	var t := Time.get_ticks_msec(); pret.clear(); pret[l] = modele(l); carnet += "%s prepare en %d ms\n" % [l, Time.get_ticks_msec() - t]

var fx: Effets
func etape(l: String, f: float) -> void:
	aff.attente(l, f); await get_tree().process_frame; await get_tree().process_frame
func charger(l: String) -> void:
	if decor: decor.queue_free()
	if direct: await etape(l, 0.16)
	var scene: Node3D
	if pret.has(l): scene = pret[l]; pret.erase(l)
	else: scene = modele(l)
	if not direct: fines_locales(l)
	lieu = l; decor = Node3D.new(); add_child(decor); voitures.clear(); fx.vider(); fx.teinte = AMBIANCE[l].get("poussiere", Color(0.78, 0.78, 0.8))
	var a: Dictionary = AMBIANCE[l]; nuit = a.get("phares", false)
	soleil.look_at_from_position(Vector3.ZERO, a.dir); soleil.light_color = a.sol; soleil.light_energy = a.force
	appoint.look_at_from_position(Vector3.ZERO, Vector3(-a.dir.x, -0.35, -a.dir.z)); appoint.light_energy = a.ap
	appoint.light_color = Color(0.7, 0.82, 1.0) if not nuit else Color(0.75, 0.72, 0.85)
	ciel.set_shader_parameter("img", image(l + "_ciel.png")); ciel.set_shader_parameter("haut", Vector3(a.haut.r, a.haut.g, a.haut.b))
	ciel.set_shader_parameter("horizon", a.hz); ciel.set_shader_parameter("astre", 0.15 if l == "city" else 1.0); objectif.visible = l != "city"
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if a.has("fixe") else Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = a.get("fixe", Color.WHITE); e.ambient_light_energy = a.amb; e.fog_light_color = a.brume; e.volumetric_fog_albedo = a.brume.lightened(0.3)
	var sv: Vector3 = -a.dir.normalized(); var sc: Color = a.sol; RenderingServer.global_shader_parameter_set("soleil_dir", sv); RenderingServer.global_shader_parameter_set("soleil_col", Vector3(sc.r, sc.g, sc.b) * a.force)
	var ac: Color = a.get("fixe", Color(0.42, 0.5, 0.62)); var am: Vector3 = Vector3(ac.r, ac.g, ac.b) * float(a.amb); var br: Color = a.brume.srgb_to_linear()
	RenderingServer.global_shader_parameter_set("amb_col", am); RenderingServer.global_shader_parameter_set("loin_col", Vector3(br.r, br.g, br.b))
	decor.add_child(scene); scene_lieu = scene; Eclairage.installer(l)
	for k in 20:
		var n := Voiture.new(); n.numero = k; n.nuit = nuit; n.visible = false; decor.add_child(n); voitures.append(n); n.heurt.connect(etincelles); n.tombe.connect(tomber)
		if nuit: phares(n)
	if not direct: lire(etat(l))
	if direct: await etape(l, 0.2)
	fond(l); sondes(); debris = Debris.new(); decor.add_child(debris); debris.installer(decor)
	if direct: await etape(l, 0.23)
	abords = Abords.new(); decor.add_child(abords); abords.installer(scene, l, teinte_sol(l), debris);
	if direct: await etape(l, 0.27)
	objets = Objets.new(); decor.add_child(objets); objets.installer(abords, l, nuit, Vector2(VUES[l][0], VUES[l][1])); abords.renverse.connect(func(n: String, ou: Vector3, f: float): fx.bruits.objet(n, ou, f); if n == "paille" and f > 3.0: fx.paille(ou)); if ambiance == null: ambiance = Ambiance.new(fx.bruits); add_child(ambiance)
	if direct: await etape(l, 0.29)
	ambiance.installer(l, objets); fx.bosselee = l == "cactus"; fx.piste = abords.piste; fx.terre = teinte_sol(l); var po := fx.terre.srgb_to_linear().lerp(Color(0.2, 0.155, 0.105), 0.55); RenderingServer.global_shader_parameter_set("poussiere", Vector3(po.r, po.g, po.b)); vivant = Vivant.new(); decor.add_child(vivant); vivant.installer(l, nuit)
	if not direct: camera(l)
	if not direct: capter()


var direct := false
func fines_locales(l: String) -> void:
	if not FileAccess.file_exists("res://data/" + l + "_fin.bin"): return
	var f := FileAccess.open("res://data/" + l + "_fin.bin", FileAccess.READ)
	while f.get_position() < f.get_length():
		var w := f.get_32(); var h := f.get_32(); var k := f.get_64(); var im := Image.new(); im.load_webp_from_buffer(f.get_buffer(f.get_32())); im.convert(Image.FORMAT_RGBA8); mem.hors_ligne[[Vector2i(w, h), k]] = im

func demandes_ecrire() -> void:
	var f := FileAccess.open(OS.get_environment("DD_PHOTO") + "/" + lieu + ".demandes", FileAccess.WRITE)
	for q in mem.demandes: var im: Image = q[1]; im.clear_mipmaps(); f.store_32(q[0][0].x); f.store_32(q[0][0].y); f.store_64(q[0][1]); f.store_buffer(im.get_data())
	f.close(); get_tree().quit()

func etat(l: String) -> PackedByteArray:
	var b := FileAccess.get_file_as_bytes("res://data/" + l + "_etat.bin")
	return b.slice(4).decompress(b.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)

var lettres := Lettres.new()
var chronos := {}
func lire(d: PackedByteArray) -> void:
	var p := 0; var neuves := {}
	while p + 8 <= d.size():
		var tc := Time.get_ticks_usec(); var t := d.slice(p, p + 4).get_string_from_ascii(); var n := d.decode_u32(p + 4); p += 8
		match t:
			"VRAM": mem.ecrire(d, p, n)
			"TEXT": mem.recue(d, p, n)
			"RAMG": construire(d.slice(p, p + n))
			"ETAT":
				if direct: etat_jeu(d, p)
			"AUTO":
				var vus := {}
				for q in range(p, p + n, 36):
					if d.decode_u64(q + 16) == 0 and d.decode_u64(q + 24) == 0: continue
					vus[d.decode_u32(q)] = true; poser(d.decode_u32(q), repere(d, q + 4, q + 16))
				for k in voitures.size(): if not vus.has(k): voitures[k].visible = false; fx.absente(k)
			"MOTE":
				var e2 := voitures[0].moteur if voitures.size() else null
				if e2 and d.decode_u32(p + 16) == 1:
					e2.pilote = true; e2.regime = d.decode_float(p); e2.gaz = d.decode_float(p + 4)
					var c := d.decode_u32(p + 20)
					if c != e2.coups: e2.flamme = clampf(d.decode_float(p + 8), 0.5, 1.0); e2.coups = c
			"VOIX":
				if speaker: for i in n / 4: speaker.du_jeu(d.decode_u32(p + 4 * i))
			"RANG":
				if aff: aff.rang = d.decode_u16(p)
				if speaker and en_course: var r := []; for i in 20: r.append(d.decode_u16(p + 2 * i)); speaker.classement(r)
			"PRIM":
				if en_course:
					aff.course(d, p, n)
					if speaker: speaker.tableau(aff.tour, aff.tours, aff.points)
				elif not original and not aff.garde: aff.neuf.recevoir(d, p, n)
			"LETM": lettres.modele(d, p)
			"LETT": if en_course: lettres.recevoir(d, p, n)
			"FIGU":
				if en_course: lettres.figure(d.decode_u32(p), d.decode_u32(p + 4)); if geant: geant.dire(["", "HIT!", "180!", "270!", "360!"][clampi(d.decode_u32(p), 0, 4)]); if speaker: speaker.figure(d.decode_u32(p), d.decode_u32(p + 4))
			"ECLT": if en_course: eclats(d, p, n)
			"MODL":
				var f := []; var nf := d.decode_u32(p + 8)
				for i in nf:
					var o := p + 12 + 20 * i; var ix := []; var uv := []
					for j in 4: ix.append(d.decode_u16(o + 4 + 4 * j)); uv.append(Vector2i(d[o + 6 + 4 * j], d[o + 7 + 4 * j]))
					if ix[3] == ix[2]: ix.pop_back(); uv.pop_back()
					f.append([d.decode_u16(o), d.decode_u16(o + 2), ix, uv])
				if d.decode_u32(p) < voitures.size(): neuves[d.decode_u32(p)] = f
			"SOMM":
				var k := d.decode_u32(p); var v := PackedVector3Array()
				for i in d.decode_u32(p + 4): var o := p + 8 + 6 * i; v.append(Vector3(d.decode_s16(o), d.decode_s16(o + 2), d.decode_s16(o + 4)))
				if k >= voitures.size(): pass
				elif neuves.has(k): voitures[k].som = v
				else: voitures[k].bosseler(v)
		p += n; chronos[t] = chronos.get(t, 0) + Time.get_ticks_usec() - tc
	var tm := Time.get_ticks_usec()
	for k in neuves: voitures[k].modele(neuves[k], mem, relief)
	if neuves.size(): chronos.modele = chronos.get("modele", 0) + Time.get_ticks_usec() - tm; chronos.nb = chronos.get("nb", 0) + neuves.size()

func repere(d: PackedByteArray, pos: int, rot: int) -> Transform3D:
	var r := []
	for i in 9: r.append(d.decode_s16(rot + 2 * i) / 4096.0)
	return Transform3D(Basis(Vector3(r[0], -r[3], -r[6]), Vector3(-r[1], r[4], r[7]), Vector3(-r[2], r[5], r[8])).orthonormalized(),
		Vector3(d.decode_s32(pos), -d.decode_s32(pos + 4), -d.decode_s32(pos + 8)) / 220.0)

func poser(k: int, t: Transform3D) -> void:
	if k >= voitures.size(): return
	if direct:
		voitures[k].viser(t)
		if en_course: fx.voiture(k, voitures[k], qualite)
	else: voitures[k].transform = t; voitures[k].cible_t = t; voitures[k].avant_t = t; voitures[k].visible = true


const MORCEAUX := {68: "speedway", 59: "crossover", 102: "ocean", 112: "cactus", 86: "city", 27: "bowl"}
var aff: Affichage
var jeu := Liaison.new()
var en_course := false
var recu := 0
var pas := 40000.0
var cam_a := Transform3D()
var cam_b := Transform3D()
var images := 0

var accueil: Accueil
var original := false
var retour := false
var original_reglage := []
func ouvrir_accueil(m: String) -> void:
	accueil = Accueil.new(); accueil.message = m; accueil.lancer.connect(partir); add_child(accueil)
func partir(exe: String) -> void:
	accueil.queue_free(); accueil = null; aff = Affichage.new(mem); add_child(aff); aff.attente("", 0.0); depart_exe = exe; demarrer()
var depart_exe := ""
func brancher() -> void:
	speaker.annoncer(); jeu.dire([4, 1 if original else 0]); appliquer()
func coupure() -> void:
	if images < 5 and args.is_empty(): get_tree().root.set_meta("message", "ferme"); get_tree().reload_current_scene()
	else: get_tree().quit()
var options: Options
var tenus := {}; var accorde := false
func accord(ev: InputEventJoypadButton) -> void:
	var tenu: bool = tenus.get(ev.button_index, false); tenus[ev.button_index] = ev.pressed
	if tenus.get(JOY_BUTTON_BACK, false) and tenus.get(JOY_BUTTON_START, false):
		if not accorde: accorde = true; basculer_original()
	elif tenu and not ev.pressed and ev.button_index == JOY_BUTTON_BACK and not accorde: reglages()
	if not tenus.values().any(func(x): return x): accorde = false
func reglages() -> void:
	if options == null: options = Options.new(); add_child(options); options.change.connect(appliquer); options.ferme.connect(func(): get_tree().create_timer(0.25).timeout.connect(func(): jeu.dire([10, 0])))
	if options.visible: options.fermer(); return
	if original or entree != "" or a_batir != "" or (en_course and menu_suivant.is_empty()): return
	jeu.dire([10, 1]); jeu.dire([1, 65535]); options.ouvrir()
func appliquer(quoi := "") -> void:
	if quoi in ["", "volume", "melange"]: AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Reglages.v.volume / 100.0, 0.0001))); jeu.dire([9, int(Bruitages.MELANGE[clampi(Reglages.v.melange, 0, 2)].moteur * Reglages.v.volume / 100.0)])
	if quoi in ["ips", "qualite", "resolution"]: auto = Reglages.v.qualite == 0; chrono = 0.0; cran = 8; regler(normale() if auto else Reglages.v.qualite)
	if quoi == "voitures": for v in voitures: if v.faces.size(): v.modele(v.faces, mem, relief)
	if quoi == "speaker" and speaker and speaker.banque != null and speaker.actif != Reglages.v.speaker: speaker.basculer()
	if quoi == "mode" and (Reglages.v.mode == "original") != original: options.fermer(); basculer_original()
static func normale() -> int: return 3 if Reglages.v.ips == 30 else 2
func basculer_original(dit := true) -> void:
	if a_batir != "" or entree != "" or chauffe: return
	original = not original; retour = not original
	if original: original_reglage = [aff.brut, aff.etire]; aff.brut = true; aff.etire = false; en_course = false
	else: aff.brut = original_reglage[0]; aff.etire = original_reglage[1]; menu_suivant = []
	aff.vue = -1; speaker.suspendre(original); jeu.dire([4, 1 if original else 0])
	if dit: dire_ecran(Langue.t("vers_original" if original else "vers_enhanced"))
func finesse() -> void:
	if Reglages.v.lignes > 0: get_viewport().scaling_3d_scale = clampf(Reglages.v.lignes / maxf(get_viewport().get_visible_rect().size.y, 1.0), 0.25, 1.0)

func demarrer() -> bool:
	var exe := depart_exe
	for a in args: if a.begins_with("jeu="): exe = a.substr(4)
	var essai := -1
	for a in args: if a.begins_with("essai="): essai = int(a.substr(6))
	if exe == "" and essai >= 0: exe = Accueil.executable()
	if exe == "" or not jeu.ouvrir(): return false
	speaker = Speaker.new(); speaker.jeu = jeu; add_child(speaker); speaker.actif = speaker.banque != null and Reglages.v.speaker
	direct = true; mem.jeu = jeu; add_child(jeu); jeu.message.connect(lire); jeu.perdu.connect(coupure); jeu.branche.connect(brancher)
	get_tree().auto_accept_quit = true; Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if exe != "attendre":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE); auto = Reglages.v.qualite == 0; regler.call_deferred(normale() if auto else Reglages.v.qualite)
		if essai >= 0: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	if (Reglages.v.mode == "original" and args.is_empty()) or args.has("original"): basculer_original(false)
	if essai >= 0: essayer(essai)
	if exe != "attendre": return jeu.lancer(exe, Reglages.v.disque)
	return true

func essayer(n: int) -> void:
	var touche := func(k: int):
		jeu.dire([1, 65535 & ~(1 << k)]); OS.delay_msec(110); jeu.dire([1, 65535]); await get_tree().create_timer(1.3).timeout; await get_tree().process_frame
	if OS.get_environment("DD_ESSAI_LENT") != "": Engine.physics_ticks_per_second = 15; Engine.max_physics_steps_per_frame = 90
	jeu.pilote = 65535; await get_tree().create_timer(float(OS.get_environment("DD_ATTENTE")) if OS.get_environment("DD_ATTENTE") != "" else 88.0).timeout
	var voit := func(m: String) -> bool: return not en_course and entree == "" and aff.neuf.frais() and aff.neuf.vus.keys().any(func(x): return x.begins_with(m))
	var attendre := func(m: String, k: int) -> void:
		for i in 60:
			for u in 20:
				if voit.call(m): break
				await get_tree().create_timer(0.1).timeout
			if voit.call(m): break
			if k >= 0: await touche.call(k)
		await get_tree().create_timer(1.8).timeout
	await attendre.call("go", 14); await touche.call(4)
	if n == 5:
		await touche.call(14); await get_tree().create_timer(2.5).timeout; await touche.call(6); await touche.call(6); await touche.call(14); await get_tree().create_timer(2.5).timeout; await touche.call(14); await attendre.call("go", -1); await cliche(n, "menu")
	else:
		await touche.call(7); await touche.call(14); await attendre.call("@speedway", -1)
		if n > 0: await attendre.call("@" + ["speedway", "crossover", "ocean", "cactus", "city"][n], 5)
		await cliche(n, "menu"); await touche.call(14); await attendre.call("go", -1)
	await touche.call(6); await touche.call(6); await touche.call(14)
	for i in 900:
		if en_course and not aff.garde: break
		await get_tree().create_timer(0.1).timeout
	if not en_course: carnet += "ECHEC de la navigation\n"; await cliche(n, "echec"); print("ECHEC"); get_tree().quit(); return
	for i in 400:
		if lettres.noeuds.values().any(func(x): return x[2][1].z < -45.0): cliche(n, "go"); break
		await get_tree().process_frame
	await get_tree().create_timer(6.0).timeout; cliche(n, "depart"); jeu.pilote = 65535 & ~(1 << 14)
	if OS.get_environment("DD_BANC") != "":
		await get_tree().create_timer(8.0).timeout; await banc("")
		if OS.get_environment("DD_BANC") != "court": await get_tree().create_timer(75.0).timeout; await banc("-fin")
	for i in 3: await get_tree().create_timer(9.0).timeout; cliche(n, "course%d" % i)
	if OS.get_environment("DD_ACCORD") != "":
		var bouton := func(b: int, bas: bool): var ev := InputEventJoypadButton.new(); ev.button_index = b; ev.pressed = bas; Input.parse_input_event(ev); await get_tree().process_frame; await get_tree().process_frame
		for i in 2:
			for b in [[4, true], [6, true], [4, false], [6, false]]: await bouton.call(b[0], b[1])
			await get_tree().create_timer(6.0).timeout; await cliche(n, "accord%d" % i); carnet += "ACCORD %d original %s course %s\n" % [i, original, en_course]
		jeu.pilote = 65535 & ~(1 << 3); await get_tree().create_timer(0.3).timeout; jeu.pilote = 65535; await get_tree().create_timer(4.0).timeout; await cliche(n, "pause")
		await bouton.call(4, true); await bouton.call(4, false); await get_tree().create_timer(1.0).timeout; await cliche(n, "reglages"); carnet += "REGLAGES %s\n" % [options != null and options.visible]
		for b in [12, 12, 14]: await bouton.call(b, true); await bouton.call(b, false)
		await cliche(n, "reglages2"); await bouton.call(4, true); await bouton.call(4, false); await get_tree().create_timer(1.0).timeout; carnet += "FERME %s\n" % [not options.visible]; jeu.pilote = 65535 & ~(1 << 14); await get_tree().create_timer(0.3).timeout; jeu.pilote = 65535; await get_tree().create_timer(4.0).timeout; await cliche(n, "reprise"); carnet += "REPRISE course %s\n" % en_course
	if OS.get_environment("DD_SONDES") != "":
		jeu.dire([5, 1]); await get_tree().create_timer(3.0).timeout; var pr := decor.find_children("*", "ReflectionProbe", true, false); set_process(false)
		for i in 8 * pr.size(): await RenderingServer.frame_post_draw
		for k in pr.size(): var a: float = k * 1.7; cam.look_at_from_position(pr[k].position + Vector3(0, 1.5, 0), pr[k].position + Vector3(cos(a), 1.4, sin(a))); await cliche(n, "s%02d" % k)
	await get_tree().create_timer(4.0).timeout; var f := FileAccess.open(OS.get_executable_path().get_base_dir() + "/essai-%d.txt" % n, FileAccess.WRITE)
	if f: f.store_string(carnet + ("--- speaker\n" + speaker.journal if speaker else "")); f.close()
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); get_tree().quit()

func cliche(n: int, nom: String) -> void:
	var garde := pire
	await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.resize(1600, 900, Image.INTERPOLATE_BILINEAR); im.save_jpg(OS.get_executable_path().get_base_dir() + "/essai-%d-%s.jpg" % [n, nom], 0.88)
	for i in 4: await RenderingServer.frame_post_draw
	pire = garde

var menu_vu := false
var coupee := true
func etat_jeu(d: PackedByteArray, p: int) -> void:
	images += 1
	if original: menu_suivant = [d.decode_u32(p + 8), d.decode_u32(p + 12), d.decode_u32(p + 16), d.decode_u32(p + 20), d.decode_u32(p + 24) != 0, d.decode_u32(p + 28) != 0]; return
	var avant := en_course; en_course = d.decode_u32(p + 4) == 1 and MORCEAUX.has(d.decode_u32(p + 64))
	if avant and not en_course and speaker: speaker.arrivee()
	if d.decode_u32(p + 4) == 1 and not en_course and not menu_vu: jeu.passer(images % 20 < 8)
	elif not en_course and aff.neuf.visible and aff.neuf.connus > 0: menu_vu = true
	if not en_course and MORCEAUX.has(d.decode_u32(p + 64)): preparer(MORCEAUX[d.decode_u32(p + 64)])
	if not en_course and aff.neuf.visible: coupee = true
	if not en_course: aff.neuf.sans += 1; menu_suivant = [d.decode_u32(p + 8), d.decode_u32(p + 12), d.decode_u32(p + 16), d.decode_u32(p + 20), d.decode_u32(p + 24) != 0, d.decode_u32(p + 28) != 0]; return
	menu_suivant = []
	var l: String = MORCEAUX[d.decode_u32(p + 64)]
	if l != lieu or entree != "":
		if entree == "": entrer(l)
		en_course = false; return
	get_viewport().disable_3d = false
	var tot := Time.get_ticks_msec(); var suite: bool = not avant and not retour and not coupee and chaud.has(l); derniere = tot; coupee = false
	if suite: avant = true; jeu.dire([6, 2]); aff.pause(-1)
	if not avant and speaker: speaker.vivant = vivant
	if not avant:
		lettres.vider()
		if not retour:
			for v in voitures: v.remettre_a_neuf()
			fete_fin = false; if nuit: fx.feu_artifice = 9.0
		chauffer(l, retour)
	retour = false
	var t := Time.get_ticks_usec(); pas = clampf(lerpf(pas, t - recu, 0.1), 30000.0, 60000.0); recu = t
	var c := []
	for i in 9: c.append(d.decode_s16(p + 32 + 2 * i) / 4096.0)
	var n := vue_jeu(c, -Vector3(d.decode_s32(p + 52), -d.decode_s32(p + 56), -d.decode_s32(p + 60)) / 220.0)
	cam_a = cam_b; cam_b = n
	if cam_a.basis.determinant() < 0.5 or cam_a.origin.distance_to(n.origin) > 5.0 or cam_a.basis.z.angle_to(n.basis.z) > 0.6: cam_a = n; cam.transform = n


var chaud := {}
var entree := ""
var derniere := 0
func entrer(l: String) -> void:
	entree = l; aff.garde = true; aff.attente(l, 0.0)
	if not Circuit.pret(l): a_batir = l; jeu.dire([5]); return
	await charger(l); entree = ""; jeu.dire([6, 1])
func chauffer(l: String, reprise := false) -> void:
	if chauffe: return
	if chaud.has(l):
		if pts_sondes.size(): chauffe = true; aff.garde = true; capter(); await refleter(l); chauffe = false
		partez(l, reprise); return
	chauffe = true; chaud[l] = true; aff.garde = true; var t0 := Time.get_ticks_msec(); var bons := 0; var n := 0
	await etape(l, 0.3)
	await eclairer(l, func(f: float): aff.attente(l, 0.3 + 0.45 * f), 0.09 if OS.get_environment("DD_ESSAI_LENT") != "" else 0.2)
	aff.sombre = false; capter(); await etape(l, 0.78)
	if not FileAccess.file_exists(Menu4K.photo(l)): await photographier(l)
	var d := cam.global_transform * Vector3(0, 0, -9.0)
	fx.gerbe(d, Vector3.UP, 1.0); fx.essai(d); lettres.mot("180!", 0.5, Vector3.ZERO, Color.WHITE, 0.6, true)
	var a := Time.get_ticks_usec(); var t1 := Time.get_ticks_msec()
	while n < 8 or (n < 300 and bons < 12 and Time.get_ticks_msec() - t1 < 9000):
		aff.attente(l, minf(0.99, 0.82 + 0.012 * n)); await get_tree().process_frame
		var b := Time.get_ticks_usec(); bons = bons + 1 if b - a < 40000 else 0; a = b; n += 1
	carnet += "%s pret en %d ms, %d images\n" % [l, Time.get_ticks_msec() - t0, n]
	lettres.vider(); fx.essai_fini(); await refleter(l); chauffe = false; partez(l, reprise)
var chauffe := false
func partez(l: String, reprise: bool) -> void:
	for n in aff.neuf.images.keys(): if n in ["boucle", "charge"] or n[0] == "@": aff.neuf.images.erase(n)
	if mem.fines.size() > 260: mem.epurer()
	aff.garde = false; aff.attente("", 1.0); aff.sombre = true; jeu.dire([6]); recu = Time.get_ticks_usec(); derniere = Time.get_ticks_msec(); chrono = 0.0; carte_ms = 0.0
	if reprise: return
	allumer_grille(); vivant.drapeau = 0; vivant.confettis.call_deferred(voitures[0].position + cam.basis.z * -6.0, cam.basis.x * 7.0)
	if speaker: speaker.depart(l)
func banc(suite: String) -> void:
	jeu.dire([5, 1]); auto = false; await get_tree().create_timer(1.0).timeout; var v := get_viewport(); var id := v.get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(id, true)
	var r := "%s, %s, %s\n" % [RenderingServer.get_video_adapter_name(), lieu, v.get_visible_rect().size]; var h := maxf(v.get_visible_rect().size.y, 1.0); var vs := DisplayServer.window_get_vsync_mode(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var voir := func(motif: String, cl: String): var L := decor.find_children(motif, cl, true, false).filter(func(x): return x.visible); return func(o): for x in L: if is_instance_valid(x): x.visible = o
	var S := [["tout", func(_o): pass], ["720 lignes", func(o): v.scaling_3d_scale = (1080.0 if o else 720.0) / h], ["900 lignes", func(o): v.scaling_3d_scale = (1080.0 if o else 900.0) / h], ["1440 lignes", func(o): v.scaling_3d_scale = (1080.0 if o else 1440.0) / h],
		["sans fsr", func(o): v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if o else Viewport.SCALING_3D_MODE_BILINEAR], ["sans halo", func(o): e.glow_enabled = o], ["sans msaa", func(o): v.msaa_3d = Viewport.MSAA_2X if o else Viewport.MSAA_DISABLED],
		["sans ombres", func(o): soleil.shadow_enabled = o], ["ombres 55 m", func(o): soleil.directional_shadow_max_distance = 95.0 if o else 55.0], ["ombres 2048", func(o): RenderingServer.directional_shadow_atlas_set_size(3072 if o else 2048, true)],
		["sans reglage couleur", func(o): e.adjustment_enabled = o], ["sans brouillard", func(o): e.fog_enabled = o], ["sans reflets", voir.call("*", "ReflectionProbe")], ["sans appoint", func(o): appoint.visible = o],
		["sans foule", func(o): vivant.visible = o], ["sans objets", func(o): objets.visible = o], ["sans abords", func(o): abords.visible = o], ["sans arbres", voir.call("arbre*", "MeshInstance3D")], ["sans decor", voir.call("decor*", "MeshInstance3D")], ["sans sol", voir.call("sol*", "MeshInstance3D")],
		["sans voitures", func(o): for x in voitures: x.visible = o], ["voitures sans habitacle", voir.call("dedans*", "MeshInstance3D")], ["voitures sans ombre", func(o): for x in voitures: for y in x.find_children("*", "MeshInstance3D", true, false): if y.name != "dedans" and y.visibility_range_end == 0.0: y.cast_shadow = 1 if o else 0], ["sans effets", func(o): fx.visible = o], ["sans debris", func(o): debris.visible = o], ["sans affichage", func(o): aff.visible = o], ["sans lumiere calculee", func(o): if o: Eclairage.installer(lieu) else: RenderingServer.global_shader_parameter_set("lum_o", Vector4.ZERO)],
		["textures simples", func(o): RenderingServer.global_shader_parameter_set("lisse", 1.0 if o else 0.0)], ["voitures d'origine", func(o): Reglages.v.voitures = "nouvelles" if o else "origine"; for x in voitures: if x.faces.size(): x.modele(x.faces, mem, relief)], ["tout (fin)", func(_o): pass]]
	v.scaling_3d_scale = 1080.0 / h
	for q in S:
		q[1].call(false); var g := 0.0; var c := 0.0; var n := 0; var t0 := 0
		var court := OS.get_environment("DD_BANC") == "court"
		for i in (4 if court else 34):
			await get_tree().process_frame
			if i == (1 if court else 10): t0 = Time.get_ticks_usec()
			if i >= (1 if court else 10): g += RenderingServer.viewport_get_measured_render_time_gpu(id); c += RenderingServer.viewport_get_measured_render_time_cpu(id) + RenderingServer.get_frame_setup_time_cpu(); n += 1
		r += "%-24s carte %5.2f ms   processeur %5.2f ms   image %5.2f ms   dessins %d   triangles %d k\n" % [q[0], g / n, c / n, (Time.get_ticks_usec() - t0) / 1000.0 / (n - 1), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0]; q[1].call(true)
	DisplayServer.window_set_vsync_mode(vs); var f := FileAccess.open(OS.get_executable_path().get_base_dir() + "/banc-%s%s.txt" % [lieu, suite], FileAccess.WRITE); if f: f.store_string(r + "\n" + carnet); f.close()
	jeu.dire([6]); auto = Reglages.v.qualite == 0
func eclairer(l: String, dire: Callable, finesse := 1.0) -> void:
	if Eclairage.pret(l) or scene_lieu == null: return
	var a: Dictionary = AMBIANCE[l]; var c: Color
	if a.has("fixe"): c = a.fixe * float(a.amb)
	else:
		var im: Image = image(l + "_ciel.png").get_image(); im = im.duplicate(); if im.is_compressed(): im.decompress()
		im.clear_mipmaps(); im.convert(Image.FORMAT_RGB8); im.resize(1, 1, Image.INTERPOLATE_LANCZOS); c = im.get_pixel(0, 0).srgb_to_linear().lerp(a.haut, 0.35) * float(a.amb)
	var x := Eclairage.new(); x.avance.connect(dire); var t := Time.get_ticks_msec()
	if await x.calculer(l, scene_lieu, a, c, lampadaires, get_tree(), finesse, objets.boites if objets else []): Eclairage.installer(l)
	carnet += "%s eclaire en %d ms\n" % [l, Time.get_ticks_msec() - t]
const VUES := {speedway = [92.85, 51.7, 0.554, -0.831], crossover = [2.3, -15.9, -1.0, 0.0], ocean = [25.0, 65.9, 1.0, 0.0], cactus = [43.0, 84.4, 0.167, -0.986], city = [-97.65, 56.9, -0.055, -0.998], bowl = [-23.7, -11.1, -0.459, -0.888]}
func allumer_grille() -> void:
	if not original: jeu.dire([7]); fx.bruits.demarrer(voitures, cam.position)
func photographier(l: String) -> void:
	var v: Array = VUES[l]; var p := Vector3(v[0], 0, v[1]); var dv := Vector3(v[2], 0, v[3]); var c := dv.cross(Vector3.UP); var o := objectif.visible; var vus := voitures.filter(func(x): return x.visible)
	var sv := SubViewport.new(); sv.size = Vector2i(1920, 1013); sv.world_3d = get_viewport().find_world_3d(); sv.msaa_3d = Viewport.MSAA_4X; sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; sv.texture_mipmap_bias = -0.5
	var k := Camera3D.new(); sv.add_child(k); add_child(sv); k.look_at_from_position(p - dv * 15.0 + c * 5.0 + Vector3(0, 6.0, 0), p + dv * 22.0 - c * 1.5 + Vector3(0, 1.0, 0)); k.fov = 48; k.far = 1500.0; k.current = true
	objectif.visible = false; fx.visible = false; lettres.visible = false; bris.visible = false
	for x in vus: x.visible = false
	for i in 3: await RenderingServer.frame_post_draw
	var im := sv.get_texture().get_image(); sv.queue_free(); objectif.visible = o; fx.visible = true; lettres.visible = true; bris.visible = true
	for x in vus: x.visible = true
	im.save_webp(Menu4K.photo(l), true, 0.9); aff.neuf.images.erase("@" + l)
var menu_suivant := []
var a_batir := ""
func construire(ram: PackedByteArray) -> void:
	var c := Circuit.new(); c.avance.connect(func(f: float): aff.attente(a_batir, 0.15 * f)); var t := Time.get_ticks_msec()
	await c.fabriquer(ram, mem, a_batir, get_tree()); carnet += "%s fabrique en %d ms\n" % [a_batir, Time.get_ticks_msec() - t]
	if OS.get_environment("DD_FABRIQUE") != "": print("FABRIQUE ", a_batir, " ", Time.get_ticks_msec() - t, " ms ", c.mats.size(), " materiaux ", c.noeuds.size(), " objets"); get_tree().quit(); return
	var l := a_batir; a_batir = ""; await charger(l); entree = ""; jeu.dire([6, 1])

func vue_jeu(c: Array, pos: Vector3) -> Transform3D:
	var r := Vector3(c[0], -c[1], -c[2]); var b := Vector3(c[3], -c[4], -c[5]); var f := Vector3(c[6], -c[7], -c[8])
	return Transform3D(Basis(r.normalized(), -b.normalized(), -f.normalized()).orthonormalized(), pos)

func cogner(k: int, dv: float, ou: Vector3) -> void:
	var loin := ou.distance_to(cam.position)
	if speaker and en_course: speaker.choc(k, dv * 0.0155, loin)
	if geant and dv > 9.0 and loin < 80.0: geant.dire("CRASH!")
	if k == 0: fx.secousse = minf(1.0, fx.secousse + dv * 0.07)

func animer(dt: float) -> void:
	fx.bruits.muet = original or (aff != null and aff.garde); fx.bruits.image(dt, en_course and not menu_suivant.size(), voitures, fx.glisse, cam.position)
	if ambiance: ambiance.image(dt, en_course and not aff.garde and not menu_suivant.size(), voitures, fx, vivant, jeu, cam)
	if speaker: speaker.image(dt)
	fx.bruits.melanger(dt, speaker != null and speaker.temps < speaker.fin_mot)
	if menu_suivant.size() and not aff.garde and not coupee and not original:
		var q := aff.lire_pause(menu_suivant[0], menu_suivant[1])
		if q >= 0: aff.pause(q); return
	aff.pause(-1)
	if menu_suivant.size() and not aff.garde: aff.image(menu_suivant[0], menu_suivant[1], menu_suivant[2], menu_suivant[3], menu_suivant[4], menu_suivant[5]); return
	if not en_course: return
	var f := clampf((Time.get_ticks_usec() - recu) / pas, 0.0, 1.0)
	cam.transform = cam_a.interpolate_with(cam_b, f)
	cam.fov = rad_to_deg(2.0 * atan(128.0 / 386.0 / 1.1765)); cam.far = 1500.0; cam.near = 0.1
	for v in voitures: if v.visible: v.animer(f, dt)
	degager(dt)
	lettres.image(f, dt)
	if geant and lieu == "speedway": geant.d.tour = aff.tour; geant.d.tours = aff.tours; geant.d.points = maxi(aff.points, 0); geant.d.place = aff.rang; geant.image(dt)
	vivant.image(dt, cam.global_transform, voitures); surveiller(dt); if objets: objets.image(dt)
	debris.suivre(voitures); debris.image(dt); fx.image(dt, voitures[0].moteur.v, qualite)
	if vivant.drapeau == 2 and not fete_fin: fete_fin = true; fx.feu_artifice = 16.0
	if fx.secousse > 0.0: cam.position += cam.basis * Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.045 * fx.secousse * fx.secousse

var bouche := 0.0
func degager(dt: float) -> void:
	bouche = maxf(0.0, bouche - dt); var a := cam.position; var b := voitures[0].position + Vector3(0, 0.9, 0); var d := a.distance_to(b)
	if voitures[0].visible and d > 2.5 and d < 25.0:
		var q := PhysicsRayQueryParameters3D.create(a, b, 16); q.hit_back_faces = true; q.hit_from_inside = false
		if get_world_3d().direct_space_state.intersect_ray(q).size(): bouche = 0.35
	RenderingServer.global_shader_parameter_set("oeil_vue", Vector4(a.x, a.y, a.z, d - 1.2 if bouche > 0.0 and d > 2.5 else 0.0))

var arrets := {}
func surveiller(dt: float) -> void:
	for v in voitures:
		if not v.visible: continue
		var n: int = v.arrache.count(true); arrets[v.numero] = arrets.get(v.numero, 0.0) + dt if n >= 4 and v.cible_t.origin.distance_to(v.avant_t.origin) < 0.01 else 0.0
		if arrets[v.numero] > 5.0 and not v.epave and Reglages.v.feu > 0:
			v.epave = true; fx.exploser(v.position + v.transform.basis * Vector3(0, -1.4, -0.4)); var ro := v.perdre_roue(randi() % 4); if ro: debris.lacher(ro, Vector3(randf_range(-4, 4), randf_range(4, 7), randf_range(-4, 4)))
			if vivant: vivant.accident()
		if v.numero > 0 and arrets[v.numero] > 3.0 and v.position.distance_to(cam.position) < 80.0 and speaker: speaker.hors_course(v.numero)

var debris: Debris
var abords: Abords
func tomber(v: Voiture, m: Array) -> void:
	if debris == null:
		for q in m: q.queue_free()
		return
	carnet += "piece tombee : voiture %d, etat %s\n" % [v.numero, v.arrache]
	if speaker:
		var j := -1
		for i in 8: if v.arrache[i] and not v.annonce[i]: v.annonce[i] = true; j = i
		speaker.piece(v.numero, j, v.position.distance_to(cam.position))
	if en_course: fx.bruits.piece(v.position)
	for q in m:
		debris.lacher(q, (v.cible_t.origin - v.avant_t.origin) * 18.0 + Vector3(randf_range(-1.8, 1.8), randf_range(2.0, 4.5), randf_range(-1.8, 1.8)))

func etincelles(v: Voiture, ou: Vector3, force: float) -> void:
	if speaker and en_course: speaker.choc(v.numero, force, ou.distance_to(cam.position))
	if direct and voitures.size() and v == voitures[0]: fx.secousse = minf(1.0, fx.secousse + force * 6.0)
	if direct and ou.distance_to(cam.position) < 70.0: fx.gerbe(ou, Vector3.UP, force * 3.0)

var bris := MeshInstance3D.new()
func degrade() -> Texture2D:
	var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(0.5, 0.0); g.width = 64; g.height = 64
	g.gradient = Gradient.new(); g.gradient.set_color(0, Color(1, 1, 1, 0.8)); g.gradient.set_color(1, Color(1, 1, 1, 0)); return g

func eclats(d: PackedByteArray, p: int, n: int) -> void:
	var m := ImmediateMesh.new(); bris.mesh = m
	if bris.get_parent() == null:
		add_child(bris); var s := StandardMaterial3D.new(); s.vertex_color_use_as_albedo = true; s.vertex_color_is_srgb = true; s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.metallic = 0.6; s.roughness = 0.35; bris.material_override = s
	if n < 48: return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for o in range(p, p + n, 48):
		var P := []; var c := d.decode_u32(o + 36)
		for i in 3: P.append(cam_b * (Vector3(d.decode_s32(o + 12 * i), -d.decode_s32(o + 12 * i + 4) / 1.1765, -d.decode_s32(o + 12 * i + 8)) / 56320.0))
		var q: Vector3 = (P[1] - P[0]).cross(P[2] - P[0]).normalized()
		for i in 3: m.surface_set_color(Color.from_rgba8(c & 255, (c >> 8) & 255, (c >> 16) & 255)); m.surface_set_normal(q); m.surface_add_vertex(P[i])
	m.surface_end()

var objectif := MeshInstance3D.new()
func reflets() -> void:
	var q := QuadMesh.new(); q.size = Vector2(2, 2); objectif.mesh = q; var m := ShaderMaterial.new(); m.shader = load("res://objectif.gdshader"); m.render_priority = 100; objectif.material_override = m
	objectif.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; objectif.custom_aabb = AABB(Vector3(-10000.0, -10000.0, -10000.0), Vector3(20000.0, 20000.0, 20000.0)); cam.add_child(objectif)
var _lueur: ShaderMaterial
func phares(n: Node3D) -> void:
	var s := SpotLight3D.new(); s.light_color = Color(1.0, 0.9, 0.72); s.light_energy = 9.0; s.spot_range = 34.0; s.spot_angle = 30.0
	s.spot_attenuation = 1.1; s.light_specular = 0.6; s.distance_fade_enabled = true; s.distance_fade_begin = 55.0; s.distance_fade_length = 20.0; s.position = Vector3(0, -2.3, -0.55); n.add_child(s)
	s.look_at_from_position(s.position, Vector3(0, -14, 0.2), Vector3(0, 0, -1))
	if _lueur == null: _lueur = ShaderMaterial.new(); _lueur.shader = load("res://lueur.gdshader"); _lueur.render_priority = 90
	for c in [-0.62, 0.62]: var g := MeshInstance3D.new(); g.mesh = QuadMesh.new(); g.material_override = _lueur; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6)); g.position = Vector3(c, -2.32, -0.62); n.add_child(g)

func sans_trou(t: Texture2D) -> bool: return t != null and t.get_image().detect_alpha() == Image.ALPHA_NONE

var geant: EcranGeant
func matiere(m: StandardMaterial3D) -> ShaderMaterial:
	if m.resource_name == "decor_10c_7aac":
		if geant == null: geant = EcranGeant.new(); add_child(geant)
		return geant.matiere()
	var s := ShaderMaterial.new(); var k := m.resource_name.get_slice("_", 0); var piste: bool = m.resource_name.ends_with("747f") or m.resource_name.ends_with("757e")
	if k == "sol" and piste: k = "bitume"
	s.shader = load("res://arbre.gdshader") if k == "arbre" else load("res://matiere_pleine.gdshader") if k in ["sol", "bitume", "muret"] or sans_trou(m.emission_texture) else load("res://matiere.gdshader")
	s.set_shader_parameter("img", m.albedo_texture); s.set_shader_parameter("orig", m.emission_texture)
	var p := {}
	match k:
		"voiture": p = {rugosite = 0.42, reflet = 0.5, metal = 0.15, vernis = 1.0}
		"arriere": p = {rugosite = 0.42, reflet = 0.5, metal = 0.1, vernis = 1.0, feux = 1.7}
		"toit": p = {rugosite = 0.4, reflet = 0.5, metal = 0.1, vernis = 1.0}
		"vitre": p = {rugosite = 0.05, reflet = 0.9, vernis = 1.0}
		"vitrecote": p = {rugosite = 0.12, reflet = 0.8, vernis = 1.0}
		"pneu": p = {rugosite = 0.75, reflet = 0.4}
		"dessous": p = {rugosite = 1.0, reflet = 0.0}
		"muret": p = {rugosite = 0.66, reflet = 0.42, beton = 1.0}
		"bitume": p = {rugosite = 0.84, reflet = 0.32, relief = 0.55, echelle = 26.0, usure = 0.26, bitume = 1.0, hausse = 0.025}
		"sol": p = {rugosite = 0.95, reflet = 0.25, relief = 1.0, echelle = 9.0}
		_: p = {rugosite = 0.7, reflet = 0.45}
	if k == "bitume": p.hausse = 0.03 if piste else 0.0
	if k == "sol":
		var im := m.emission_texture.get_image().duplicate() as Image; im.resize(1, 1, Image.INTERPOLATE_LANCZOS); var t := im.get_pixel(0, 0)
		p.terre = 2 if t.b > t.r * 1.4 else 1 if bati == "cactus" or (t.r > 0.6 and t.r - t.b > 0.15) else 0
	if k == "decor" and m.emission_texture and m.emission_texture.get_height() == 129 and absi(m.emission_texture.get_width() - 66) < 3 and m.resource_name.right(8) in ["00f_713d", "01d_7d7c", "00f_723a", "01e_75bd"]: p.gradins = 1.0
	if k == "arbre": p.sorte = Matieres.arbre(bati, m.resource_name)
	if k == "decor" and not p.has("gradins"): var f := Matieres.de(bati, m.resource_name); p.fine = float(f[0]); p.maille = f[1]; p.vigueur = f[2]
	for q in p: s.set_shader_parameter(q, p[q])
	return s

func image(nom: String) -> ImageTexture:
	var i := Image.new(); var o := Circuit.lire(nom)
	if o[0] == 82: i.load_webp_from_buffer(o)
	else: i.load_png_from_buffer(o)
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)

func fond(l: String) -> void:
	if not Circuit.existe(l + "_herbe.png"): l = "speedway"
	var p := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(1386.4, 1386.4); p.mesh = q
	var m := ShaderMaterial.new(); m.shader = load("res://fond.gdshader")
	m.set_shader_parameter("img", image(l + "_herbe.png")); m.set_shader_parameter("terre", 1 if l == "cactus" else 0); p.material_override = m
	p.position.y = -0.06; decor.add_child(p)

func camera(l: String) -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + l + ".json"))
	var c = j.C

	cam.transform = vue_jeu(c, Vector3(j.pos[0], j.pos[1], j.pos[2]))
	cam.fov = rad_to_deg(2.0 * atan(128.0 / 386.0 / 1.1765)); cam.far = 1500.0; cam.near = 0.1
	var av := -cam.basis.z; av.y = 0; av = av.normalized()
	var o := Vector3(cam.position.x, 0, cam.position.z) + av * 5.0
	if args.has("arriere"):
		var p := voitures[0].global_position; var dv := -voitures[0].global_basis.y.normalized()
		cam.look_at_from_position(p - dv * 13.0 + Vector3(0, 4.2, 0) + dv.cross(Vector3.UP) * 3.0, p + dv * 16.0 + Vector3(0, 0.8, 0)); cam.fov = 55
	if args.has("ciel"):
		var p := voitures[0].global_position; cam.look_at_from_position(p + Vector3(-34, 26, 34), p + Vector3(12, 0, -8)); cam.fov = 55
	if args.has("bas"):
		cam.look_at_from_position(o + Vector3(0, 1.5, 0) - av.cross(Vector3.UP), o + av * 24.0 + Vector3(0, 0.6, 0)); cam.fov = 46
	if args.has("stands"):
		cam.look_at_from_position(Vector3(-20, 6, 62), Vector3(38, 5, 86)); cam.fov = 55
	if args.has("roue"):
		var q := voitures[3].global_transform; cam.look_at_from_position(q * Vector3(-3.4, -2.6, -1.1), q * Vector3(0.0, -0.3, -0.5)); cam.fov = 48
	if args.has("cul"):
		var q := voitures[int(OS.get_environment("DD_K"))].global_transform; cam.look_at_from_position(q * Vector3(1.9, 3.9, -1.1), q * Vector3(0.0, 1.0, -0.5)); cam.fov = 48
	if OS.get_environment("DD_CHOC") != "":
		var v := voitures[int(OS.get_environment("DD_K"))]; var b := v.som.duplicate()
		for i in range(32, b.size()):
			var a := clampf(1.0 - b[i].distance_to(Vector3(-170, 470, 110)) / 330.0, 0, 1); b[i] += Vector3(70, -75, 8) * a * maxf(1.0, float(OS.get_environment("DD_CHOC")))
			if OS.get_environment("DD_PORTE") != "": a = clampf(1.0 - b[i].distance_to(Vector3(-181, -3, 118)) / 260.0, 0, 1); b[i] += Vector3(45, 0, 0) * a
			a = clampf(1.0 - b[i].distance_to(Vector3(170, -500, 100)) / 300.0, 0, 1); b[i] += Vector3(-45, 60, 14) * a
		v.neuve = false; v.bosseler(b); v.bosseler(b)
		for i in 150: debris.image(1.0 / 60.0)
	if args.has("marques"):
		var v := voitures[int(OS.get_environment("DD_K"))]; var t := v.global_transform
		for q in [[Vector3(-0.8, -1.7, -0.5), Vector3(0.8, 0.5, 0), 11.0], [Vector3(-0.86, 0.5, -0.5), Vector3(1, 0, 0), 9.0], [Vector3(0.4, 2.2, -0.5), Vector3(0, -1, 0), 10.0], [Vector3(0.86, -1.2, -0.45), Vector3(-1, 0.1, 0), 8.0], [Vector3(0.2, -2.3, -0.5), Vector3(0, 1, 0), 9.0]]: v.marquer(t * q[0], t.basis * q[1], q[2])
		v.crasse = 0.7; v.envoyer(); for pj in 3: v.entrouvrir(pj)
		for i in 60: v.battre(14.0, 2.0, 0.016)
	if args.has("boum"):
		Engine.time_scale = 0.05
		var v := voitures[int(OS.get_environment("DD_K"))]; fx.exploser(v.global_position + Vector3(0, 0.8, 0)); fx.gerbe(v.global_position + Vector3(2, 0.3, 0), Vector3.RIGHT, 1.0); fx.paille(v.global_position + Vector3(-3, 0, 0)); fx.racler(1, v.global_position + Vector3(3, 0.1, 1), Vector3(9, 0, 0), 9.0)
	if args.has("av"):
		var q := voitures[int(OS.get_environment("DD_K"))].global_transform; cam.look_at_from_position(q * Vector3(-2.4, -3.7, -1.25), q * Vector3(0.0, -0.7, -0.5)); cam.fov = 48
	if args.has("haut"):
		var q := voitures[int(OS.get_environment("DD_K"))].global_transform; cam.look_at_from_position(q * Vector3(-1.9, -4.2, -3.4), q * Vector3(0.0, -0.9, -0.5)); cam.fov = 48
	if args.has("gens"):
		var q = null
		for g in vivant.gens: if g[1] == OS.get_environment("DD_G"): q = g; break
		q[2] = 0.6; cam.look_at_from_position(q[0] + Vector3(-1.6, 1.9, -3.2), q[0] + Vector3(0.1, 1.35, 0)); cam.fov = 45
	vivant.ola = PI
	for i in 20: vivant.image(0.05, cam.global_transform, voitures)
	if args.has("cul3"):
		var q := voitures[3].global_transform; cam.look_at_from_position(q * Vector3(2.6, 4.2, -1.3), q * Vector3(0.0, 0.6, -0.5)); cam.fov = 48
	if args.has("planche"): planche()
	if args.has("options"): options = Options.new(); add_child(options); options.ouvrir(); options.ici = 4
	if args.has("fume"): fumer.call_deferred()
	if args.has("peloton"):
		cam.look_at_from_position(Vector3(57.5, 1.0, 62.0), Vector3(71, 0.9, 66.3)); cam.fov = 50
	if args.has("face"):
		cam.look_at_from_position(Vector3(79.5, 1.3, 66.6), Vector3(62, 0.9, 66.4)); cam.fov = 45
	if args.has("pneus"):
		var c0 := abords.pneus[3].global_position; var t := (abords.pneus[7].global_position - abords.pneus[0].global_position); t.y = 0; t = t.normalized(); var nn := t.cross(Vector3.UP); if not abords.piste.has(Abords.cle((c0 + nn * 4.0).x, (c0 + nn * 4.0).z)): nn = -nn
		cam.look_at_from_position(c0 + nn * 4.5 + t * 5.5 + Vector3(0, 1.9, 0), c0 + Vector3(0, 0.4, 0)); cam.fov = 50; var B := Basis(nn, -t, Vector3.DOWN)
		for i in 48:
			voitures[0].global_transform = Transform3D(B, c0 + nn * 0.5 + t * lerpf(-9.0, -2.2 if not args.has("avant") else -9.0, minf(i / 22.0, 1.0)) * Vector3(1, 0, 1)); debris.suivre(voitures); await get_tree().physics_frame
	if args.has("mur"):
		cam.look_at_from_position(Vector3(75, 2.6, 71.5), Vector3(92, 0.2, 58)); cam.fov = 55
	if args.has("helico"):
		cam.look_at_from_position(Vector3(66, 17, 22), Vector3(82, 0, 62)); cam.fov = 48

func lumiere() -> void:
	soleil.light_angular_distance = 0.5; soleil.shadow_enabled = true; soleil.shadow_bias = 0.04; soleil.shadow_normal_bias = 1.2
	soleil.directional_shadow_max_distance = 170.0; soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	soleil.directional_shadow_blend_splits = true; add_child(soleil)
	appoint.light_specular = 0.25; appoint.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(appoint)
	var env := WorldEnvironment.new(); env.environment = e
	ciel.shader = load("res://ciel.gdshader")
	var sky := Sky.new(); sky.sky_material = ciel; sky.radiance_size = Sky.RADIANCE_SIZE_256
	e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 1.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 1.0; e.tonemap_white = 7.0
	e.ssao_radius = 1.4; e.ssao_intensity = 2.2; e.ssil_radius = 5.0; e.ssil_intensity = 1.2
	e.ssr_max_steps = 64; e.ssr_fade_in = 0.1
	e.glow_enabled = true; e.glow_intensity = 0.55; e.glow_bloom = 0.03; e.glow_hdr_threshold = 1.0; e.glow_hdr_luminance_cap = 3.5; e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.fog_enabled = true; e.fog_density = 0.0009; e.fog_sun_scatter = 0.12; e.fog_sky_affect = 0.0
	e.volumetric_fog_density = 0.0022; e.volumetric_fog_anisotropy = 0.7; e.volumetric_fog_length = 120.0; e.volumetric_fog_ambient_inject = 0.2
	e.volumetric_fog_sky_affect = 0.0
	e.adjustment_enabled = true; e.adjustment_saturation = 1.04; e.adjustment_contrast = 1.03
	add_child(env)

func teinte_sol(l: String) -> Color:
	var im: Image = image((l if Circuit.existe(l + "_herbe.png") else "speedway") + "_herbe.png").get_image()
	if im.is_compressed(): im.decompress()
	im = im.duplicate(); im.convert(Image.FORMAT_RGB8); im.generate_mipmaps(); im.resize(1, 1, Image.INTERPOLATE_TRILINEAR); return im.get_pixel(0, 0)

var lampadaires: Array[Vector3] = []
func sondes() -> void:
	var pts: Array[Vector3] = []; lampadaires = []
	for n in decor.find_children("sol_*", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count():
			if not n.mesh.surface_get_material(i).resource_name.begins_with("bitume"): continue
			var p: Vector3 = n.global_transform * n.mesh.get_aabb().get_center(); p.y += 2.0; var loin := true
			for q in pts: loin = loin and q.distance_to(p) > 38.0
			if loin and pts.size() < 24: pts.append(p)
	if AMBIANCE[lieu].has("lampes"):
		for p in pts:
			var o := OmniLight3D.new(); o.position = p + Vector3(0, 8, 0); o.light_color = Color(1.0, 0.86, 0.66); o.light_energy = 9.0
			o.omni_range = 34.0; o.omni_attenuation = 1.2; lampadaires.append(o.position); o.light_specular = 0.7; o.light_volumetric_fog_energy = 0.5; decor.add_child(o)
	pts_sondes = pts
var pts_sondes: Array[Vector3] = []
func refleter(l: String) -> void:
	aff.sombre = true; var vs := DisplayServer.window_get_vsync_mode(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); var t := Time.get_ticks_msec(); var d := 0
	while d < 1000: aff.attente(l, 0.92 + 0.07 * d / 1000.0); await get_tree().process_frame; d = Time.get_ticks_msec() - t
	DisplayServer.window_set_vsync_mode(vs); aff.sombre = false; await etape(l, 0.99); await etape(l, 1.0)
func capter() -> void:
	for q in [scene_lieu, objets] + decor.get_children().filter(func(x): return x is MeshInstance3D or x is MultiMeshInstance3D):
		for n in [q] + q.find_children("*", "GeometryInstance3D", true, false): if n is GeometryInstance3D and not n is GPUParticles3D: n.layers |= 16
	var pts := pts_sondes; pts_sondes = []
	for p in pts:
		var s := ReflectionProbe.new(); s.position = p; s.size = Vector3(56, 26, 56); s.max_distance = 300.0
		s.blend_distance = 12.0; s.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; s.update_mode = ReflectionProbe.UPDATE_ONCE
		s.enable_shadows = false; s.intensity = 0.9; s.cull_mask = 16; decor.add_child(s)


func regler(n: int) -> void:
	qualite = n; var v := get_viewport(); var k := n - 1
	e.ssao_enabled = n >= 3; e.ssr_enabled = n >= 4; e.ssil_enabled = n >= 4; e.volumetric_fog_enabled = n >= 3
	RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096, 8192][k], true)
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if n >= 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; soleil.directional_shadow_max_distance = [80.0, 95.0, 140.0, 170.0][k]; soleil.directional_shadow_blend_splits = n >= 4
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][k])

	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; v.use_taa = n >= 4; v.msaa_3d = Viewport.MSAA_2X if n <= 3 else Viewport.MSAA_DISABLED; v.fsr_sharpness = 0.0; v.texture_mipmap_bias = -0.5
	v.scaling_3d_scale = clampf([800.0, 1008.0, 1080.0 if auto else 1296.0, 1440.0][k] / maxf(v.get_visible_rect().size.y, 1.0), 0.35, 1.0)
	finesse()
	if args.has("msaa"): v.use_taa = false; v.msaa_3d = Viewport.MSAA_4X

func tirer() -> void:
	regler(1); auto = false
	for i in (int(OS.get_environment("DD_N")) if OS.get_environment("DD_N") != "" else 6):
		await get_tree().create_timer(float(OS.get_environment("DD_T")) if OS.get_environment("DD_T") != "" else 8.0).timeout; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("DD_PHOTO") + "/tir%d.png" % i)
		print("dessins ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objets ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " calcul ", script_t / maxi(note_n, 1), " prep ", RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())); print("tir ", i, " course ", en_course, " images recues ", images, " pas ", int(pas), " ", chronos, " ips ", Engine.get_frames_per_second(), " regime ", int(voitures[0].moteur.regime) if voitures.size() else 0, " v ", voitures[0].moteur.v if voitures.size() else 0.0)
	get_tree().quit()

func photo() -> void:
	var n := 45
	if OS.get_environment("DD_LUM") != "": DirAccess.make_dir_recursive_absolute(Circuit.dossier()); await eclairer(lieu, func(_f: float): pass, float(OS.get_environment("DD_LUM")))
	for a in args:
		if a.begins_with("q"): regler(int(a.substr(1)))
		if a.begins_with("n"): n = int(a.substr(1))
	for i in n: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("DD_PHOTO") + "/" + args[args.size() - 1] + ".png")
	get_tree().quit()

func aide() -> void:
	var c := CanvasLayer.new(); add_child(c); c.add_child(texte)
	texte.position = Vector2(16, 12); texte.add_theme_font_size_override("font_size", 18)
	texte.add_theme_color_override("font_outline_color", Color.BLACK); texte.add_theme_constant_override("outline_size", 6)

func _process(dt: float) -> void:
	var tc := Time.get_ticks_usec()
	if direct: jeu.sourd = options != null and options.visible; jeu.clavier(en_course); noter(dt); animer(dt); script_t += Time.get_ticks_usec() - tc; vitesse(dt); return
	if args.size() or accueil or lieu == "": return
	chrono += dt
	var ips := Engine.get_frames_per_second()
	texte.text = NOMS[lieu] + "   %d images/s   qualite %d %s   |   1 fluide  2 beau  3 tres beau  4 maximum  0 auto   |   Page haut/bas : circuit   |   clic droit + souris, ZQSD, E/A, Maj   |   F11 plein ecran   Echap quitter" % [ips, qualite, "(auto)" if auto else ""]
	vitesse(dt)
	var d := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): d.z -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): d.z += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): d.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): d.x += 1
	if Input.is_physical_key_pressed(KEY_E): d.y += 1
	if Input.is_physical_key_pressed(KEY_Q): d.y -= 1
	cam.position += cam.basis * d * dt * (45.0 if Input.is_key_pressed(KEY_SHIFT) else 12.0)
	cam.position.y = maxf(cam.position.y, 0.4)

var carnet := ""
var note_t := 0.0
var script_t := 0.0
var note_n := 0
var note_m := 0
var pire := 0.0
var reel := 0
var compil := 0
func arret() -> void:
	var t := Time.get_ticks_usec(); var d := (t - reel) / 1000 if reel else 0; reel = t
	var c := 0
	for k in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]: c += int(Performance.get_monitor(k))
	pire = maxf(pire, d / 1000.0)
	if d > 70 and direct and carnet.length() < 60000: carnet += "%s  ARRET %d ms (%s%s), %d effets prepares\n" % [Time.get_time_string_from_system(), d, lieu if en_course else "menu", ", prechauffage" if aff and aff.garde else "", c - compil]
	compil = c
func noter(dt: float) -> void:
	arret()
	note_t += dt; note_n += 1
	if note_t < 10.0: return
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	carnet += "%s  %-10s qualite %d (%d lignes)  %.0f images/s (pire %.0f ms)  jeu %.1f/s | calcul %.1f ms  preparation %.1f ms  carte %.1f ms  dessins %d  triangles %d k\n" % [Time.get_time_string_from_system(), lieu if en_course else "menu", qualite, int(get_viewport().scaling_3d_scale * get_viewport().get_visible_rect().size.y), note_n / note_t, pire * 1000.0, (images - note_m) / note_t,
		script_t / note_n / 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(vp), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0]
	script_t = 0.0
	note_t = 0.0; note_n = 0; note_m = images; pire = 0.0
	var f := FileAccess.open(OS.get_executable_path().get_base_dir() + "/vitesse.txt", FileAccess.WRITE)
	if f: f.store_string("%s, ecran %s\n%s" % [RenderingServer.get_video_adapter_name(), get_viewport().get_visible_rect().size, carnet]); f.close()

const LIGNES := [720.0, 756.0, 792.0, 828.0, 864.0, 900.0, 936.0, 972.0, 1008.0, 1044.0, 1080.0, 1134.0, 1188.0, 1242.0, 1296.0, 1368.0, 1440.0, 1530.0, 1620.0]
var cran := 8
var calme := 0.0
var carte_ms := 0.0
func vitesse(dt: float) -> void:
	if direct: chrono = chrono + dt if en_course else 0.0; Engine.max_fps = 30 if en_course and Reglages.v.ips == 30 and OS.get_environment("DD_BANC") == "" else 0
	if not auto or args.has("mesure") or original or Reglages.v.lignes > 0: return
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	var g := RenderingServer.viewport_get_measured_render_time_gpu(vp); carte_ms = lerpf(carte_ms, g, 0.06) if g > 0.0 else carte_ms
	if chrono < 2.0 or aff.garde: return
	lent += dt
	if lent < 1.5: return
	var i := Engine.get_frames_per_second(); var n := cran
	calme = maxf(0.0, calme - lent)
	var c: int = Reglages.v.ips; var b := 26.0 if c == 30 else 14.6
	if carte_ms > b or (i < c - 2 and carte_ms > b * 0.79): n -= 4 if carte_ms > b * 1.23 else 2 if carte_ms > b * 1.06 else 1; calme = 9.0
	elif i >= c - 1 and calme <= 0.0 and n < LIGNES.size() - 1 and carte_ms * pow(LIGNES[n + 1] / LIGNES[n], 1.4) < b * 0.95: n += 1
	if c == 30 and qualite == 3 and n < 5 and e.volumetric_fog_enabled: e.volumetric_fog_enabled = false; n = 5; calme = 3.0
	n = clampi(n, 0, LIGNES.size() - 1); lent = 0.0
	if n == cran: return
	cran = n; get_viewport().scaling_3d_scale = clampf(LIGNES[cran] / maxf(get_viewport().get_visible_rect().size.y, 1.0), 0.33, 1.0)

func dire_ecran(t: String) -> void:
	if not texte.is_inside_tree(): aide(); texte.get_parent().layer = 9; texte.add_theme_font_size_override("font_size", int(get_viewport().get_visible_rect().size.y / 32.0))
	texte.text = t; texte.visible = true; get_tree().create_timer(2.5).timeout.connect(func(): if texte.text == t: texte.visible = false)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if ev.pressed else Input.MOUSE_MODE_VISIBLE
	elif ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam.rotation.y -= ev.relative.x * 0.003
		cam.rotation.x = clampf(cam.rotation.x - ev.relative.y * 0.003, -1.4, 1.4)
	elif ev is InputEventJoypadButton and direct and ev.button_index in [JOY_BUTTON_BACK, JOY_BUTTON_START]: accord(ev)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE: get_tree().quit()
		if direct and ev.keycode == KEY_F1: reglages()
		if direct and ev.keycode == KEY_O: basculer_original()
		if ev.keycode == KEY_F10: aff.etire = not aff.etire
		if ev.keycode == KEY_T: brut = not brut; aff.brut = brut; aff.vue = -1; RenderingServer.global_shader_parameter_set("lisse", 0.0 if brut else 1.0)
		if ev.keycode == KEY_V:
			Reglages.v.voitures = "origine" if Reglages.v.voitures == "nouvelles" else "nouvelles"
			for v in voitures: if v.faces.size(): v.modele(v.faces, mem, relief)
		if direct and ev.keycode in [KEY_PAGEDOWN, KEY_PAGEUP]: return
		if ev.keycode == KEY_PAGEDOWN: charger(LIEUX[(LIEUX.find(lieu) + 1) % 6])
		if ev.keycode == KEY_PAGEUP: charger(LIEUX[(LIEUX.find(lieu) + 5) % 6])
		if ev.keycode == KEY_F11:
			var f := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if f else DisplayServer.WINDOW_MODE_FULLSCREEN)
		if direct and ev.keycode in [KEY_E, KEY_A]: return
		for n in 4:
			if ev.physical_keycode == KEY_1 + n or ev.keycode == KEY_KP_1 + n: auto = false; regler(n + 1)
		if ev.keycode == KEY_J and speaker: dire_ecran(speaker.basculer())
		if ev.physical_keycode == KEY_0 or ev.keycode == KEY_KP_0: auto = true; chrono = 0.0; cran = 8; regler(normale())


func mesurer() -> void:
	var ou := OS.get_executable_path().get_base_dir() + "/"; auto = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().create_timer(5.0).timeout
	var v := get_viewport(); var r := "%s  ecran %s\n" % [RenderingServer.get_video_adapter_name(), v.get_visible_rect().size]; RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	var cars := func(o: bool): for c in voitures: c.visible = o
	var arbres := func(o: bool): for n in decor.find_children("arbre*", "MeshInstance3D", true, false): n.visible = o
	var dec := func(o: bool): for n in decor.find_children("decor*", "MeshInstance3D", true, false): n.visible = o
	var so := func(o: bool): for n in decor.find_children("sol*", "MeshInstance3D", true, false): n.visible = o
	var pr := func(o: bool): for n in decor.find_children("*", "ReflectionProbe", true, false): n.visible = o
	var essais := [["base", func(o): pass], ["sans FSR", func(o): v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if o else Viewport.SCALING_3D_MODE_BILINEAR], ["sans TAA", func(o): v.use_taa = o], ["avec flou de vitesse", func(o): fx.ecran.visible = not o; fx.ecran.material.set_shader_parameter("force", 0.6)],
		["sans halo", func(o): e.glow_enabled = o], ["sans ombres", func(o): soleil.shadow_enabled = o], ["sans reglage couleur", func(o): e.adjustment_enabled = o], ["sans brouillard", func(o): e.fog_enabled = o], ["sans sondes", pr],
		["sans voitures", cars], ["sans personnages", func(o): vivant.visible = o], ["sans arbres", arbres], ["sans decor", dec], ["sans sol", so], ["textures d'origine", func(o): RenderingServer.global_shader_parameter_set("lisse", 1.0 if o else 0.0)]]
	for q in [1, 2, 3, 4]:
		regler(q); r += "--- qualite %d, echelle %.2f\n" % [q, v.scaling_3d_scale]
		var liste := essais.duplicate()
		if q >= 3: liste.append(["sans SSAO", func(o): e.ssao_enabled = o])
		if q >= 4: liste.append_array([["sans SSR", func(o): e.ssr_enabled = o], ["sans SSIL", func(o): e.ssil_enabled = o], ["sans brume", func(o): e.volumetric_fog_enabled = o]])
		for t in liste:
			t[1].call(false); vol(0.35); var g := 0.0; var n := 0; var t0 := 0
			for i in 34:
				await get_tree().process_frame
				if i == 10: t0 = Time.get_ticks_usec()
				if i >= 10: g += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid()); n += 1
			r += "%-22s carte %5.1f ms   image %5.1f ms\n" % [t[0], g / n, (Time.get_ticks_usec() - t0) / 1000.0 / (n - 1)]; t[1].call(true)
	var f := FileAccess.open(ou + "mesure.txt", FileAccess.WRITE); f.store_string(r); f.close(); get_tree().quit()

func vol(t: float) -> void:
	var a := lerpf(1.75, 0.35, t); var c := Vector3(62, 0, 12)
	var p := c + Vector3(cos(a) * 38.0, 2.2, sin(a) * 52.0); var b := a - 0.35
	cam.look_at_from_position(p, c + Vector3(cos(b) * 38.0, 1.4, sin(b) * 52.0)); cam.fov = 50

func planche() -> void:
	var vue := OS.get_environment("DD_VUE"); var o := Vector3(0, 300, 0); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 13.0; cam.far = 200.0
	for k in voitures.size():
		var B := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
		var r := {"cote": Basis(Vector3.UP, -PI / 2.0), "cote2": Basis(Vector3.UP, PI / 2.0), "dessus": Basis(Vector3.RIGHT, PI / 2.0), "avant": Basis(Vector3.UP, PI), "arriere": Basis.IDENTITY}.get(vue, Basis(Vector3.RIGHT, 0.45) * Basis(Vector3.UP, PI * 0.8)) as Basis
		voitures[k].visible = true; voitures[k].global_transform = Transform3D(r * B, o + Vector3((k % 4 - 1.5) * 5.6, (2 - k / 4) * 2.5, 0))
	cam.look_at_from_position(o + Vector3(0, 0, 30), o); soleil.look_at_from_position(Vector3.ZERO, Vector3(-0.4, -0.7, -0.8)); vivant.visible = false

func fumer() -> void:
	for i in 400:
		for k in 3:
			var v := voitures[[0, 3, 5][k]]; var t := v.global_transform; if not fx.pneus.has(v.numero): fx.voiture(v.numero, v, 2)
			var P: Array = fx.pneus[v.numero]; fx.etats[v.numero] = [Vector3.ZERO, v]
			P[0].emitting = k != 1; P[0].amount_ratio = 1.0; P[0].process_material.color = Color(fx.teinte, 0.22 * Effets.dose()); P[1].emitting = k > 0; P[1].amount_ratio = 1.0; var n := 0.8 if k == 1 else 0.06; P[1].process_material.color = Color(n, n, n, (0.16 if k == 1 else 0.42) * Effets.dose()); P[2].emitting = k == 2; P[2].amount_ratio = 1.0
		if i % 12 == 5: var w := voitures[3].global_transform; fx.gerbe(w * Vector3(-0.8, -1.6, -0.5), w.basis * Vector3(-1, -0.3, 0), 0.8)
		fx.image(1.0 / 60.0, 0.0, 2); await get_tree().process_frame
