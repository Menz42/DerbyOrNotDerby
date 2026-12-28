extends Node3D
# Derby or Not Derby : modeles et textures d'origine, nouvelle lumiere.
# Lancer avec F5. Clic droit + souris, ZQSD, Maj, E/A. Touches 1 2 3 : qualite. 0 : automatique.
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
var relief := true            # roues et details en relief (touche V : voitures d'origine)
var nuit := false
const LIEUX := ["speedway", "crossover", "ocean", "cactus", "city", "bowl"]
const NOMS := {speedway = "Speedway", crossover = "Crossover", ocean = "Ocean Drive", cactus = "Cactus Creek", city = "City Heat", bowl = "The Bowl"}
# soleil : direction, couleur, force ; amb : force du ciel ; horizon : hauteur de l'horizon dans l'image du ciel
const AMBIANCE := {
	speedway = {dir = Vector3(0.62, -0.50, 0.48), sol = Color(1.0, 0.89, 0.74), force = 2.5, amb = 1.7, ap = 0.42, brume = Color(0.80, 0.80, 0.78), haut = Color(0.040, 0.125, 0.40), hz = 1.0},
	crossover = {dir = Vector3(-0.70, -0.30, 0.55), sol = Color(1.0, 0.56, 0.30), force = 2.6, amb = 2.4, ap = 0.55, brume = Color(0.55, 0.33, 0.33), haut = Color(0.030, 0.012, 0.045), hz = 1.0},
	ocean = {dir = Vector3(-0.45, -0.72, -0.50), sol = Color(1.0, 0.95, 0.86), force = 2.6, amb = 1.5, ap = 0.35, brume = Color(0.72, 0.82, 0.88), haut = Color(0.20, 0.38, 0.58), hz = 0.682},
	cactus = {dir = Vector3(0.60, -0.26, -0.72), sol = Color(1.0, 0.66, 0.42), force = 2.7, amb = 1.0, fixe = Color(0.62, 0.48, 0.46), ap = 0.55, brume = Color(0.42, 0.16, 0.07), poussiere = Color(0.72, 0.50, 0.38), haut = Color(0.012, 0.002, 0.002), hz = 0.683, phares = true},
	city = {dir = Vector3(0.40, -0.70, 0.55), sol = Color(0.72, 0.80, 1.0), force = 0.75, amb = 1.0, fixe = Color(0.42, 0.44, 0.54), ap = 0.25, lampes = true, brume = Color(0.05, 0.06, 0.09), haut = Color(0.002, 0.002, 0.005), hz = 1.0, phares = true},
	bowl = {dir = Vector3(0.50, -0.74, -0.40), sol = Color(1.0, 0.95, 0.84), force = 2.4, amb = 1.7, ap = 0.40, brume = Color(0.75, 0.80, 0.86), haut = Color(0.13, 0.34, 0.58), hz = 1.0}}
var qualite := 2
var auto := true
var brut := false
var chrono := 0.0
var lent := 0.0

func _init() -> void:      # matieres fines partagees par tous les decors
	for n in ["bruit", "grain_bitume", "grain_beton", "grain_herbe", "grand", "foule"]:
		var t := image(n + ".png"); grains.append(t)
		RenderingServer.global_shader_parameter_add("bruit_tex" if n == "bruit" else n, RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, t)
		if n in ["grain_bitume", "grain_herbe"]: RenderingServer.global_shader_parameter_add(n + "_l", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, t)
var grains: Array = []

func _ready() -> void:
	add_child(cam); lumiere(); regler(2); fx = Effets.new(); add_child(fx)
	Reglages.lire(); var tout_droit := Reglages.arguments(args) and not get_tree().root.has_meta("message")
	if Reglages.ephemere: args = PackedStringArray()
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
		for i in n.mesh.get_surface_count():
			var m: StandardMaterial3D = n.mesh.surface_get_material(i)
			if m == null: continue
			if not faits.has(m): faits[m] = matiere(m)
			n.set_surface_override_material(i, faits[m])
	return sc

var pret := {}                # circuit prepare pendant l'ecran de chargement
func preparer(l: String) -> void:      # d'un coup, image fixe a l'ecran : une fraction de seconde, invisible
	if l == lieu or pret.has(l) or not Circuit.pret(l): return
	for k in pret: pret[k].free()
	var t := Time.get_ticks_msec(); pret.clear(); pret[l] = modele(l); carnet += "%s prepare en %d ms\n" % [l, Time.get_ticks_msec() - t]

