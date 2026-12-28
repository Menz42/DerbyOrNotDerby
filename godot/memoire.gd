class_name Memoire
# Memoire d'image du jeu (1024 x 512, 16 bits) et ses textures, decodees telles quelles.
var v := PackedByteArray()
var tex: ImageTexture            # la memoire entiere, pour les menus
var img: Image
var version := 0
var blocs := PackedInt32Array()      # derniere modification de chaque bloc de 64 x 32
var jeu: Liaison                     # en direct : le jeu renvoie chaque texture affinee x4
var attendues := {}                  # numero -> texture a remplacer
var fines := {}                      # contenu -> [texture affinee, texture d'origine]
var numero := 0
var _r := PackedByteArray()      # 5 bits -> 8 bits

func _init() -> void:
	blocs.resize(256); v.resize(1 << 20); img = Image.create_from_data(1024, 512, false, Image.FORMAT_RG8, v); tex = ImageTexture.create_from_image(img)
	for i in 32: _r.append((i << 3) | (i >> 2))

func ecrire(d: PackedByteArray, p: int, n: int) -> void:
	var fin := p + n; version += 1
	while p < fin:
		var x := d.decode_u16(p); var y := d.decode_u16(p + 2)
		var im := Image.create_from_data(64, 32, false, Image.FORMAT_RG8, d.slice(p + 4, p + 4100))
		img.blit_rect(im, Rect2i(0, 0, 64, 32), Vector2i(x, y)); blocs[(y >> 5) * 16 + (x >> 6)] = version; p += 4100
	v = img.get_data()

func afficher() -> void: tex.update(img)

# Rectangle (u, v, l, h) de la page tp avec la palette cl. plein : le noir transparent reste noir.
func decoder(tp: int, cl: int, r: Rect2i, plein := false) -> Image:
	var x0 := (tp & 15) * 64; var y0 := ((tp >> 4) & 1) * 256; var prof := (tp >> 7) & 3
	var pal := PackedInt32Array(); var o := PackedInt32Array(); o.resize(r.size.x * r.size.y); var k := 0
	if prof < 2:
		var c := (((cl >> 6) & 511) * 1024 + (cl & 63) * 16) * 2
		for i in (16 if prof == 0 else 256): pal.append(coul(v.decode_u16(mini(c + 2 * i, 1048574)), plein))
	for b in r.size.y:
		var l := ((y0 + ((r.position.y + b) & 255)) * 1024 + x0) * 2
		for a in r.size.x:
			var u := (r.position.x + a) & 255
			if prof == 0: var q := v[l + (u >> 1)]; o[k] = pal[(q >> 4) if u & 1 else (q & 15)]
			elif prof == 1: o[k] = pal[v[l + u]]
			else: o[k] = coul(v.decode_u16(l + u * 2), plein)
			k += 1
	return Image.create_from_data(r.size.x, r.size.y, false, Image.FORMAT_RGBA8, o.to_byte_array())

func coul(c: int, plein: bool) -> int:      # alpha 255 opaque, 128 pixel marque semi-transparent, 0 vide
	if c == 0: return 0xFF000000 if plein else 0
	return _r[c & 31] | (_r[(c >> 5) & 31] << 8) | (_r[(c >> 10) & 31] << 16) | ((0xFF if plein or not (c & 0x8000) else 0x80) << 24)

# Age du contenu d'un rectangle : sert a savoir si une texture deja prete est encore bonne.
func age(tp: int, cl: int, r: Rect2i) -> int:
	var x0 := (tp & 15) * 64; var y0 := ((tp >> 4) & 1) * 256; var d: int = [2, 1, 0, 0][(tp >> 7) & 3]; var a := 0
	for y in range((y0 + r.position.y) >> 5, ((y0 + mini(r.end.y - 1, 255)) >> 5) + 1):
		for x in range((x0 + (r.position.x >> d)) >> 6, mini((x0 + ((r.end.x - 1) >> d)) >> 6, 15) + 1): a = maxi(a, blocs[y * 16 + x])
	if d > 0: a = maxi(a, blocs[((cl >> 11) & 15) * 16 + ((cl & 63) >> 2)])
	return a

func textures(tp: int, cl: int, r: Rect2i, plein := false, opaque := false) -> Array:
	var im := decoder(tp, cl, r, plein)
	if opaque:      # le bit de transparence ne compte pas ici
		var o := im.get_data()
		for i in range(3, o.size(), 4): if o[i]: o[i] = 255
		im = Image.create_from_data(r.size.x, r.size.y, false, Image.FORMAT_RGBA8, o)
	var cle := [r.size, hash(im.get_data())]
	if fines.has(cle): return fines[cle]
	var o2 := im.duplicate() as Image; o2.generate_mipmaps(); im.generate_mipmaps()
	var t := [ImageTexture.create_from_image(im), ImageTexture.create_from_image(o2)]; fines[cle] = t
	if jeu and jeu.tcp:
		numero += 1; attendues[numero] = t[0]
		jeu.dire([2, numero & 0xFFFF, numero >> 16, tp, cl, r.position.x, r.position.y, r.size.x, r.size.y, 1 if plein else 0])
	elif hors_ligne.has(cle): fine(t[0], hors_ligne[cle])
	else: demandes.append([cle, o2])
	return t

var livrees := {}                    # images demandees par Circuit
func commander(tp: int, cl: int, r: Rect2i, plein := false) -> int:
	numero += 1; attendues[numero] = null; jeu.dire([2, numero & 0xFFFF, numero >> 16, tp, cl, r.position.x, r.position.y, r.size.x, r.size.y, 1 if plein else 0]); return numero

var hors_ligne := {}                 # scenes arretees : textures preparees d'avance
var demandes := []
func fine(t: ImageTexture, im: Image) -> void: im.generate_mipmaps(); t.set_image(im)
func recue(d: PackedByteArray, p: int, n: int) -> void:
	var k := d.decode_u32(p)
	if not attendues.has(k): return
	var im := Image.create_from_data(d.decode_u32(p + 4), d.decode_u32(p + 8), false, Image.FORMAT_RGBA8, d.slice(p + 12, p + n))
	if attendues[k] == null: livrees[k] = im
	else: fine(attendues[k], im)
	attendues.erase(k)
