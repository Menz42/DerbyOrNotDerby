class_name Ambiance extends Node3D
const LIEU := {speedway = 0.0, crossover = -1.0, ocean = 1.0, cactus = 0.0, city = -1.0, bowl = -2.0}
const SALLE := {speedway = 0.0, crossover = 0.05, ocean = 0.0, cactus = 0.0, city = 0.22, bowl = 0.42}
var base := AudioStreamPlayer.new(); var air := AudioStreamPlayer.new(); var terre := AudioStreamPlayer.new(); var vapeur := AudioStreamPlayer.new()
var helico: AudioStreamPlayer3D
var groupes: Array[AudioStreamPlayer3D] = []
var feux: Array[AudioStreamPlayer3D] = []
var sirenes: Array = []
var pres := {}
var reverb := AudioEffectReverb.new()
var b: Bruitages
var lieu := ""
var jaune := 0.0
var clos := 0.0
var dit := -1
var declic := 0.0

func _init(br: Bruitages) -> void:
	b = br; if AudioServer.get_bus_index("Lieu") < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "Lieu"); AudioServer.set_bus_send(AudioServer.get_bus_index("Lieu"), "Master")
	var k := AudioServer.get_bus_index("Lieu")
	while AudioServer.get_bus_effect_count(k): AudioServer.remove_bus_effect(k, 0)
	reverb.room_size = 0.62; reverb.damping = 0.45; reverb.spread = 1.0; reverb.predelay_msec = 38.0; reverb.hipass = 0.12; reverb.wet = 0.05; reverb.dry = 1.0; AudioServer.add_bus_effect(k, reverb)
	for q in [[base, ""], [air, "air-0"], [terre, "terre-0"], [vapeur, "vapeur-0"]]: q[0].volume_db = -80.0; q[0].bus = "Lieu"; add_child(q[0]); if q[1] != "": q[0].stream = b.ogg(q[1]); q[0].stream.loop = true
	for p in b.loin: p.bus = "Lieu"

func en_boucle(n: String, taille: float, porte: float, parent: Node) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.stream = b.ogg(n); p.stream.loop = true; p.unit_size = taille; p.max_distance = porte; p.bus = "Lieu"; p.panning_strength = 0.9; p.attenuation_filter_db = -18.0; parent.add_child(p); return p

func installer(l: String, objets: Objets) -> void:
	lieu = l; base.stream = b.ogg("lieu-" + l); base.stream.loop = true; pres.clear(); jaune = 0.0
	for p in groupes: if is_instance_valid(p): p.queue_free()
	groupes.clear(); sirenes.clear(); helico = null
	if objets == null: return
	if objets.volants.size(): helico = en_boucle("helico-0", 26.0, 420.0, objets.volants[0]); helico.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP; helico.volume_db = -3.0; groupes.append(helico)
	for t in objets.pose.get("groupe", []): var p := en_boucle("groupe-0", 3.2, 45.0, objets); p.position = t.origin + Vector3(0, 0.7, 0); p.volume_db = -5.0; groupes.append(p)
	for n in ["pompiers", "ambulance"]: for t in objets.pose.get(n, []): var p := en_boucle("sirene-0" if n == "pompiers" else "sirene-1", 9.0, 190.0, objets); p.position = t.origin + Vector3(0, 2, 0); p.volume_db = -4.0; groupes.append(p); sirenes.append([p, 0.0])

func regler(p: Node, g: float, ton: float, dt: float) -> void:
	var v := lerpf(db_to_linear(p.volume_db), g, 1.0 - exp(-dt * 5.0)); p.volume_db = linear_to_db(maxf(v, 0.0001)); p.pitch_scale = maxf(ton, 0.05)
	if v > 0.002 and not p.playing: p.play(randf() * 2.0)
	elif v <= 0.002 and p.playing: p.stop()

