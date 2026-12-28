class_name Speaker extends Node
# Les commentateurs. Le jeu signale ses propres phrases (dd_v8_plugin.c) ; le reste vient du classement, des tours et des chocs.
# Enregistrements : speaker.zip a cote du jeu. Touche J : speaker americain / voix d'origine.
const DU_JEU := ["r_degage", "ralenti", "r_ver", "r_bouge", "superbe", "place_2", "tete", "radiateur", "fini", "epave", "saison", "superbe", "superbe", "double", "go", "mur", "superbe", "choc", "superbe", "fin", "superbe", "r_poussiere", "r_ferraille", "r_dos", "dernier_tour", "r_peinture", "r_chance", "r_paye", "r_revanche"]
var jeu: Liaison
var vivant: Vivant
var banque: ZIPReader
var index := {}
var ici := AudioStreamPlayer.new()       # commentateurs
var echo := AudioStreamPlayer.new()      # la trainee de la phrase d'avant continue pendant la suivante
var durees := {}                         # duree parlee, sans la reverb
var fin_mot := 0.0
var radio := AudioStreamPlayer.new()     # pilotes
var tribune: Array[AudioStreamPlayer] = []
var sons := {}
var actif := true
var attente := []                        # [categorie, priorite, limite]
var passe := {}                          # categorie -> derniere fois
var tirage := {}                         # categorie -> ordre restant
var temps := 0.0
var silence := 0.0
var parti := -1.0                        # heure du depart
var lieu := ""
var bowl := false
var rang := []; var stable := 0; var stable_t := 0.0; var leader := -1; var leader_t := 0.0; var fond_t := 0.0
var gains := []                          # [heure, places gagnees]
var tour := -1; var total := 0; var points := -1
var ko := {}
var priorite := 0
var debut := 0.0
var journal := ""
var baisse := false
var enreg: AudioEffectRecord      # essai : garde le son du speaker

func _init() -> void:
	if OS.get_environment("DD_ENREG") != "": enreg = AudioEffectRecord.new(); AudioServer.add_bus_effect(0, enreg); enreg.set_recording_active(true)
	banque = ZIPReader.new(); var f := OS.get_executable_path().get_base_dir() + "/speaker.zip"
	if OS.get_environment("DD_SPEAKER") != "": f = OS.get_environment("DD_SPEAKER")
	if not FileAccess.file_exists(f) or banque.open(f) != OK: banque = null; actif = false; return
	index = JSON.parse_string(banque.read_file("index.json").get_string_from_utf8())
	if banque.file_exists("durees.json"): durees = JSON.parse_string(banque.read_file("durees.json").get_string_from_utf8())
	add_child(ici); add_child(echo); add_child(radio); ici.volume_db = -2.0; radio.volume_db = -5.0
	for i in 4: var p := AudioStreamPlayer.new(); p.volume_db = -9.0; add_child(p); tribune.append(p)

func son(n: String) -> AudioStream:
	if not sons.has(n): sons[n] = AudioStreamOggVorbis.load_from_buffer(banque.read_file(n + ".ogg"))
	return sons[n]

func choisir(c: String) -> String:      # jamais deux fois la meme phrase de suite
	if not index.has(c) or index[c].is_empty(): return ""
	if not tirage.has(c) or tirage[c].is_empty(): tirage[c] = range(index[c].size()); tirage[c].shuffle()
	return "%s-%d" % [c, tirage[c].pop_back()]

func dire(c: String, p := 3, repos := 6.0, delai := 2.5) -> void:
	if not actif or pause or not index.has(c) or temps - passe.get(c, -99.0) < repos: return
	if c.begins_with("r_"): parler(radio, c); return
	for x in attente: if x[0] == c: return
	attente.append([c, p, temps + delai])

func parler(q: AudioStreamPlayer, c: String) -> void:
	var n := choisir(c)
	if n == "" or (q == radio and q.playing): return
	if q == ici:
		if ici.playing: var a := ici; ici = echo; echo = a; ici.stop(); q = ici
		ici.volume_db = -2.0
	q.stream = son(n); q.play(); passe[c] = temps
	if q == ici: debut = temps; fin_mot = temps + durees.get(n, q.stream.get_length()) + 0.12
	silence = 0.0; journal += "%.1f %s\n" % [temps, n]
	if OS.get_environment("DD_SPEAKER") != "": print("SPEAKER %.1f %s" % [temps, n])