var fx: Effets
func charger(l: String) -> void:
	if decor: decor.queue_free()
	var scene: Node3D
	if pret.has(l): scene = pret[l]; pret.erase(l)
	else: scene = modele(l)
	if not direct: fines_locales(l)
	lieu = l; decor = Node3D.new(); add_child(decor); voitures.clear(); fx.vider(); fx.teinte = AMBIANCE[l].get("poussiere", Color(0.78, 0.78, 0.80))
	var a: Dictionary = AMBIANCE[l]; nuit = a.get("phares", false)
	soleil.look_at_from_position(Vector3.ZERO, a.dir); soleil.light_color = a.sol; soleil.light_energy = a.force
	appoint.look_at_from_position(Vector3.ZERO, Vector3(-a.dir.x, -0.35, -a.dir.z)); appoint.light_energy = a.ap
	appoint.light_color = Color(0.70, 0.82, 1.0) if not nuit else Color(0.75, 0.72, 0.85)
	ciel.set_shader_parameter("img", image(l + "_ciel.png")); ciel.set_shader_parameter("haut", Vector3(a.haut.r, a.haut.g, a.haut.b))
	ciel.set_shader_parameter("horizon", a.hz); ciel.set_shader_parameter("astre", 0.15 if l == "city" else 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if a.has("fixe") else Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = a.get("fixe", Color.WHITE); e.ambient_light_energy = a.amb; e.fog_light_color = a.brume; e.volumetric_fog_albedo = a.brume.lightened(0.3)
	var sv: Vector3 = -a.dir.normalized(); var sc: Color = a.sol; RenderingServer.global_shader_parameter_set("soleil_dir", sv); RenderingServer.global_shader_parameter_set("soleil_col", Vector3(sc.r, sc.g, sc.b) * a.force)
	var ac: Color = a.get("fixe", Color(0.42, 0.50, 0.62)); var am: Vector3 = Vector3(ac.r, ac.g, ac.b) * float(a.amb); var br: Color = a.brume.srgb_to_linear()
	RenderingServer.global_shader_parameter_set("amb_col", am); RenderingServer.global_shader_parameter_set("loin_col", Vector3(br.r, br.g, br.b))
	decor.add_child(scene)
	for k in 20:
		var n := Voiture.new(); n.numero = k; n.nuit = nuit; n.visible = false; decor.add_child(n); voitures.append(n); n.heurt.connect(etincelles); n.tombe.connect(tomber)
		if nuit: phares(n)
	if not direct: lire(etat(l))
	fond(l); sondes(); vivant = Vivant.new(); decor.add_child(vivant); vivant.installer(l, nuit)
	if not direct: camera(l)

# --- messages du jeu (dd_link_plugin.c) ; le meme format sert aux scenes arretees ---
var direct := false
func fines_locales(l: String) -> void:      # res://data/<lieu>_fin.bin : [cle, image webp]
	if not FileAccess.file_exists("res://data/" + l + "_fin.bin"): return
	var f := FileAccess.open("res://data/" + l + "_fin.bin", FileAccess.READ)
	while f.get_position() < f.get_length():
		var w := f.get_32(); var h := f.get_32(); var k := f.get_64(); var im := Image.new(); im.load_webp_from_buffer(f.get_buffer(f.get_32())); im.convert(Image.FORMAT_RGBA8); mem.hors_ligne[[Vector2i(w, h), k]] = im

func demandes_ecrire() -> void:      # essai : liste des textures a preparer (outil fin.py)
	var f := FileAccess.open(OS.get_environment("DD_PHOTO") + "/" + lieu + ".demandes", FileAccess.WRITE)
	for q in mem.demandes: var im: Image = q[1]; im.clear_mipmaps(); f.store_32(q[0][0].x); f.store_32(q[0][0].y); f.store_64(q[0][1]); f.store_buffer(im.get_data())
	f.close(); get_tree().quit()

func etat(l: String) -> PackedByteArray:
	var b := FileAccess.get_file_as_bytes("res://data/" + l + "_etat.bin")
	return b.slice(4).decompress(b.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)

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
			"MOTE":      # le V8 du joueur, synthetise par le jeu : flammes calees sur les petarades
				var e2 := voitures[0].moteur if voitures.size() else null
				if e2 and d.decode_u32(p + 16) == 1:
					e2.pilote = true; e2.regime = d.decode_float(p); e2.gaz = d.decode_float(p + 4)
					var c := d.decode_u32(p + 20)
					if c != e2.coups: e2.flamme = clampf(d.decode_float(p + 8), 0.5, 1.0); e2.coups = c
			"VOIX":
				if speaker: for i in n / 4: speaker.du_jeu(d.decode_u32(p + 4 * i))
			"RANG":
				if speaker and en_course: var r := []; for i in 20: r.append(d.decode_u16(p + 2 * i)); speaker.classement(r)
			"PRIM":
				if en_course:
					aff.course(d, p, n)
					if speaker: speaker.tableau(aff.tour, aff.tours, aff.points)
			"FUME": if en_course: fumee(d, p, n)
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
	if k >= voitures.size(): return      # circuit pas encore construit
	if direct:
		voitures[k].viser(t)
		if en_course: fx.voiture(k, voitures[k], qualite)
	else: voitures[k].transform = t; voitures[k].cible_t = t; voitures[k].avant_t = t; voitures[k].visible = true

# --- en direct ---
const MORCEAUX := {68: "speedway", 59: "crossover", 102: "ocean", 112: "cactus", 86: "city", 27: "bowl"}      # nombre de morceaux de piste
var aff: Affichage
var jeu := Liaison.new()
var en_course := false
var recu := 0            # heure de la derniere image du jeu
var pas := 40000.0       # duree d'une image du jeu, en microsecondes
var cam_a := Transform3D()
var cam_b := Transform3D()
var images := 0

var accueil: Accueil
var original := false      # touche O : le jeu de 1995, image et son
var retour := false
var original_reglage := []
func ouvrir_accueil(m: String) -> void:
	accueil = Accueil.new(); accueil.message = m; accueil.lancer.connect(partir); add_child(accueil)
func partir(exe: String) -> void:
	accueil.queue_free(); accueil = null; aff = Affichage.new(mem); add_child(aff); aff.attente("", 0.0); depart_exe = exe; demarrer()
var depart_exe := ""
func brancher() -> void:      # le jeu vient de se connecter
	speaker.annoncer(); jeu.dire([4, 1 if original else 0])
func coupure() -> void:
	if images < 5 and args.is_empty(): get_tree().root.set_meta("message", "ferme"); get_tree().reload_current_scene()
	else: get_tree().quit()
func basculer_original(dit := true) -> void:
	if a_batir != "": return
	original = not original; retour = not original
	if original: original_reglage = [aff.brut, aff.etire]; aff.brut = true; aff.etire = false; en_course = false
	else: aff.brut = original_reglage[0]; aff.etire = original_reglage[1]; menu_suivant = []
	aff.vue = -1; speaker.suspendre(original); jeu.dire([4, 1 if original else 0])
	if dit: dire_ecran(Langue.t("vers_original" if original else "vers_enhanced"))
func finesse() -> void:      # resolution choisie dans le menu ; 0 : automatique
	if Reglages.v.lignes > 0: get_viewport().scaling_3d_scale = clampf(Reglages.v.lignes / maxf(get_viewport().get_visible_rect().size.y, 1.0), 0.25, 1.0)

func demarrer() -> bool:      # le jeu est a cote : on le lance et on l'affiche. Sinon, visite des circuits.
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
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE); auto = Reglages.v.qualite == 0; regler.call_deferred(2 if auto else Reglages.v.qualite)
		if essai >= 0: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	if (Reglages.v.mode == "original" and args.is_empty()) or args.has("original"): basculer_original(false)
	if essai >= 0: essayer(essai)
	if exe != "attendre": return jeu.lancer(exe, Reglages.v.disque)
	return true

