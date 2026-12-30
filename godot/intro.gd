extends Control
# Film d'introduction (intro.ogv, fait dans Blender), joue au lancement du jeu.
# Une touche, un bouton de manette ou un clic le passe ; ensuite le jeu (main.tscn).
const SUITE := "res://main.tscn"
const FILM := "res://intro.ogv"
var video := VideoStreamPlayer.new()
var aide := Label.new()
var fini := false
var debut := 0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Reglages.lire()
	if Reglages.arguments(args): args = PackedStringArray(Array(args).filter(func(a): return a.begins_with("essai=")))
	if not args.is_empty() or OS.get_environment("DD_SANS_INTRO") != "" or not ResourceLoader.exists(FILM):
		suite.call_deferred(); return
	Accueil.fenetre(); Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	ResourceLoader.load_threaded_request(SUITE)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fond := ColorRect.new(); fond.color = Color.BLACK; fond.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(fond)
	var cadre := AspectRatioContainer.new(); cadre.ratio = 16.0 / 9.0; cadre.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(cadre)
	video.stream = load(FILM); video.expand = true
	video.volume_db = linear_to_db(maxf(Reglages.v.volume, 1) / 100.0)
	video.finished.connect(suite); cadre.add_child(video)
	aide.text = "Une touche pour passer" if Langue.fr else "Press any key to skip"
	aide.add_theme_font_size_override("font_size", 22); aide.modulate = Color(1, 1, 1, 0.55)
	aide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 28)
	add_child(aide)
	create_tween().tween_property(aide, "modulate:a", 0.0, 1.5).set_delay(4.0)
	debut = Time.get_ticks_msec(); video.play()
	var photo := OS.get_environment("DD_INTRO_PHOTO")      # essai : quelques images du film dans un dossier
	if photo != "":
		for t in [3.0, 20.0, 45.0]:
			await get_tree().create_timer(t - (Time.get_ticks_msec() - debut) / 1000.0).timeout
			if fini: return
			get_viewport().get_texture().get_image().save_jpg(photo.path_join("intro-%02d.jpg" % int(t)), 0.85)

func _input(ev: InputEvent) -> void:
	if fini or Time.get_ticks_msec() - debut < 400: return
	if (ev is InputEventKey or ev is InputEventJoypadButton or ev is InputEventMouseButton) and ev.is_pressed() and not ev.is_echo():
		get_viewport().set_input_as_handled(); suite()

func suite() -> void:
	if fini: return
	fini = true; video.stop()
	if OS.get_environment("DD_INTRO_PHOTO") != "":
		var f := FileAccess.open(OS.get_environment("DD_INTRO_PHOTO").path_join("intro-fin.txt"), FileAccess.WRITE)
		if f: f.store_line("fin de l'intro apres %d ms" % (Time.get_ticks_msec() - debut))
	if ResourceLoader.load_threaded_get_status(SUITE) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		var s = ResourceLoader.load_threaded_get(SUITE)
		if s is PackedScene: get_tree().change_scene_to_packed(s); return
	get_tree().change_scene_to_file(SUITE)