func crier(c: String, db := -9.0) -> void:
	if banque == null or not actif or pause: return
	for p in tribune:
		if not p.playing: p.stream = son("%s-%d" % [c, randi() % (3 if c != "cri_victoire" and c != "corne" else (1 if c == "cri_victoire" else 2))]); p.volume_db = db; p.play(); return

func basculer() -> String:
	if banque == null: return Langue.t("sp_non")
	actif = not actif; annoncer()
	if not actif: ici.stop(); echo.stop(); radio.stop(); fin_mot = 0.0; attente.clear()
	return Langue.t("sp_on") if actif else Langue.t("sp_off")

func depart(l: String) -> void:      # l'image de la course arrive
	lieu = l; bowl = l == "bowl"; parti = temps; stable = 0; leader = -1; tour = -1; total = 0; points = -1; ko.clear(); gains.clear(); attente.clear(); rang = []; silence = 0.0
	jeu.dire([3, 1 if actif else 0, 0]); passe.clear(); dire("intro_" + l, 9, 0.0, 4.0); crier("cri_fort", -12.0)

func arrivee() -> void:      # la course vient de s'arreter
	if parti < 0.0: return
	if (total > 0 and tour >= total) or passe.has("fin"):
		attente.clear(); priorite = 0; var r := stable if stable > 0 else 20
		dire("victoire" if r == 1 else "deuxieme" if r == 2 else "troisieme" if r == 3 else "arrivee", 9, 0.0, 6.0); crier("cri_victoire" if r <= 3 else "cri_fort", -7.0)
	parti = -1.0

func du_jeu(k: int) -> void:
	if k >= DU_JEU.size(): return
	var c: String = DU_JEU[k]
	match c:
		"fin": passe["fin"] = temps
		"go": dire("go", 8, 10.0, 4.0); crier("cri_fort", -7.0); crier("corne", -15.0)
		"dernier_tour": dire(c, 8, 30.0, 4.0); damier()
		"radiateur", "fini", "epave": dire(c, 7, 14.0, 4.0)
		"choc": dire(c, 5, 2.5, 1.2); crier("cri_oh", -11.0)
		"superbe", "double": dire(c, 4, 3.5, 1.5); crier("cri_fort", -13.0)
		"tete", "place_2": dire(c, 6, 9.0)
		_: dire(c, 4, 6.0)

func classement(r: Array) -> void:
	rang = r
	if parti < 0.0 or r[0] == 0: return
	if r[0] != stable:
		stable_t += 1.0
		if stable_t < 6.0: return      # position tenue un quart de seconde
		var a := stable; stable = r[0]; stable_t = 0.0
		if a == 0 or temps - parti < 12.0: return
		var g := a - stable; gains.append([temps, g]); var s := 0
		gains = gains.filter(func(x): return temps - x[0] <= 11.0)
		for x in gains: s += x[1]
		if stable == 1: dire("tete", 7, 9.0, 3.0); crier("cri_fort", -8.0); enflammer(0.6)
		elif a == 1: dire("tete_perdue", 6, 9.0)
		elif s >= 5: dire("remonte", 5, 20.0); enflammer(0.4)
		elif g > 0: dire("double", 4, 3.0, 1.2); crier("cri_fort", -14.0); enflammer(0.15)
		elif s <= -4: dire("recule", 4, 18.0)
	else: stable_t = 0.0
	var m := r.find(1)
	if m != leader:
		if leader >= 0 and m > 0 and temps - leader_t > 12.0 and temps - parti > 15.0 and not bowl: dire("mene_%d" % m, 4, 20.0); leader_t = temps
		leader = m
	fond_t = fond_t + 0.04 if stable == 20 else minf(fond_t, 0.0)
	if fond_t > 9.0: dire("dernier", 3, 90.0); fond_t = -90.0

func tableau(t: int, n: int, p: int) -> void:      # tours et points lus dans l'affichage du jeu
	if n > 0 and t != tour:
		var a := tour; tour = t; total = n
		if a >= 0 and t > a:
			if t == n: dire("dernier_tour", 8, 30.0, 4.0); damier()
			elif t == n / 2 + 1 and n > 4: dire("mi_course", 5, 60.0, 4.0)
			elif t > 1: dire("tour", 2, 25.0, 3.0)
			enflammer(0.35)
	if p >= 0 and p != points:
		if points >= 0 and p - points >= 2: dire("points", 5, 4.0, 1.8); crier("cri_fort", -10.0); enflammer(0.5)
		points = p