func essayer(n: int) -> void:      # controle sans personne : menus, course sur le circuit n, photos, releve, fermeture
	var touche := func(k: int): jeu.pilote = 0xFFFF & ~(1 << k); await get_tree().create_timer(0.35).timeout; jeu.pilote = 0xFFFF; await get_tree().create_timer(1.1).timeout
	jeu.pilote = 0xFFFF; await get_tree().create_timer(float(OS.get_environment("DD_ATTENTE")) if OS.get_environment("DD_ATTENTE") != "" else 88.0).timeout
	await touche.call(14); await get_tree().create_timer(5.0).timeout; await touche.call(4); await touche.call(7); await touche.call(14); await get_tree().create_timer(1.5).timeout
	for i in n: await touche.call(5)
	cliche(n, "menu"); await touche.call(14); await get_tree().create_timer(1.5).timeout; await touche.call(6); await touche.call(6); await touche.call(14)
	for i in 200:
		if en_course: break
		await get_tree().create_timer(0.1).timeout
	if not en_course: carnet += "ECHEC de la navigation\n"; cliche(n, "echec"); await get_tree().create_timer(1.0).timeout; get_tree().quit()
	await get_tree().create_timer(6.0).timeout; cliche(n, "depart"); jeu.pilote = 0xFFFF & ~(1 << 14)
	for i in 3: await get_tree().create_timer(9.0).timeout; cliche(n, "course%d" % i)
	await get_tree().create_timer(4.0).timeout; var f := FileAccess.open(OS.get_executable_path().get_base_dir() + "/essai-%d.txt" % n, FileAccess.WRITE)
	if f: f.store_string(carnet + ("--- speaker\n" + speaker.journal if speaker else "")); f.close()
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); get_tree().quit()

func cliche(n: int, nom: String) -> void:
	var garde := pire
	await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.resize(1600, 900, Image.INTERPOLATE_BILINEAR); im.save_jpg(OS.get_executable_path().get_base_dir() + "/essai-%d-%s.jpg" % [n, nom], 0.88)
	for i in 4: await RenderingServer.frame_post_draw
	pire = garde      # la photo elle-meme ne compte pas

func etat_jeu(d: PackedByteArray, p: int) -> void:
	images += 1
	if original: menu_suivant = [d.decode_u32(p + 8), d.decode_u32(p + 12), d.decode_u32(p + 16), d.decode_u32(p + 20), d.decode_u32(p + 24) != 0, d.decode_u32(p + 28) != 0]; return
	var avant := en_course; en_course = d.decode_u32(p + 4) == 1 and MORCEAUX.has(d.decode_u32(p + 64))
	if avant and not en_course and speaker: speaker.arrivee()
	if not en_course and MORCEAUX.has(d.decode_u32(p + 64)): preparer(MORCEAUX[d.decode_u32(p + 64)])
	if not en_course: menu_suivant = [d.decode_u32(p + 8), d.decode_u32(p + 12), d.decode_u32(p + 16), d.decode_u32(p + 20), d.decode_u32(p + 24) != 0, d.decode_u32(p + 28) != 0]; return
	menu_suivant = []; get_viewport().disable_3d = false
	var l: String = MORCEAUX[d.decode_u32(p + 64)]
	if l != lieu:
		if not Circuit.pret(l):
			if a_batir == "": a_batir = l; jeu.dire([5]); aff.attente(l, 0.0)      # premiere visite : le jeu s'arrete et donne sa memoire
			en_course = false; return
		charger(l)
	if not avant and retour and speaker: speaker.vivant = vivant
	elif not avant and speaker: speaker.vivant = vivant; vivant.drapeau = 0; speaker.depart(l); vivant.confettis.call_deferred(voitures[0].position + cam.basis.z * -6.0, cam.basis.x * 7.0)
	retour = false
	var t := Time.get_ticks_usec(); pas = clampf(lerpf(pas, t - recu, 0.1), 30000.0, 60000.0); recu = t
	var c := []
	for i in 9: c.append(d.decode_s16(p + 32 + 2 * i) / 4096.0)
	var n := vue_jeu(c, -Vector3(d.decode_s32(p + 52), -d.decode_s32(p + 56), -d.decode_s32(p + 60)) / 220.0)
	cam_a = cam_b; cam_b = n
	if cam_a.basis.determinant() < 0.5 or cam_a.origin.distance_to(n.origin) > 5.0 or cam_a.basis.z.angle_to(n.basis.z) > 0.6: cam_a = n; cam.transform = n      # changement de vue
