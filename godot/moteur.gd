class_name Moteur
const RAPPORTS := [0.0, 10.0, 17.5, 26.5, 41.0]
var v := 0.0; var a := 0.0; var gaz := 0.0; var regime := 800.0; var rapport := 1
var coupure := 0.0; var flamme := 0.0; var repos := 0.0; var charge := 0.0
var pilote := false
var coups := 0; var suite := 0; var delai := 0.0; var vigueur := 0.0

func avancer(vit: float, dt: float) -> void:
	var acc := (vit - v) / maxf(dt, 0.001); a = lerpf(a, clampf(acc, -25.0, 25.0), 1.0 - exp(-dt * 7.0)); v = vit
	repos = maxf(0.0, repos - dt); coupure = maxf(0.0, coupure - dt); flamme = maxf(0.0, flamme - dt * 6.0)
	if suite > 0:
		delai -= dt
		if delai <= 0.0: suite -= 1; flamme = maxf(flamme, vigueur * randf_range(0.5, 1.0)); delai = randf_range(0.045, 0.13)
	if pilote: suite = 0; return
	var avant := gaz; var vise := clampf(0.46 + a * 0.22, 0.0, 1.0) if v > 1.0 else 0.12
	if coupure > 0.0: vise = 0.0
	gaz = lerpf(gaz, vise, 1.0 - exp(-dt * 16.0)); charge = charge + dt if gaz > 0.6 else maxf(0.0, charge - dt * 2.0)
	var cible := maxf(850.0, 4500.0 * v / RAPPORTS[rapport])
	if rapport == 1 and gaz > 0.5: cible = maxf(cible, 1900.0)
	regime = lerpf(regime, clampf(cible, 750.0, 4800.0), 1.0 - exp(-dt * 14.0))
	if coupure <= 0.0:
		if cible > 4460.0 and rapport < 4: changer(1)
		elif rapport > 1 and v < RAPPORTS[rapport - 1] * 0.62: changer(-1)
	if repos <= 0.0 and regime > 1900.0:
		if avant > 0.45 and vise < 0.2 and charge > 0.3: peter(1.0, randi_range(3, 5)); charge = 0.0
		elif gaz < 0.2 and randf() < dt * 4.0: peter(0.65, randi_range(1, 3))
		elif gaz > 0.92 and a > 2.5 and randf() < dt * 1.1: peter(0.8, 2)

func changer(s: int) -> void:
	rapport = clampi(rapport + s, 1, 4); coupure = 0.17
	if s > 0: peter(0.85, randi_range(1, 2))

func peter(f: float, n := 1) -> void: flamme = maxf(flamme, f); vigueur = f; suite = n - 1; delai = randf_range(0.05, 0.1); repos = randf_range(0.3, 0.75)
