class_name Moteur
# Regime, rapport et petarades d'une voiture, deduits de son mouvement dans le jeu.
const RAPPORTS := [0.0, 9.5, 16.5, 24.0, 33.0]      # vitesse (m/s) au regime maximal de chaque rapport ; ajuste par vmax
var v := 0.0; var a := 0.0; var gaz := 0.0; var regime := 800.0; var rapport := 1
var coupure := 0.0; var flamme := 0.0; var repos := 0.0; var charge := 0.0
var pilote := false      # vrai : regime et petarades viennent du jeu
var coups := 0

func avancer(vit: float, dt: float) -> void:
	var acc := (vit - v) / maxf(dt, 1e-3); a = lerpf(a, clampf(acc, -25.0, 25.0), 1.0 - exp(-dt * 7.0)); v = vit
	repos = maxf(0.0, repos - dt); coupure = maxf(0.0, coupure - dt); flamme = maxf(0.0, flamme - dt * 7.0)
	if pilote: return      # le jeu donne regime, gaz et petarades
	var avant := gaz; var vise := clampf(0.55 + a * 0.22, 0.0, 1.0) if v > 1.0 else 0.12
	if coupure > 0.0: vise = 0.0
	gaz = lerpf(gaz, vise, 1.0 - exp(-dt * 16.0)); charge = charge + dt if gaz > 0.6 else maxf(0.0, charge - dt * 2.0)
	var cible := maxf(850.0, 6300.0 * v / RAPPORTS[rapport])
	if rapport == 1 and gaz > 0.5: cible = maxf(cible, 2600.0)
	regime = lerpf(regime, clampf(cible, 750.0, 6600.0), 1.0 - exp(-dt * 14.0))
	if coupure <= 0.0:
		if cible > 6250.0 and rapport < 4: changer(1)
		elif rapport > 1 and v < RAPPORTS[rapport - 1] * 0.62: changer(-1)
	if repos <= 0.0 and regime > 2600.0:
		if avant > 0.45 and vise < 0.2 and charge > 0.3: peter(1.0); charge = 0.0      # lacher de gaz
		elif gaz < 0.2 and randf() < dt * 3.0: peter(0.55)                             # deceleration
		elif gaz > 0.92 and a > 2.5 and randf() < dt * 0.9: peter(0.7)                 # forte acceleration

func changer(s: int) -> void:
	rapport = clampi(rapport + s, 1, 4); coupure = 0.17
	if s > 0 and randf() < 0.7: peter(0.8)

func peter(f: float) -> void: flamme = maxf(flamme, f); repos = randf_range(0.07, 0.35)