var menu_suivant := []
var a_batir := ""
func construire(ram: PackedByteArray) -> void:
	var c := Circuit.new(); c.avance.connect(func(f: float): aff.attente(a_batir, f)); var t := Time.get_ticks_msec()
	await c.fabriquer(ram, mem, a_batir, get_tree()); carnet += "%s fabrique en %d ms\n" % [a_batir, Time.get_ticks_msec() - t]
	if OS.get_environment("DD_FABRIQUE") != "": print("FABRIQUE ", a_batir, " ", Time.get_ticks_msec() - t, " ms ", c.mats.size(), " materiaux ", c.noeuds.size(), " objets"); get_tree().quit(); return
	a_batir = ""; aff.attente("", 1.0); jeu.dire([6])

func vue_jeu(c: Array, pos: Vector3) -> Transform3D:      # vue du jeu : x droite, y bas (etire x1,1765), z devant
	var r := Vector3(c[0], -c[1], -c[2]); var b := Vector3(c[3], -c[4], -c[5]); var f := Vector3(c[6], -c[7], -c[8])
	return Transform3D(Basis(r.normalized(), -b.normalized(), -f.normalized()).orthonormalized(), pos)

func animer(dt: float) -> void:
	if speaker: speaker.image(dt)
	if menu_suivant.size(): aff.image(menu_suivant[0], menu_suivant[1], menu_suivant[2], menu_suivant[3], menu_suivant[4], menu_suivant[5]); return
	if not en_course: return
	var f := clampf((Time.get_ticks_usec() - recu) / pas, 0.0, 1.0)
	cam.transform = cam_a.interpolate_with(cam_b, f)
	cam.fov = rad_to_deg(2.0 * atan(128.0 / 386.0 / 1.1765)); cam.far = 1500.0; cam.near = 0.1
	for v in voitures: if v.visible: v.animer(f, dt)
	vivant.image(dt, cam.global_transform, voitures); surveiller(dt)
	voler(dt); fx.image(dt, voitures[0].moteur.v, qualite)
	if fx.secousse > 0.0: cam.position += cam.basis * Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.045 * fx.secousse * fx.secousse

var arrets := {}
func surveiller(dt: float) -> void:      # une voiture tres abimee qui ne bouge plus : hors course
	if speaker == null: return
	for v in voitures:
		if not v.visible or v.numero == 0: continue
		var n: int = v.arrache.count(true); arrets[v.numero] = arrets.get(v.numero, 0.0) + dt if n >= 2 and v.cible_t.origin.distance_to(v.avant_t.origin) < 0.01 else 0.0
		if arrets[v.numero] > 3.0 and v.position.distance_to(cam.position) < 80.0: speaker.hors_course(v.numero)

var volants: Array = []      # morceaux arraches : [noeud, vitesse, rotation, age]
func tomber(v: Voiture, m: Array) -> void:
	carnet += "piece tombee : voiture %d, etat %s\n" % [v.numero, v.arrache]
	if speaker:
		var j := -1
		for i in 8: if v.arrache[i] and not v.annonce[i]: v.annonce[i] = true; j = i
		speaker.piece(v.numero, j, v.position.distance_to(cam.position))
	for q in m:
		var t: Transform3D = q.global_transform; v.remove_child(q); decor.add_child(q); q.global_transform = t
		volants.append([q, (v.cible_t.origin - v.avant_t.origin) * 18.0 + Vector3(randf_range(-1.5, 1.5), randf_range(1.5, 3.5), randf_range(-1.5, 1.5)), Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)), 0.0])

func a_plat(n: Node3D) -> Basis:      # une grande tole finit posee a plat
	var b := n.basis.orthonormalized(); var t: Vector3 = (n as MeshInstance3D).mesh.get_aabb().size if n is MeshInstance3D else Vector3(1, 1, 0); var i := 0 if t.x < t.y and t.x < t.z else 1 if t.y < t.z else 2
	var h := b[i] * signf(b[i].y + 0.001); var ax := h.cross(Vector3.UP)
	return b if ax.length() < 0.01 else Basis(ax.normalized(), h.angle_to(Vector3.UP)) * b

func voler(dt: float) -> void:
	for q in volants.duplicate():
		if not is_instance_valid(q[0]): volants.erase(q); continue
		q[3] += dt
		if q[3] > 25.0: q[0].queue_free(); volants.erase(q); continue
		if q[1] == Vector3.ZERO: continue
		q[1].y -= 9.8 * dt; q[0].position += q[1] * dt; q[0].rotate(q[2].normalized(), q[2].length() * dt)
		if q[1].y < 0.0 and q[0].position.y < 0.5 and (not q[0] is MeshInstance3D or q[0].get_child_count() == 0 and q[0].mesh is ArrayMesh): q[0].basis = q[0].basis.slerp(a_plat(q[0]), minf(1.0, dt * 9.0))
		if q[0].position.y < 0.06:
			q[0].position.y = 0.06; q[1] = Vector3(q[1].x * 0.6, -q[1].y * 0.35, q[1].z * 0.6); q[2] *= 0.5
			if q[1].length() < 0.7:
				q[1] = Vector3.ZERO
				if not q[0] is MeshInstance3D or q[0].mesh is ArrayMesh: q[0].basis = a_plat(q[0])

