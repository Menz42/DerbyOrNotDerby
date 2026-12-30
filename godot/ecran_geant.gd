class_name EcranGeant extends SubViewport
class Dessin extends Control:
	var police: FontFile; var tour := 0; var tours := 0; var place := 0; var points := 0; var mot := ""; var fin := 0.0; var t := 0.0
	func ecrit(s: String, x: float, y: float, h: int, l: float, c: Color, centre := HORIZONTAL_ALIGNMENT_LEFT) -> void: draw_string(police, Vector2(x, y), s, centre, l, h, c)
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1024, 692), Color(0.01, 0.012, 0.03)); draw_rect(Rect2(0, 0, 470, 692), Color(0.03, 0.05, 0.13)); draw_rect(Rect2(470, 0, 8, 692), Color(1.0, 0.55, 0.05))
		var k := 0
		for q in [["LAP", "%d/%d" % [tour, tours] if tours else "-"], ["POS", "%d/20" % place if place else "-"], ["PTS", str(points)]]: ecrit(q[0], 34, 96 + k * 224, 62, -1, Color(1.0, 0.62, 0.08)); ecrit(q[1], 34, 222 + k * 224, 132, 430, Color.WHITE); k += 1
		if t < fin and fmod(t * 3.0, 1.0) < 0.75: draw_rect(Rect2(478, 0, 546, 692), Color(0.75, 0.05, 0.02)); ecrit(mot, 488, 400, 190 if mot.length() <= 5 else 130, 526, Color(1.0, 0.92, 0.35), HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var a := fmod(t * 60.0, 120.0)
			for i in range(-1, 6): for j in 2: draw_rect(Rect2(478 + i * 120 + a + j * 60, 540 + j * 60, 60, 60), Color.WHITE)
			draw_rect(Rect2(0, 0, 470, 0), Color.BLACK)
			for i in 3: ecrit(["DERBY", "OR NOT", "DERBY"][i], 488, 190 + i * 150, 150, 526, [Color(1.0, 0.45, 0.05), Color.WHITE, Color(1.0, 0.45, 0.05)][i], HORIZONTAL_ALIGNMENT_CENTER)
var d := Dessin.new(); var attente := 0.0
func _init() -> void:
	size = Vector2i(1024, 692); disable_3d = true; render_target_update_mode = SubViewport.UPDATE_ONCE; d.size = Vector2(1024, 692); d.police = FontFile.new(); d.police.data = FileAccess.get_file_as_bytes("res://data/anton.bin"); add_child(d)
func matiere() -> ShaderMaterial: var s := ShaderMaterial.new(); s.shader = load("res://ecran_geant.gdshader"); s.set_shader_parameter("img", get_texture()); return s
func dire(m: String) -> void: d.mot = m; d.fin = d.t + 3.5; attente = 0.0
func image(dt: float) -> void:
	d.t += dt; attente -= dt
	if attente > 0.0: return
	attente = 0.12; d.queue_redraw(); render_target_update_mode = SubViewport.UPDATE_ONCE
