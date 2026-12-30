class_name Bruitages extends Node3D
const NOMBRE := {gros = 6, choc = 8, verre = 5, piece = 4, demarrage = 4, explosion = 3, artifice = 4, baril = 3, cone = 2, paille = 3, pneus = 3, battant = 4, passage = 3, declic = 3}
var sons := {}
var pres: Array[AudioStreamPlayer] = []
var loin: Array[AudioStreamPlayer3D] = []
var gomme: Array = []
var racle := AudioStreamPlayer.new()
var tirage := {}
var vitres := {}
var muet := false
var frotte := 0.0
var dernier := 0.0
var dernier_ou := Vector3.INF
var temps := 0.0
var egal := {}

func _init() -> void:
	egal = JSON.parse_string(FileAccess.get_file_as_string("res://data/bruits/niveaux.json"))
	for n in NOMBRE: sons[n] = []; for i in NOMBRE[n]: var a := ogg("%s-%d" % [n, i]); a.set_meta("db", float(egal.get("%s-%d" % [n, i], 0.0))); sons[n].append(a)
	for q in [["Voix", "Master"], ["Foule", "Master"], ["Chocs", "Master"]]: if AudioServer.get_bus_index(q[0]) < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, q[0]); AudioServer.set_bus_send(AudioServer.bus_count - 1, q[1])
	for i in 6: var p := AudioStreamPlayer.new(); p.bus = "Chocs"; add_child(p); pres.append(p)
	for i in 14: loin.append(en_place(9.0))
	for i in 4:
		var q := []
		for n in ["pneu-%d" % (i % 2), "gomme-0"]:
			var p: Node = AudioStreamPlayer.new() if i == 0 else en_place(7.0)
			if i == 0: add_child(p)
			p.stream = ogg(n); p.stream.loop = true; p.volume_db = -80.0; q.append(p)
		gomme.append(q)
	racle.stream = ogg("racle-0"); racle.stream.loop = true; racle.volume_db = -80.0; add_child(racle)
	if AudioServer.get_bus_effect_count(0) == 0 or not AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter: var l := AudioEffectHardLimiter.new(); l.ceiling_db = -0.6; AudioServer.add_bus_effect(0, l, 0)