var _jet: ParticleProcessMaterial
var _trait: QuadMesh
var jets := 0
func etincelles(v: Voiture, ou: Vector3, force: float) -> void:
	if speaker and en_course: speaker.choc(v.numero, force, ou.distance_to(cam.position))
	if direct and voitures.size() and v == voitures[0]: fx.secousse = minf(1.0, fx.secousse + force * 6.0)
	if not direct or jets > 5 or ou.distance_to(cam.position) > 70.0: return
	if _jet == null:
		_jet = ParticleProcessMaterial.new(); _jet.direction = Vector3.UP; _jet.spread = 75.0; _jet.initial_velocity_min = 2.0; _jet.initial_velocity_max = 8.0; _jet.gravity = Vector3(0, -9.8, 0)
		_jet.particle_flag_align_y = true; _jet.scale_min = 0.5; _jet.scale_max = 1.3; var g := Gradient.new(); g.set_color(0, Color(1, 0.85, 0.5)); g.set_color(1, Color(1, 0.25, 0.03, 0)); var gt := GradientTexture1D.new(); gt.gradient = g; _jet.color_ramp = gt
		_trait = QuadMesh.new(); _trait.size = Vector2(0.018, 0.16); var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.vertex_color_use_as_albedo = true; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_color = Color(4, 4, 4); s.cull_mode = BaseMaterial3D.CULL_DISABLED; _trait.material = s
	var p := GPUParticles3D.new(); p.process_material = _jet; p.draw_pass_1 = _trait; p.amount = int(clampf(force * 300.0, 12.0, 70.0)); p.lifetime = 0.6; p.one_shot = true; p.explosiveness = 0.95
	decor.add_child(p); p.global_position = ou; p.emitting = true; jets += 1
	get_tree().create_timer(1.0).timeout.connect(func(): jets -= 1; if is_instance_valid(p): p.queue_free())

var nuages := MeshInstance3D.new()
var bris := MeshInstance3D.new()
func fumee(d: PackedByteArray, p: int, n: int) -> void:
	var m := ImmediateMesh.new(); nuages.mesh = m
	if nuages.get_parent() == null:
		add_child(nuages); var s := StandardMaterial3D.new(); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.vertex_color_use_as_albedo = true; s.cull_mode = BaseMaterial3D.CULL_DISABLED
		s.albedo_texture = fx.bouffee; s.proximity_fade_enabled = true; s.proximity_fade_distance = 0.6; s.roughness = 1.0; s.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; nuages.material_override = s
	if n < 48: return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for o in range(p, p + n, 48):
		var c := d.decode_u32(o + 16); var v := Vector3(d.decode_s32(o), d.decode_s32(o + 4) / 1.1765, d.decode_s32(o + 8)); var P := []
		for i in 4: P.append(cam_b * (Vector3(v.x + d.decode_s16(o + 24 + 4 * i), -(v.y + d.decode_s16(o + 26 + 4 * i)), -v.z) / 220.0))
		var g := Color.from_rgba8(c & 255, (c >> 8) & 255, (c >> 16) & 255); g = Color(g.r, g.g, g.b, 0.5) if g.v > 0.02 else Color(0.5, 0.5, 0.5, 0.5)
		for i in [0, 1, 2, 1, 3, 2]: m.surface_set_color(g); m.surface_set_normal(Vector3.UP); m.surface_set_uv(Vector2(i & 1, i >> 1)); m.surface_add_vertex(P[i])
	m.surface_end()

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

func phares(n: Node3D) -> void:      # avant de la voiture : +y dans le modele du jeu, donc -y ici
	var s := SpotLight3D.new(); s.light_color = Color(1.0, 0.90, 0.72); s.light_energy = 9.0; s.spot_range = 34.0; s.spot_angle = 30.0
	s.spot_attenuation = 1.1; s.light_specular = 0.6; s.distance_fade_enabled = true; s.distance_fade_begin = 55.0; s.distance_fade_length = 20.0; s.position = Vector3(0, -2.3, -0.55); n.add_child(s)
	s.look_at_from_position(s.position, Vector3(0, -14, 0.2), Vector3(0, 0, -1))

func sans_trou(t: Texture2D) -> bool: return t != null and t.get_image().detect_alpha() == Image.ALPHA_NONE

func matiere(m: StandardMaterial3D) -> ShaderMaterial:
	var s := ShaderMaterial.new(); var k := m.resource_name.get_slice("_", 0); var piste: bool = m.resource_name.ends_with("747f") or m.resource_name.ends_with("757e")
	if k == "sol" and piste: k = "bitume"
	s.shader = load("res://arbre.gdshader") if k == "arbre" else load("res://matiere_pleine.gdshader") if k in ["sol", "bitume", "muret"] or sans_trou(m.emission_texture) else load("res://matiere.gdshader")
	s.set_shader_parameter("img", m.albedo_texture); s.set_shader_parameter("orig", m.emission_texture)
	var p := {}
	match k:
		"voiture": p = {rugosite = 0.42, reflet = 0.5, metal = 0.15, vernis = 1.0}
		"arriere": p = {rugosite = 0.42, reflet = 0.5, metal = 0.1, vernis = 1.0, feux = 1.7}
		"toit": p = {rugosite = 0.40, reflet = 0.5, metal = 0.1, vernis = 1.0}
		"vitre": p = {rugosite = 0.05, reflet = 0.9, vernis = 1.0}
		"vitrecote": p = {rugosite = 0.12, reflet = 0.8, vernis = 1.0}
		"pneu": p = {rugosite = 0.75, reflet = 0.4}
		"dessous": p = {rugosite = 1.0, reflet = 0.0}
		"muret": p = {rugosite = 0.66, reflet = 0.42, beton = 1.0}
		"bitume": p = {rugosite = 0.84, reflet = 0.32, relief = 0.55, echelle = 26.0, usure = 0.26, bitume = 1.0, hausse = 0.025}
		"sol": p = {rugosite = 0.95, reflet = 0.25, relief = 1.0, echelle = 9.0}
		_: p = {rugosite = 0.70, reflet = 0.45}
	if k == "bitume": p.hausse = 0.03 if piste else 0.0      # la piste passe au-dessus du sol voisin (meme hauteur dans le jeu)
	if k == "sol":
		var im := m.emission_texture.get_image().duplicate() as Image; im.resize(1, 1, Image.INTERPOLATE_LANCZOS); var t := im.get_pixel(0, 0)
		p.terre = 2 if t.b > t.r * 1.4 else 1 if bati == "cactus" or (t.r > 0.6 and t.r - t.b > 0.15) else 0
	if k == "decor" and m.emission_texture and m.emission_texture.get_height() == 129 and absi(m.emission_texture.get_width() - 66) < 3 and m.resource_name.right(8) in ["00f_713d", "01d_7d7c", "00f_723a", "01e_75bd"]: p.gradins = 1.0
	for q in p: s.set_shader_parameter(q, p[q])
	return s

