class_name Liaison extends Node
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

func lancer(exe: String, disque := "") -> bool:
	OS.set_environment("DD_LIAISON", str(port)); OS.set_environment("PSX_INTERNAL_RESOLUTION", "native"); OS.set_environment("PSX_GEOMETRY_CORRECTION", "0"); OS.set_environment("PSX_VSYNC", "0"); OS.set_environment("PSX_FREEZE_HEARTBEAT", "0")
	pid = OS.create_process(exe, ["--no-launcher", "--hidden-window", "--renderer", "software", "--memcard-dir", sauvegardes()] + (["--disc", disque] if disque != "" else []))
	return pid > 0

func sauvegardes() -> String:
	var d := Reglages.racine() + "saves" if Reglages.racine() != "user://" else Accueil.base() + "/saves"; DirAccess.make_dir_recursive_absolute(d); return d

func fermer() -> void:
	if tcp: tcp.disconnect_from_host(); tcp = null
	for i in 30:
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
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < 12000:
		var n := tcp.get_available_bytes()
		if n <= 0: break
		tampon.append_array(tcp.get_data(n)[1])
	var p := 0
	while p + 8 <= tampon.size():
		if tampon.decode_u32(p) != 827081796: tampon.clear(); tcp.disconnect_from_host(); return
		var t := tampon.decode_u32(p + 4)
		if p + 8 + t > tampon.size(): break
		message.emit(tampon.slice(p + 8, p + 8 + t)); p += 8 + t
	if p > 0: tampon = tampon.slice(p)

func dire(m: Array) -> void:
	if tcp == null: return
	var b := PackedByteArray(); b.resize(24)
	for i in m.size(): b.encode_u16(2 * i, m[i])
	tcp.put_data(b)

const TOUCHES := {KEY_UP: 4, KEY_RIGHT: 5, KEY_DOWN: 6, KEY_LEFT: 7, KEY_P: 3, KEY_TAB: 0, KEY_ENTER: 14, KEY_KP_ENTER: 14, KEY_SPACE: 14, KEY_X: 14, KEY_C: 15, KEY_BACKSPACE: 13, KEY_S: 15, KEY_D: 12, KEY_A: 10, KEY_E: 11}
var boutons := 65535
var sourd := false
var passe := false
func passer(oui: bool) -> void: passe = oui
var pilote := -1
func clavier(course: bool) -> void:
	var b := 65535
	if sourd:
		if boutons != 65535: boutons = 65535; dire([1, boutons])
		return
	for k in TOUCHES:
		if Input.is_key_pressed(k):
			var n: int = TOUCHES[k]
			if course and k == KEY_UP: n = 14
			elif course and k == KEY_DOWN: n = 15
			b &= ~(1 << n)
	if pilote >= 0: b = pilote
	if passe: b &= ~((1 << 14) | (1 << 3)); passe = false
	if b != boutons: boutons = b; dire([1, b])