func image(dt: float, course: bool, voitures: Array, fx: Effets, vivant: Vivant, jeu: Liaison, cam: Camera3D) -> void:
	var m := b.muet or not course; var ici := cam.global_position; var moi: Voiture = voitures[0] if voitures.size() else null; var vit := moi.moteur.v if moi else 0.0
	for p in groupes:
		if not is_instance_valid(p): continue
		var sir := false; for s in sirenes: sir = sir or s[0] == p
		if m and p.playing: p.stop()
		elif not m and not sir and not p.playing: p.play(randf() * 3.0)
	regler(base, 0.0 if m else db_to_linear(LIEU.get(lieu, 0.0)) * lerpf(0.34, 0.16, clampf(vit / 25.0, 0.0, 1.0)), 1.0, dt)
	regler(air, 0.0 if m else 0.3 * pow(clampf((vit - 5.0) / 30.0, 0.0, 1.0), 1.6), 0.65 + vit * 0.022, dt)
	if m or moi == null: regler(terre, 0.0, 1.0, dt); regler(vapeur, 0.0, 1.0, dt); return
	var herbe := fx.piste.size() > 0 and not fx.piste.has(Abords.cle(moi.position.x, moi.position.z)); regler(terre, clampf(vit / 16.0, 0.0, 1.0) * (0.55 if herbe else 0.1 if fx.bosselee else 0.0), 0.7 + vit * 0.02, dt)
	var mal := 0.0; if moi.degat.size() == 103: for i in [36, 37, 44, 45, 52, 53, 54, 55]: mal += moi.degat[i] / 8.0
	regler(vapeur, clampf((mal - 0.05) * 6.0, 0.0, 0.3), 1.0, dt)

	if vivant and vivant.jaune > jaune + 0.5 and sirenes.size(): var s: Array = sirenes[randi() % sirenes.size()]; if s[1] <= 0.0: s[1] = randf_range(9.0, 15.0); s[0].play()
	jaune = vivant.jaune if vivant else 0.0
	for s in sirenes:
		if s[1] > 0.0: s[1] -= dt; s[0].volume_db = -4.0 + minf(0.0, (s[1] - 2.0) * 14.0); if s[1] <= 0.0: s[0].stop()

	var F := []
	for k in fx.foyers: if fx.foyers[k].visible: F.append([fx.foyers[k].global_position.distance_to(ici), k])
	F.sort(); if feux.is_empty(): for i in 3: feux.append(en_boucle("feu-0", 5.0, 60.0, self))
	for i in 3:
		if i < F.size(): feux[i].global_position = fx.foyers[F[i][1]].global_position; if not feux[i].playing: feux[i].play(randf() * 3.0)
		elif feux[i].playing: feux[i].stop()

	for k in range(1, voitures.size()):
		var v: Voiture = voitures[k]
		if not v.visible: pres.erase(k); continue
		var d := v.position.distance_to(ici); var q: Array = pres.get(k, [d, 0.0, false]); var va: float = (d - q[0]) / maxf(dt, 0.001); q[1] = lerpf(q[1], va, 0.3)
		if q[1] < -7.0 and d < 14.0: q[2] = true
		elif q[2] and q[1] > -1.0: q[2] = false; if d < 7.5: b.jouer("passage", v.position, false, -4.0)
		q[0] = d; pres[k] = q
	for v in voitures: if v.tape > 0.3 and v.visible: b.jouer("battant", v.position, v.numero == 0, lerpf(-16.0, -5.0, v.tape)); v.tape = 0.0
	declic -= dt
	if declic <= 0.0 and vivant: declic = randf_range(0.12, 0.6); var g: Array = vivant.gens[randi() % vivant.gens.size()] if vivant.gens.size() else []; if g.size() and g[1].begins_with("photo") and g[0].distance_to(ici) < 16.0 and g[4] > 0.25: b.jouer("declic", g[0] + Vector3(0, 1.5, 0), false, -2.0)

	var ferme := clampf((0.93 - Eclairage.ciel_vu(ici)) * 1.25, 0.0, 0.8); clos = lerpf(clos, clampf(ferme + float(SALLE.get(lieu, 0.0)), 0.0, 1.0), 1.0 - exp(-dt * 5.0)); reverb.wet = 0.03 + 0.42 * clos; reverb.room_size = 0.45 + 0.4 * float(SALLE.get(lieu, 0.0)) + 0.15 * clos
	var n := int(clos * 85.0); if absi(n - dit) > 5: dit = n; jeu.dire([8, n])