func ogg(n: String) -> AudioStreamOggVorbis: return AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes("res://data/bruits/%s.bin" % n))
func en_place(taille: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.unit_size = taille; p.max_distance = 95.0; p.panning_strength = 0.8; p.attenuation_filter_db = -14.0; p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED; add_child(p); return p

func un(n: String) -> AudioStream:
	if not tirage.has(n) or tirage[n].is_empty(): tirage[n] = range(sons[n].size()); tirage[n].shuffle()
	return sons[n][tirage[n].pop_back()]
func jouer(n: String, ou: Vector3, moi: bool, db: float, ton := 1.0) -> void:
	if muet: return
	for p in (pres if moi else loin):
		if p.playing: continue
		p.stream = un(n); p.volume_db = db + float(p.stream.get_meta("db", 0.0)); p.pitch_scale = ton * randf_range(0.93, 1.07)
		if not moi: p.global_position = ou
		p.play(); return


func choc(k: int, dv: float, ou: Vector3) -> void:
	if temps - dernier < 0.09 and ou.distance_to(dernier_ou) < 6.0: return
	dernier = temps; dernier_ou = ou; var moi := k == 0; var f := clampf((dv - 2.5) / 9.0, 0.0, 1.0)
	if dv > 7.0:
		jouer("gros", ou, moi, lerpf(-5.0, 0.0, f) if moi else 0.0, lerpf(1.08, 0.92, f))
		if vitres.get(k, 0) < 6: vitres[k] = vitres.get(k, 0) + 1; get_tree().create_timer(randf_range(0.03, 0.1)).timeout.connect(jouer.bind("verre", ou, moi, -7.0 if moi else -3.0))
	elif dv > 4.8 and vitres.get(k, 0) < 6 and randf() < 0.4: vitres[k] = vitres.get(k, 0) + 1; jouer("verre", ou, moi, -12.0 if moi else -6.0, 1.12)
	if dv <= 7.0: jouer("choc", ou, moi, lerpf(-15.0, -3.0, clampf(f * 2.0, 0.0, 1.0)) if moi else lerpf(-8.0, 1.0, clampf(f * 2.0, 0.0, 1.0)))
func frottement(dv: float) -> void: frotte = maxf(frotte, clampf((dv - 0.9) * 0.6, 0.0, 1.0))
func piece(ou: Vector3) -> void: jouer("piece", ou, false, 3.0)

func demarrer(voitures: Array, ici: Vector3) -> void:
	var L := []
	for k in range(1, voitures.size()): L.append([voitures[k].cible_t.origin.distance_to(ici), k])
	L.sort(); var t := 0.0
	for i in range(3, mini(L.size(), 13)): t += randf_range(0.16, 0.42); var v: Voiture = voitures[L[i][1]]; get_tree().create_timer(t).timeout.connect(allumer.bind(v))
func allumer(v: Voiture) -> void:
	if not is_instance_valid(v): return
	jouer("demarrage", v.position, false, 0.0); v.moteur.flamme = 0.45
func explosion(ou: Vector3, f: float) -> void:
	var c := get_viewport().get_camera_3d(); if c == null: return
	var d := c.global_position.distance_to(ou); jouer("explosion", ou, d < 14.0, lerpf(1.0, -5.0, clampf(d / 14.0, 0.0, 1.0)) if d < 14.0 else 9.0 * f)
func artifice(ou: Vector3) -> void: jouer("artifice", ou, false, 13.0, randf_range(0.85, 1.1))
var frein_objet := 0.0
func objet(n: String, ou: Vector3, force: float) -> void:
	if temps < frein_objet: return
	frein_objet = temps + 0.03; jouer(n, ou, false, lerpf(-6.0, 7.0, clampf(force / 12.0, 0.0, 1.0)))
var raclages := {}
func trainer(k: int, ou: Vector3, vit: float) -> void:
	if muet: return
	if not raclages.has(k): var p := en_place(6.0); p.stream = ogg("racle-0"); p.stream.loop = true; raclages[k] = [p, 0.0]
	var q: Array = raclages[k]; q[0].global_position = ou; q[0].pitch_scale = clampf(0.6 + vit * 0.02, 0.5, 1.3); q[0].volume_db = lerpf(-14.0, 0.0, clampf(vit / 20.0, 0.0, 1.0)); q[1] = 0.12
	if not q[0].playing: q[0].play(randf() * 2.0)
func neuf() -> void: vitres.clear()

const MELANGE := [{Voix = -3.0, Foule = -6.0, Lieu = -1.0, Chocs = -1.0, moteur = 112}, {Voix = -5.0, Foule = -9.0, Lieu = -2.0, Chocs = -1.0, moteur = 150}, {Voix = -1.0, Foule = -2.5, Lieu = -2.5, Chocs = -2.0, moteur = 75}]
var devant := 0.0
func melanger(dt: float, parle: bool) -> void:
	devant = move_toward(devant, 1.0 if parle else 0.0, dt * (5.0 if parle else 1.6)); var m: Dictionary = MELANGE[clampi(Reglages.v.melange, 0, 2)]
	for n in ["Voix", "Foule", "Lieu", "Chocs"]:
		var k := AudioServer.get_bus_index(n); if k >= 0: AudioServer.set_bus_volume_db(k, m[n] - devant * {Voix = 0.0, Foule = 4.0, Lieu = 3.0, Chocs = 1.0}[n])

func niveau(p: Node, g: float, ton: float, dt: float) -> void:
	var v := db_to_linear(p.volume_db); v = lerpf(v, 0.0 if muet else g, 1.0 - exp(-dt * (22.0 if g > v else 9.0))); p.volume_db = linear_to_db(maxf(v, 0.0001)); p.pitch_scale = ton
	if v > 0.002 and not p.playing: p.play(randf() * 2.0)
	elif v <= 0.002 and p.playing: p.stop()

func image(dt: float, course: bool, voitures: Array, glisse: Dictionary, ici: Vector3) -> void:
	for k in raclages:
		raclages[k][1] -= dt
		if raclages[k][1] < 0.0 and raclages[k][0].playing: raclages[k][0].stop()
	temps += dt; frotte = maxf(0.0, frotte - dt * 4.0); var L := []
	for k in range(1, voitures.size()):
		var v: Voiture = voitures[k]
		if course and v.visible and glisse.get(k, [0.0, 0.0])[0] > 0.1: var d := v.position.distance_to(ici); if d < 55.0: L.append([d, k])
	L.sort()
	for i in 4:
		var k: int = 0 if i == 0 else L[i - 1][1] if i <= L.size() else -1; var g := 0.0; var vit := 10.0
		if course and k >= 0 and glisse.has(k): g = glisse[k][0]; vit = glisse[k][1]
		if i > 0 and k > 0: for p in gomme[i]: p.global_position = voitures[k].position
		var a := smoothstep(0.1, 0.75, g); niveau(gomme[i][0], a * (0.34 if i == 0 else 0.55), 0.86 + 0.16 * a + 0.004 * minf(vit, 35.0), dt); niveau(gomme[i][1], smoothstep(0.03, 0.5, g) * (0.26 if i == 0 else 0.34), 0.75 + 0.012 * minf(vit, 35.0), dt)
	niveau(racle, frotte * 0.34 if course else 0.0, 0.9 + 0.2 * frotte, dt)
