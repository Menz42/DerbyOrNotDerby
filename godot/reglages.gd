class_name Reglages
static func racine() -> String:
	var d := OS.get_environment("RECOMPLAUNCHER_DATA"); return d.replace("\\", "/").rstrip("/") + "/" if d != "" else "user://"
static var ephemere := false
static var v := {langue = "", disque = "", mode = "enhanced", lignes = 0, qualite = 0, plein = true, speaker = true, melange = 0, voitures = "nouvelles", ips = 30, fumee = 1, etincelles = 1, feu = 1, secousses = 1, volume = 100}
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

static func arguments(args: PackedStringArray) -> bool:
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
			"ips": v.ips = 60 if x == "60" else 30
			"voitures": if x in ["nouvelles", "origine"]: v.voitures = x
			"langue": if x in ["fr", "en"]: v.langue = x; Langue.fr = x == "fr"
	ephemere = vu; return vu
