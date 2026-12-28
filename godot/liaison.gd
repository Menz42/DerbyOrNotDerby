class_name Liaison extends Node
# Le jeu recompile tourne en arriere-plan, fenetre cachee ; il envoie chaque image ici (dd_link_plugin.c).
signal message(d: PackedByteArray)
signal perdu
signal branche
const PORT := 4371
var srv := TCPServer.new()
var tcp: StreamPeerTCP
var tampon := PackedByteArray()
var pid := -1
var port := PORT
var attente := 0.0

func ouvrir() -> bool:
	for i in 10:
		if srv.listen(PORT + i, "127.0.0.1") == OK: port = PORT + i; return true
	return false

func lancer(exe: String, disque := "") -> bool:      # le jeu, sans aucune fenetre a l'ecran
	OS.set_environment("DD_LIAISON", str(port)); OS.set_environment("PSX_INTERNAL_RESOLUTION", "native"); OS.set_environment("PSX_GEOMETRY_CORRECTION", "0"); OS.set_environment("PSX_VSYNC", "0"); OS.set_environment("PSX_FREEZE_HEARTBEAT", "0")
	pid = OS.create_process(exe, ["--no-launcher", "--hidden-window", "--renderer", "software", "--memcard-dir", sauvegardes()] + (["--disc", disque] if disque != "" else []))
	return pid > 0

func sauvegardes() -> String:
	var d := Reglages.racine() + "saves" if Reglages.racine() != "user://" else Accueil.base() + "/saves"; DirAccess.make_dir_recursive_absolute(d); return d

func fermer() -> void:
	if tcp: tcp.disconnect_from_host(); tcp = null
	for i in 30:      # le jeu enregistre la carte memoire et se ferme seul
		if pid <= 0 or not OS.is_process_running(pid): break
		OS.delay_msec(50)
	if pid > 0 and OS.is_process_running(pid): OS.kill(pid)
	pid = -1

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_CLOSE_REQUEST or q == NOTIFICATION_PREDELETE: fermer()

func _process(dt: float) -> void:
	if tcp == null:
		if srv.is_connection_available(): tcp = srv.take_connection(); tcp.set_no_delay(true); tampon.clear(); branche.emit()
		elif pid > 0:
			attente += dt
			if attente > 1.0:
				attente = 0.0
				if not OS.is_process_running(pid): pid = -1; perdu.emit()
		return
	tcp.poll()
	if tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED: tcp = null; perdu.emit(); return
	var n := tcp.get_available_bytes()
	if n > 0: tampon.append_array(tcp.get_data(n)[1])
	var p := 0
	while p + 8 <= tampon.size():
		if tampon.decode_u32(p) != 0x314C4444: tampon.clear(); tcp.disconnect_from_host(); return
		var t := tampon.decode_u32(p + 4)
		if p + 8 + t > tampon.size(): break
		message.emit(tampon.slice(p + 8, p + 8 + t)); p += 8 + t
	if p > 0: tampon = tampon.slice(p)

func dire(m: Array) -> void:      # 12 mots de 16 bits (dd_link_plugin.c, listen_godot)
	if tcp == null: return
	var b := PackedByteArray(); b.resize(24)
	for i in m.size(): b.encode_u16(2 * i, m[i])
	tcp.put_data(b)

const TOUCHES := {KEY_UP: 4, KEY_RIGHT: 5, KEY_DOWN: 6, KEY_LEFT: 7, KEY_P: 3, KEY_TAB: 0, KEY_ENTER: 14, KEY_KP_ENTER: 14, KEY_SPACE: 14, KEY_X: 14, KEY_C: 15, KEY_BACKSPACE: 13, KEY_S: 15, KEY_D: 12, KEY_A: 10, KEY_E: 11}
var boutons := 0xFFFF
var pilote := -1      # mode essai : boutons donnes par le script
func clavier(course: bool) -> void:      # fleches, Entree / Espace = croix, C = carre, Retour = rond, D = triangle, P = Start
	var b := 0xFFFF
	for k in TOUCHES:
		if Input.is_key_pressed(k):
			var n: int = TOUCHES[k]
			if course and k == KEY_UP: n = 14          # en course : haut accelere, bas freine
			elif course and k == KEY_DOWN: n = 15
			b &= ~(1 << n)
	if pilote >= 0: b = pilote
	if b != boutons: boutons = b; dire([1, b])