func image(nom: String) -> ImageTexture:
	var i := Image.new(); var o := Circuit.lire(nom)
	if o[0] == 0x52: i.load_webp_from_buffer(o)
	else: i.load_png_from_buffer(o)
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)

func fond(l: String) -> void:      # le terrain du jeu, prolonge sous et autour du circuit
	if not Circuit.existe(l + "_herbe.png"): l = "speedway"
	var p := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(1386.4, 1386.4); p.mesh = q
	var m := ShaderMaterial.new(); m.shader = load("res://fond.gdshader")
	m.set_shader_parameter("img", image(l + "_herbe.png")); m.set_shader_parameter("terre", 1 if l == "cactus" else 0); p.material_override = m
	p.position.y = -0.06; decor.add_child(p)

func camera(l: String) -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + l + ".json"))
	var c = j.C
	# vue du jeu : x droite, y bas (etire x1,1765), z devant
	cam.transform = vue_jeu(c, Vector3(j.pos[0], j.pos[1], j.pos[2]))
	cam.fov = rad_to_deg(2.0 * atan(128.0 / 386.0 / 1.1765)); cam.far = 1500.0; cam.near = 0.1
	var av := -cam.basis.z; av.y = 0; av = av.normalized()
	var o := Vector3(cam.position.x, 0, cam.position.z) + av * 5.0
	if args.has("arriere"):    # derriere le peloton, assez haut pour voir le lieu
		var p := voitures[0].global_position; var dv := -voitures[0].global_basis.y.normalized()
		cam.look_at_from_position(p - dv * 13.0 + Vector3(0, 4.2, 0) + dv.cross(Vector3.UP) * 3.0, p + dv * 16.0 + Vector3(0, 0.8, 0)); cam.fov = 55
	if args.has("ciel"):
		var p := voitures[0].global_position; cam.look_at_from_position(p + Vector3(-34, 26, 34), p + Vector3(12, 0, -8)); cam.fov = 55
	if args.has("bas"):       # au ras du sol, derriere les voitures
		cam.look_at_from_position(o + Vector3(0, 1.5, 0) - av.cross(Vector3.UP), o + av * 24.0 + Vector3(0, 0.6, 0)); cam.fov = 46
	if args.has("stands"):
		cam.look_at_from_position(Vector3(-20, 6, 62), Vector3(38, 5, 86)); cam.fov = 55
	if args.has("roue"):
		var q := voitures[3].global_transform; cam.look_at_from_position(q * Vector3(-3.4, -2.6, -1.1), q * Vector3(0.0, -0.3, -0.5)); cam.fov = 48
	if args.has("cul"):
		var q := voitures[int(OS.get_environment("DD_K"))].global_transform; cam.look_at_from_position(q * Vector3(1.9, 3.9, -1.1), q * Vector3(0.0, 1.0, -0.5)); cam.fov = 48
	if OS.get_environment("DD_CHOC") != "":      # essai : voiture bosselee a l'avant gauche et derriere
		var v := voitures[int(OS.get_environment("DD_K"))]; var b := v.som.duplicate()
		for i in range(32, b.size()):
			var a := clampf(1.0 - b[i].distance_to(Vector3(-170, 470, 110)) / 330.0, 0, 1); b[i] += Vector3(70, -75, 8) * a * maxf(1.0, float(OS.get_environment("DD_CHOC")))
			if OS.get_environment("DD_PORTE") != "": a = clampf(1.0 - b[i].distance_to(Vector3(-181, -3, 118)) / 260.0, 0, 1); b[i] += Vector3(45, 0, 0) * a
			a = clampf(1.0 - b[i].distance_to(Vector3(170, -500, 100)) / 300.0, 0, 1); b[i] += Vector3(-45, 60, 14) * a
		v.neuve = false; v.bosseler(b); v.bosseler(b)
		for i in 150: voler(1.0 / 60.0)
	if args.has("av"):
		var q := voitures[int(OS.get_environment("DD_K"))].global_transform; cam.look_at_from_position(q * Vector3(-2.4, -3.7, -1.25), q * Vector3(0.0, -0.7, -0.5)); cam.fov = 48
	if args.has("haut"):
		var q := voitures[int(OS.get_environment("DD_K"))].global_transform; cam.look_at_from_position(q * Vector3(-1.9, -4.2, -3.4), q * Vector3(0.0, -0.9, -0.5)); cam.fov = 48
	if args.has("gens"):      # essai : un photographe et un commissaire de pres
		var q = null
		for g in vivant.gens: if g[1] == OS.get_environment("DD_G"): q = g; break
		q[2] = 0.6; cam.look_at_from_position(q[0] + Vector3(-1.6, 1.9, -3.2), q[0] + Vector3(0.1, 1.35, 0)); cam.fov = 45
	vivant.ola = PI
	for i in 20: vivant.image(0.05, cam.global_transform, voitures)
	if args.has("cul3"):
		var q := voitures[3].global_transform; cam.look_at_from_position(q * Vector3(2.6, 4.2, -1.3), q * Vector3(0.0, 0.6, -0.5)); cam.fov = 48
	if args.has("peloton"):   # cote soleil, au ras de la piste
		cam.look_at_from_position(Vector3(57.5, 1.0, 62.0), Vector3(71, 0.9, 66.3)); cam.fov = 50
	if args.has("face"):
		cam.look_at_from_position(Vector3(79.5, 1.3, 66.6), Vector3(62, 0.9, 66.4)); cam.fov = 45
	if args.has("mur"):
		cam.look_at_from_position(Vector3(75, 2.6, 71.5), Vector3(92, 0.2, 58)); cam.fov = 55
	if args.has("helico"):
		cam.look_at_from_position(Vector3(66, 17, 22), Vector3(82, 0, 62)); cam.fov = 48

