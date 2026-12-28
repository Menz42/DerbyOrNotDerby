class_name Langue
# Textes de la version Godot, en francais et en anglais.
static var fr := true
const T := {
	prepare = ["Préparation du circuit %s, la première fois seulement\n%d %%", "Preparing the %s track, first visit only\n%d %%"],
	jouer = ["JOUER", "PLAY"], disque = ["Image disque", "Disc image"], aucun = ["à choisir", "choose a file"], mode = ["Version", "Version"],
	enhanced = ["Enhanced", "Enhanced"], original = ["Original", "Original"], resolution = ["Résolution", "Resolution"], auto_res = ["Auto (60 images/s)", "Auto (60 fps)"],
	qualite = ["Effets", "Effects"], auto = ["Auto", "Auto"], q1 = ["Fluide", "Fast"], q2 = ["Beau", "Good"], q3 = ["Très beau", "Very good"], q4 = ["Maximum", "Maximum"],
	ecran = ["Affichage", "Display"], plein = ["Plein écran", "Full screen"], fenetre = ["Fenêtre", "Window"],
	speaker = ["Speaker", "Announcer"], arene = ["Arène américaine", "US arena"], origine = ["Voix d'origine", "Original voices"], langue = ["Langue", "Language"], nom_langue = ["Français", "English"], quitter = ["QUITTER", "QUIT"],
	d_jouer = ["Entrée ou bouton A pour lancer la partie.", "Press Enter or the A button to start."],
	d_disque = ["Le fichier .cue de ton propre disque Destruction Derby, version européenne (SCES-00008). Le jeu n'est pas fourni.", "The .cue file of your own Destruction Derby disc, European version (SCES-00008). The game is not included."],
	d_mode = ["Enhanced : nouvelle image et nouveaux sons. Original : l'image et le son de 1995. En jeu, la touche O bascule de l'un à l'autre.", "Enhanced: new picture and sound. Original: the 1995 picture and sound. In game, press O to switch."],
	d_resolution = ["Finesse de calcul de l'image Enhanced. Auto s'adapte à ta carte pour rester à 60 images/s.", "Rendering resolution of the Enhanced picture. Auto adapts to your graphics card to stay at 60 fps."],
	d_qualite = ["Ombres, reflets et lumière. En jeu : touches 1 à 4, et 0 pour Auto.", "Shadows, reflections and lighting. In game: keys 1 to 4, and 0 for Auto."],
	d_ecran = ["En jeu, F11 passe du plein écran à la fenêtre.", "In game, F11 toggles full screen."],
	d_speaker = ["En jeu, la touche J change de speaker.", "In game, press J to change announcer."], d_langue = ["Langue de ce menu.", "Language of this menu."], d_quitter = ["", ""],
	aide = ["Flèches ou manette : choisir et changer      Entrée / A : valider", "Arrows or gamepad: select and change      Enter / A: confirm"],
	choisir = ["Choisis le fichier .cue de ton disque", "Choose the .cue file of your disc"],
	verif = ["Vérification du disque...", "Checking the disc..."], mauvais = ["Ce disque n'est pas Destruction Derby dans la version européenne attendue (SCES-00008).", "This is not the expected European Destruction Derby disc (SCES-00008)."],
	absent = ["Fichier introuvable. Choisis d'abord l'image de ton disque.", "File not found. Choose your disc image first."], sans_bin = ["Le fichier .bin indiqué dans le .cue est introuvable. Garde-les dans le même dossier.", "The .bin file named in the .cue is missing. Keep them in the same folder."],
	construire = ["Fabrication du jeu à partir de ton disque, la première fois seulement (10 à 30 minutes)", "Building the game from your disc, first time only (10 to 30 minutes)"],
	etape1 = ["Étape 1 sur 2 : lecture du disque", "Step 1 of 2: reading the disc"], etape2 = ["Étape 2 sur 2 : compilation", "Step 2 of 2: compiling"],
	echec = ["La fabrication a échoué. Détails dans build-log.txt, à côté du jeu.", "The build failed. See build-log.txt next to the game."], pas_outil = ["Fichiers de fabrication introuvables. Reprends l'archive complète.", "Build files are missing. Use the complete package."],
	ferme = ["Le jeu ne démarre pas. Vérifie l'image disque.", "The game does not start. Check the disc image."],
	vers_original = ["ORIGINAL 1995      O : Enhanced", "ORIGINAL 1995      O: Enhanced"], vers_enhanced = ["ENHANCED      O : Original", "ENHANCED      O: Original"],
	sp_on = ["Speaker américain", "US announcer"], sp_off = ["Voix d'origine", "Original voices"], sp_non = ["Fichier speaker.zip absent", "speaker.zip is missing"],
}
static func t(k: String) -> String: return T[k][0 if fr else 1]