func choc(k: int, force: float, dist: float) -> void:
	if parti < 0.0 or temps - parti < 1.0: return
	if k == 0:
		if force > 0.13: dire("gros_choc", 7, 3.5, 1.0); crier("cri_oh", -7.0); enflammer(0.5); vivant.accident()
		elif force > 0.05: dire("choc", 5, 2.5, 1.0); crier("cri_oh", -12.0); enflammer(0.2)
	elif dist < 55.0 and force > 0.12: dire("choc_%d" % k, 4, 9.0, 1.2); enflammer(0.25); vivant.accident()

func piece(k: int, j: int, dist: float) -> void:      # 0,1 pare-chocs, 4 capot, 5 coffre, 6,7 portes
	if dist > 50.0 or parti < 0.0: return
	var c: String = {0: "parechoc", 1: "parechoc", 4: "capot", 5: "coffre", 6: "porte", 7: "porte"}.get(j, "")
	if c != "": dire(c, 6 if k == 0 else 4, 14.0, 3.5)

func hors_course(k: int) -> void:
	if k > 0 and not ko.has(k): ko[k] = true; dire("ko_%d" % k, 4, 30.0, 4.0)

func damier() -> void:
	if is_instance_valid(vivant): vivant.drapeau = 2

func masque() -> Array:      # phrases du jeu que l'on remplace ; les autres restent celles du disque
	var m := 0
	for i in DU_JEU.size(): if index.has(DU_JEU[i]) or DU_JEU[i] == "fin": m |= 1 << i
	return [m & 0xFFFF, m >> 16]
func annoncer() -> void: jeu.dire([3, 1 if actif and not pause else 0, 0] + masque()); baisse = false
var pause := false
func suspendre(o: bool) -> void:      # mode Original : silence complet
	pause = o; attente.clear(); fin_mot = 0.0
	if o: for q in [ici, echo, radio] + tribune: q.stop()
	annoncer()

func enflammer(f: float) -> void:
	if is_instance_valid(vivant): vivant.ferveur = minf(1.0, vivant.ferveur + f)

func image(dt: float) -> void:
	temps = Time.get_ticks_msec() / 1000.0
	if not actif or pause: return
	var parle := temps < fin_mot or radio.playing
	if echo.playing: echo.volume_db = maxf(echo.volume_db - dt * 30.0, -12.0)      # l'ancien echo s'efface derriere la nouvelle phrase
	if parle != baisse: baisse = parle; jeu.dire([3, 1, 1 if parle else 0] + masque())      # le jeu baisse un peu pendant qu'il parle
	silence = 0.0 if temps < fin_mot else silence + dt
	attente = attente.filter(func(x): return x[2] > temps)
	if attente.size():
		attente.sort_custom(func(a, b): return a[1] > b[1]); var x: Array = attente[0]
		if temps > fin_mot or (x[1] > priorite and temps - debut > 0.9):
			if temps < fin_mot: ici.volume_db = -14.0      # il se coupe lui-meme
			attente.pop_front(); priorite = x[1]; parler(ici, x[0])
			var c: String = x[0]
			if c in ["choc", "gros_choc"] or c.begins_with("choc_"):
				attente = attente.filter(func(y): return not y[0] in ["choc", "gros_choc"] and not y[0].begins_with("choc_"))
				if randf() < 0.30: attente.append(["replique", 3, temps + 6.0])
	elif parti >= 0.0 and temps - parti > 14.0 and silence > 3.5 and randf() < dt * 0.5:
		var h := randf(); priorite = 1
		if bowl and h < 0.55: parler(ici, "bowl")
		elif h < 0.25 and stable > 0 and not bowl: parler(ici, "place_%d" % stable if index.has("place_%d" % stable) else "bavarde")
		elif h < 0.40: parler(ici, "foule"); crier("cri_fort", -9.0); enflammer(0.5)
		else: parler(ici, "bavarde")

func _notification(q: int) -> void:
	if q == NOTIFICATION_PREDELETE and enreg: enreg.get_recording().save_to_wav(OS.get_environment("DD_ENREG"))