func lumiere() -> void:
	soleil.light_angular_distance = 0.5; soleil.shadow_enabled = true; soleil.shadow_bias = 0.04; soleil.shadow_normal_bias = 1.2
	soleil.directional_shadow_max_distance = 170.0; soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	soleil.directional_shadow_blend_splits = true; add_child(soleil)
	appoint.light_specular = 0.25; appoint.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(appoint)      # clarte du ciel du cote oppose au soleil
	var env := WorldEnvironment.new(); env.environment = e
	ciel.shader = load("res://ciel.gdshader")
	var sky := Sky.new(); sky.sky_material = ciel; sky.radiance_size = Sky.RADIANCE_SIZE_256
	e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 1.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 1.0; e.tonemap_white = 7.0
	e.ssao_radius = 1.4; e.ssao_intensity = 2.2; e.ssil_radius = 5.0; e.ssil_intensity = 1.2
	e.ssr_max_steps = 64; e.ssr_fade_in = 0.1
	e.glow_enabled = true; e.glow_intensity = 0.55; e.glow_bloom = 0.03; e.glow_hdr_threshold = 1.0; e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.fog_enabled = true; e.fog_density = 0.0009; e.fog_sun_scatter = 0.12; e.fog_sky_affect = 0.0
	e.volumetric_fog_density = 0.0022; e.volumetric_fog_anisotropy = 0.7; e.volumetric_fog_length = 120.0; e.volumetric_fog_ambient_inject = 0.2
	e.volumetric_fog_sky_affect = 0.0
	e.adjustment_enabled = true; e.adjustment_saturation = 1.04; e.adjustment_contrast = 1.03
	add_child(env)

func sondes() -> void:      # ce que les carrosseries refletent : le vrai decor, le long de la piste
	var pts: Array[Vector3] = []
	for n in decor.find_children("sol_*", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count():
			if not n.mesh.surface_get_material(i).resource_name.begins_with("bitume"): continue
			var p: Vector3 = n.global_transform * n.mesh.get_aabb().get_center(); p.y += 2.0; var loin := true
			for q in pts: loin = loin and q.distance_to(p) > 38.0
			if loin and pts.size() < 24: pts.append(p)
	if AMBIANCE[lieu].has("lampes"):      # projecteurs de nuit au-dessus de la piste
		for p in pts:
			var o := OmniLight3D.new(); o.position = p + Vector3(0, 8, 0); o.light_color = Color(1.0, 0.86, 0.66); o.light_energy = 7.0
			o.omni_range = 34.0; o.omni_attenuation = 1.2; o.light_specular = 0.7; o.light_volumetric_fog_energy = 0.5; decor.add_child(o)
	for p in pts:
		var s := ReflectionProbe.new(); s.position = p; s.size = Vector3(56, 26, 56); s.max_distance = 300.0
		s.blend_distance = 12.0; s.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; s.update_mode = ReflectionProbe.UPDATE_ONCE
		s.enable_shadows = false; s.intensity = 0.9; s.cull_mask = 1; decor.add_child(s)

# 1 fluide, 2 beau (reglage normal, 60 images/s vises), 3 tres beau, 4 maximum (photo)
func regler(n: int) -> void:
	qualite = n; var v := get_viewport(); var k := n - 1
	e.ssao_enabled = n >= 3; e.ssr_enabled = n >= 4; e.ssil_enabled = n >= 4; e.volumetric_fog_enabled = n >= 3
	RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096, 8192][k], true)
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if n >= 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; soleil.directional_shadow_max_distance = [80.0, 95.0, 140.0, 170.0][k]; soleil.directional_shadow_blend_splits = n >= 4
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][k])
	# FSR 1 + lissage temporel : FSR 2 coute 14 ms en 4K sur une Radeon 780M
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; v.use_taa = true; v.fsr_sharpness = 0.0; v.texture_mipmap_bias = -0.6
	v.scaling_3d_scale = clampf([800.0, 1008.0, 1296.0, 1440.0][k] / maxf(v.get_visible_rect().size.y, 1.0), 0.35, 1.0)
	finesse()
	if args.has("msaa"): v.use_taa = false; v.msaa_3d = Viewport.MSAA_4X

