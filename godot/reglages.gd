class_name Reglages
# Choix du joueur, gardes d'une fois sur l'autre.
static func racine() -> String:      # un seul dossier pour tout ce que le jeu ecrit ; un launcher peut le choisir
	var d := OS.get_environment("RECOMPLAUNCHER_DATA"); return d.replace("\\", "/").rstrip("/") + "/" if d != "" else "user://"
static var ephemere := false      # reglages donnes par un launcher : ne remplacent pas ceux du menu
static var v := {langue = "", disque = "", mode = "enhanced", lignes = 0, qualite = 0, plein = true, speaker = true}
static func lire() -> void:
	var c := ConfigFile.new()
	if c.load(racine() + "reglages.cfg") == OK: for k in v: v[k] = c.get_value("jeu", k, v[k])
	if v.langue == "": v.langue = "fr" if OS.get_locale_language() == "fr" else "en"
	Langue.fr = v.langue == "fr"
static func garder() -> void:
	if ephemere: return
	var c := ConfigFile.new()
	for k in v: c.set_value("jeu", k, v[k])
	c.save(racine() + "reglages.cfg")

static func arguments(args: PackedStringArray) -> bool:      # disque=... mode=... : la partie demarre sans passer par le menu
	var vu := false
	for a in args:
		var k := a.get_slice("=", 0); var x := a.substr(k.length() + 1)
		match k:
			"disque": v.disque = x.replace("\\", "/"); vu = true
			"mode": if x in ["enhanced", "original"]: v.mode = x
			"lignes": v.lignes = int(x)
			"qualite": v.qualite = clampi(int(x), 0, 4)
			"ecran": v.plein = x != "fenetre"
			"speaker": v.speaker = x != "origine"
			"langue": if x in ["fr", "en"]: v.langue = x; Langue.fr = x == "fr"
	ephemere = vu; return vu