func tirer() -> void:      # essais : une image toutes les 8 s
	regler(1); auto = false
	for i in (int(OS.get_environment("DD_N")) if OS.get_environment("DD_N") != "" else 6):
		await get_tree().create_timer(float(OS.get_environment("DD_T")) if OS.get_environment("DD_T") != "" else 8.0).timeout; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("DD_PHOTO") + "/tir%d.png" % i)
		print("dessins ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objets ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " calcul ", script_t / maxi(note_n, 1), " prep ", RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())); print("tir ", i, " course ", en_course, " images recues ", images, " pas ", int(pas), " ", chronos, " ips ", Engine.get_frames_per_second(), " regime ", int(voitures[0].moteur.regime) if voitures.size() else 0, " v ", voitures[0].moteur.v if voitures.size() else 0.0)
	get_tree().quit()

func photo() -> void:
	var n := 45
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
	if direct: jeu.clavier(en_course); noter(dt); animer(dt); script_t += Time.get_ticks_usec() - tc; vitesse(dt); return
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
func noter(dt: float) -> void:      # releve de vitesse, a cote du jeu : vitesse.txt
	note_t += dt; note_n += 1; pire = maxf(pire, dt)
	if note_t < 10.0: return
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	carnet += "%s  %-10s qualite %d (%d lignes)  %.0f images/s (pire %.0f ms)  jeu %.1f/s | calcul %.1f ms  preparation %.1f ms  carte %.1f ms  dessins %d  triangles %d k\n" % [Time.get_time_string_from_system(), lieu if en_course else "menu", qualite, int(get_viewport().scaling_3d_scale * get_viewport().get_visible_rect().size.y), note_n / note_t, pire * 1000.0, (images - note_m) / note_t,
		script_t / note_n / 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(vp), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0]
	script_t = 0.0
	note_t = 0.0; note_n = 0; note_m = images; pire = 0.0
	var f := FileAccess.open(OS.get_executable_path().get_base_dir() + "/vitesse.txt", FileAccess.WRITE)
	if f: f.store_string("%s, ecran %s\n%s" % [RenderingServer.get_video_adapter_name(), get_viewport().get_visible_rect().size, carnet]); f.close()

const LIGNES := [720.0, 756.0, 792.0, 828.0, 864.0, 900.0, 936.0, 972.0, 1008.0, 1044.0, 1080.0, 1134.0, 1188.0, 1242.0, 1296.0]      # hauteurs de calcul, avant agrandissement
var cran := 8
var calme := 0.0            # apres une baisse, on n'essaie pas de remonter tout de suite
var carte_ms := 0.0
func vitesse(dt: float) -> void:      # vise 60 images/s : un cran de finesse en moins ou en plus, jamais plus d'un par seconde et demie
	if direct: chrono = chrono + dt if en_course else 0.0
	if not auto or args.has("mesure") or original or Reglages.v.lignes > 0: return
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	var g := RenderingServer.viewport_get_measured_render_time_gpu(vp); carte_ms = lerpf(carte_ms, g, 0.06) if g > 0.0 else carte_ms
	if chrono < 2.0: return
	lent += dt
	if lent < 1.5: return
	var i := Engine.get_frames_per_second(); var n := cran
	calme = maxf(0.0, calme - lent)
	if carte_ms > 14.1 or (i < 57 and carte_ms > 11.5): n -= 4 if carte_ms > 18.0 else 2 if carte_ms > 15.5 else 1; calme = 9.0
	elif i >= 59 and calme <= 0.0 and n < LIGNES.size() - 1 and carte_ms * pow(LIGNES[n + 1] / LIGNES[n], 1.4) < 13.3: n += 1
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
	elif ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_LEFT_STICK and direct: basculer_original()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE: get_tree().quit()
		if direct and ev.keycode == KEY_O: basculer_original()
		if ev.keycode == KEY_F10: aff.etire = not aff.etire
		if ev.keycode == KEY_T: brut = not brut; aff.brut = brut; aff.vue = -1;  RenderingServer.global_shader_parameter_set("lisse", 0.0 if brut else 1.0)
		if ev.keycode == KEY_V:
			relief = not relief
			for v in voitures: if v.faces.size(): v.modele(v.faces, mem, relief)
		if direct and ev.keycode in [KEY_PAGEDOWN, KEY_PAGEUP]: return
		if ev.keycode == KEY_PAGEDOWN: charger(LIEUX[(LIEUX.find(lieu) + 1) % 6])
		if ev.keycode == KEY_PAGEUP: charger(LIEUX[(LIEUX.find(lieu) + 5) % 6])
		if ev.keycode == KEY_F11:
			var f := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if f else DisplayServer.WINDOW_MODE_FULLSCREEN)
		if direct and ev.keycode in [KEY_E, KEY_A]: return
		for n in 4:      # rangee de chiffres, sans Maj sur un clavier francais
			if ev.physical_keycode == KEY_1 + n or ev.keycode == KEY_KP_1 + n: auto = false; regler(n + 1)
		if ev.keycode == KEY_J and speaker: dire_ecran(speaker.basculer())
		if ev.physical_keycode == KEY_0 or ev.keycode == KEY_KP_0: auto = true; chrono = 0.0; cran = 8; regler(2)

# --- mesure : tour du virage en plein ecran, 8 s par qualite, resultat dans mesure.txt a cote du jeu ---
func mesurer() -> void:      # cout de chaque effet sur cette carte ; resultat dans mesure.txt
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
