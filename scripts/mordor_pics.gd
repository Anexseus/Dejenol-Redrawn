class_name MordorPics
extends RefCounted
## Monsterbilleder fra spillerens egen Mordor-kopi.
##  - SSAVER/MON<n>.BMP: billede nr. n i 300x300 (pauseskærmens udgave).
##  - DATA/MG11.DLL: et ark med alle billeder i 60x60 (10 pr. række).
## Billederne gemmes som PNG i brugermappen, så de kun skal læses én gang.

const DIR := "user://mordor_pics"

static var _cache := {}


## Billedet til et monster i kampvinduet, fangehullet m.m.: vores egen figur (første idle-billede,
## beskåret og lagt på en mørk baggrund), hvis den findes og indstillingen er slået til,
## ellers originalens illustration.
static var _own_mon := {}


static func monster_texture(m: Dictionary) -> Texture2D:
	if Display.own_monster_pics:
		var MS = load("res://scripts/monster_sprites_3d.gd")
		var art: String = MS.art_for(m)
		if art != "":
			if not _own_mon.has(art):
				_own_mon[art] = _still(MS.frames(art, "idle"))
			if _own_mon[art] != null:
				return _own_mon[art]
	var MS2 = load("res://scripts/monster_sprites_3d.gd")
	if MS2.unidentified(m):
		# Originalens billede af det monster, gruppen tror, den ser – ikke det rigtige.
		var sm: Dictionary = MS2.shown_monster(m)
		if not sm.is_empty():
			return texture(int(sm.get("pic", 0)))
	return texture(int(m.get("pic", 0)))


static func _still(frames: Array) -> Texture2D:
	if frames.is_empty():
		return null
	var src: Image = (frames[0] as Texture2D).get_image()
	if src == null:
		return null
	src = src.duplicate()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var used := src.get_used_rect()
	if used.size.x <= 0:
		return null
	# Kvadratisk udsnit om figuren med lidt luft, så små monstre også fylder billedet.
	var side := maxi(used.size.x, used.size.y) + 16
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var cx := side / 2.0
	for y in side:
		for x in side:
			var d := Vector2(x - cx, y - cx * 0.9).length() / side
			var v := clampf(0.2 - d * 0.22, 0.05, 0.2)
			out.set_pixel(x, y, Color(v * 1.15, v, v * 0.85))
	var at := Vector2i((side - used.size.x) / 2, side - used.size.y - 6)
	out.blend_rect(src, used, at)
	out.resize(160, 160, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(out)


static func path_for(pic: int) -> String:
	return "%s/mon_%d.png" % [DIR, pic]


## Hent billedet til monster-billednummer `pic` (1-baseret), eller null.
static func texture(pic: int) -> Texture2D:
	if pic <= 0:
		return null
	if _cache.has(pic):
		return _cache[pic]
	var tex: Texture2D = hd_texture("mon_%d" % pic)
	if tex != null:
		_cache[pic] = tex
		return tex
	var p := path_for(pic)
	if FileAccess.file_exists(p):
		var img := Image.load_from_file(ProjectSettings.globalize_path(p))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_cache[pic] = tex
	return tex


static func clear() -> void:
	_cache.clear()
	_ui_cache.clear()
	_icon_tex.clear()
	_portraits.clear()


## Den opskalerede udgave fra res://hd, hvis HD er slået til og den findes.
static func hd_texture(name: String) -> Texture2D:
	Display.load_settings()
	if not Display.hd:
		return null
	var path := "res://hd/%s.png" % name
	if not ResourceLoader.exists(path):
		return null
	# Med mipmaps, så de store billeder også ser pæne ud, når de vises små.
	var src: Texture2D = load(path)
	var img := src.get_image()
	if img == null:
		return src
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static var _ui_cache := {}


## Originalens brugerflade-grafik (bygninger, baggrund osv.), fx ui_texture("bank").
static func ui_texture(name: String) -> Texture2D:
	if _ui_cache.has(name):
		return _ui_cache[name]
	if Display.fantasy_ui:
		var fp := fantasy_ui_path(name)
		if fp != "":
			_ui_cache[name] = load(fp)
			return _ui_cache[name]
	# Baggrunden lægges som fliser i sin egen størrelse, så den beholder originalens.
	var tex: Texture2D = hd_texture("ui_" + name) if name != "bg" else null
	if tex != null:
		_ui_cache[name] = tex
		return tex
	var p := "%s/ui_%s.png" % [DIR, name]
	if FileAccess.file_exists(p):
		var img := Image.load_from_file(ProjectSettings.globalize_path(p))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	# Spillets egne billeder i samme stil (fx Tavernaen).
	if tex == null and ResourceLoader.exists("res://art/ui_%s.png" % name):
		tex = load("res://art/ui_%s.png" % name)
	_ui_cache[name] = tex
	return tex


## Vores egne UI-billeder (own_art/ui), når fantasy-brugerfladen er slået til.
const FANTASY_UI := {"store": "town/store", "morgue": "town/morgue", "guilds": "town/guilds",
	"dungeon": "town/dungeon", "confine": "town/confine", "seer": "town/seer", "bank": "town/bank",
	"tavern": "town/tavern", "exit": "town/exit", "library": "town/library", "inn": "town/inn",
	"bg": "bg/bg_tile", "menu": "bg/title_bg", "skull": "icons/skull", "peace": "icons/peace",
	"box": "icons/box", "chest": "icons/chest", "locked": "icons/locked", "chest_open": "icons/chest_open"}


static func fantasy_ui_path(name: String) -> String:
	if not FANTASY_UI.has(name):
		return ""
	var p := "res://own_art/ui/%s.png" % FANTASY_UI[name]
	return p if ResourceLoader.exists(p) else ""


static func clear_ui_cache() -> void:
	_ui_cache.clear()


static func ui_image(name: String) -> Image:
	var p := "%s/ui_%s.png" % [DIR, name]
	if not FileAccess.file_exists(p):
		return null
	return Image.load_from_file(ProjectSettings.globalize_path(p))


## Bygningsbilleder, baggrund og menubillede fra MORDOR.EXE samt en væg fra MG11.DLL.
static func import_ui(folder: String) -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var count := 0
	var exe := MordorImport.find_file(folder, "MORDOR.EXE")
	if exe != "":
		var b := FileAccess.get_file_as_bytes(exe)
		var buildings := ["dungeon", "guilds", "seer", "morgue", "bank", "store", "confine"]
		var bi := 0
		for off in find_bmps(b):
			var w := b.decode_s32(off + 18)
			var h := absi(b.decode_s32(off + 22))
			var name := ""
			if w == 120 and h == 87 and bi < buildings.size():
				name = buildings[bi]
				bi += 1
			elif w == 120 and h == 42:
				name = "exit"
			elif w == 100 and h == 100:
				name = "bg"
			elif w == 600 and h == 400:
				name = "menu"
			elif w == 300 and h == 300:
				name = "figure"
			if name == "":
				continue
			var img := decode_bmp(b, off)
			if img != null:
				img.save_png(ProjectSettings.globalize_path("%s/ui_%s.png" % [DIR, name]))
				count += 1
	var dll := MordorImport.find_file(folder, "MG11.DLL")
	if dll != "":
		var b2 := FileAccess.get_file_as_bytes(dll)
		for off in find_bmps(b2):
			if b2.decode_s32(off + 18) == 270 and absi(b2.decode_s32(off + 22)) == 45:
				# Originalens ikoner: dødningehoved, fred, kasse, kiste, magisk låst, dæmon.
				var icons := decode_bmp(b2, off)
				if icons != null:
					var names := ["skull", "peace", "box", "chest", "locked", "demon"]
					for i in names.size():
						icons.get_region(Rect2i(i * 45, 0, 45, 45)).save_png(
							ProjectSettings.globalize_path("%s/ui_%s.png" % [DIR, names[i]]))
					count += 1
			# Automappets ikoner ("PICS", 405x15): celle n = feltets bit n (AutomapPics).
			if b2.decode_s32(off + 18) == 405 and absi(b2.decode_s32(off + 22)) == 15:
				var pics := decode_bmp(b2, off)
				if pics != null:
					pics.save_png(ProjectSettings.globalize_path(DIR + "/ui_automap.png"))
					count += 1
			# Tågen ("FOG", 50x50): lægges som fliser over hele billedet, når man står i tåge.
			# Vand ("WATR", 50x20) og kviksand ("QSND", 50x18): en stribe nederst i billedet.
			var bw := b2.decode_s32(off + 18)
			var bh := absi(b2.decode_s32(off + 22))
			if bw == 50 and bh in [50, 20, 18]:
				var ov := decode_bmp(b2, off)
				if ov != null:
					var nm := {50: "fog", 20: "water", 18: "quicksand"}[bh] as String
					ov.save_png(ProjectSettings.globalize_path(DIR + "/ui_%s.png" % nm))
					count += 1
			if b2.decode_s32(off + 18) == 1250 and absi(b2.decode_s32(off + 22)) == 200:
				var strip := decode_bmp(b2, off)
				if strip != null:
					strip.get_region(Rect2i(750, 16, 82, 68)).save_png(
						ProjectSettings.globalize_path(DIR + "/ui_wall.png"))
					strip.get_region(Rect2i(750, 86, 82, 14)).save_png(
						ProjectSettings.globalize_path(DIR + "/ui_floor.png"))
					strip.get_region(Rect2i(750, 0, 82, 14)).save_png(
						ProjectSettings.globalize_path(DIR + "/ui_ceiling.png"))
					count += 3
	return count


## Læs en 8-bit BMP (ukomprimeret eller RLE8) fra `b` med start ved `off`.
static func decode_bmp(b: PackedByteArray, off: int) -> Image:
	if off + 54 > b.size() or b[off] != 0x42 or b[off + 1] != 0x4D:
		return null
	var data_off := off + b.decode_u32(off + 10)
	var dib := b.decode_u32(off + 14)
	var w := b.decode_s32(off + 18)
	var h := b.decode_s32(off + 22)
	var bpp := b.decode_u16(off + 28)
	var comp := b.decode_u32(off + 30)
	var ncol := b.decode_u32(off + 46)
	if bpp != 8 or w <= 0 or w > 4096 or h == 0 or absi(h) > 4096:
		return null
	if ncol == 0:
		ncol = 256
	var top_down := h < 0
	h = absi(h)
	var pal := PackedByteArray()
	pal.resize(256 * 3)
	var po := off + 14 + dib
	for i in mini(ncol, 256):
		pal[i * 3] = b[po + i * 4 + 2]
		pal[i * 3 + 1] = b[po + i * 4 + 1]
		pal[i * 3 + 2] = b[po + i * 4]
	var idx := PackedByteArray()
	idx.resize(w * h)
	if comp == 0:
		var stride := (w + 3) & ~3
		for row in h:
			var src := data_off + row * stride
			if src + w > b.size():
				break
			var y := row if top_down else h - 1 - row
			for x in w:
				idx[y * w + x] = b[src + x]
	elif comp == 1:
		var p := data_off
		var x := 0
		var row := 0
		while p + 1 < b.size() and row < h:
			var n := b[p]
			var v := b[p + 1]
			p += 2
			if n > 0:
				var y := row if top_down else h - 1 - row
				for k in n:
					if x < w:
						idx[y * w + x] = v
					x += 1
			elif v == 0:
				x = 0
				row += 1
			elif v == 1:
				break
			elif v == 2:
				if p + 1 >= b.size():
					break
				x += b[p]
				row += b[p + 1]
				p += 2
			else:
				var y := row if top_down else h - 1 - row
				for k in v:
					if x < w and row < h and p + k < b.size():
						idx[y * w + x] = b[p + k]
					x += 1
				p += v + (v & 1)
	else:
		return null
	var rgb := PackedByteArray()
	rgb.resize(w * h * 3)
	for i in w * h:
		var c := idx[i] * 3
		rgb[i * 3] = pal[c]
		rgb[i * 3 + 1] = pal[c + 1]
		rgb[i * 3 + 2] = pal[c + 2]
	return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, rgb)


## Find alle BMP-billeder i en fil (fx MG11.DLL) og returnér deres startpositioner.
static func find_bmps(b: PackedByteArray) -> Array:
	var out := []
	var i := 0
	while i + 30 < b.size():
		if b[i] == 0x42 and b[i + 1] == 0x4D and b.decode_u32(i + 14) == 40 and b.decode_u16(i + 28) == 8:
			out.append(i)
			i += 54
		else:
			i += 1
	return out


## Læs billederne ind og gem dem som PNG. Returnerer antal billeder.
## Kører gerne i en baggrundstråd – den rører ikke scenetræet.
static func import_all(folder: String, max_pic: int) -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var atlas: Image = null
	var dll := MordorImport.find_file(folder, "MG11.DLL")
	if dll != "":
		var b := FileAccess.get_file_as_bytes(dll)
		for off in find_bmps(b):
			if b.decode_s32(off + 18) == 600 and absi(b.decode_s32(off + 22)) == 540:
				atlas = decode_bmp(b, off)
				break
	var ssaver := ""
	for sub in ["SSAVER", "ssaver", "Ssaver"]:
		var p := folder.path_join(sub)
		if DirAccess.dir_exists_absolute(p):
			ssaver = p
			break
	var count := 0
	for pic in range(1, max_pic + 1):
		var img: Image = null
		if ssaver != "":
			var f := ssaver.path_join("MON%d.BMP" % pic)
			if FileAccess.file_exists(f):
				img = decode_bmp(FileAccess.get_file_as_bytes(f), 0)
		if img == null and atlas != null:
			var k := pic - 1
			var tx := (k % 10) * 60
			var ty := (k / 10) * 60
			if ty + 60 <= atlas.get_height():
				img = atlas.get_region(Rect2i(tx, ty, 60, 60))
				img.resize(180, 180, Image.INTERPOLATE_NEAREST)
		if img != null:
			img.save_png(ProjectSettings.globalize_path(path_for(pic)))
			count += 1
	return count


# --- Genstandsikoner (fra Mordor II) -----------------------------------------------
## Mordor II har et 50×50-ikon for hver genstand (MGRAPH32.DLL, bitmap 1000-1078). De ligger i
## res://item_icons som icon_0..icon_78.png, og map.json siger, hvilket ikon hver genstand fra
## Mordor 1 har: efter navn (Mordor II's MDATA3, felt 254), ellers efter genstandstype.

const ICON_DIR := "res://item_icons"
static var _icon_map := {}
static var _icon_tex := {}


static func _icons() -> Dictionary:
	if _icon_map.is_empty():
		var p := ICON_DIR.path_join("map.json")
		if FileAccess.file_exists(p):
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if typeof(d) == TYPE_DICTIONARY:
				_icon_map = d
		if _icon_map.is_empty():
			_icon_map = {"names": {}, "itype": {}, "type": {}}
	return _icon_map


# --- Egne billeder (own_art) -------------------------------------------------------------
## Modden har sine egne portrætter og ikoner, tegnet til den (dev/own_art_src). De bruges, når
## spilleren ikke har Mordor II's billeder, eller når "Own Pictures" er slået til i Options.
const OWN_DIR := "res://own_art"
const OWN_TYPE := {"weapon": 3, "armor": 10, "potion": 23, "stat": 23, "misc": 33}
static var _own_tex := {}


static func use_own() -> bool:
	Display.load_settings()
	return Display.own_pics or m2_state() == ""


static func clear_pic_cache() -> void:
	_icon_tex.clear()
	_portraits.clear()
	_own_tex.clear()


static func _own(path: String) -> Texture2D:
	if _own_tex.has(path):
		return _own_tex[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_own_tex[path] = tex
	return tex


## Genstandens eget ikon i Modern UI (own_art/icons/items/item_<id>.png, Christians egne billeder), når den er
## identificeret til mindst niveau 2. Ellers, eller hvis billedet mangler, typens generiske ikon
## (Game.ITEM_TYPE_NAMES). Mana-drikke får kun den blå flaske, når de er identificeret, så farven ikke
## afslører dem.
const OWN_ITEM_DIR := "res://own_art/icons/items"
const OWN_SPELL_DIR := "res://own_art/icons/spells"


## Er besværgelsesikonerne lagt ind? (Ellers reserveres der ikke plads til dem i listerne.)
static func has_spell_icons() -> bool:
	return ResourceLoader.exists(OWN_SPELL_DIR.path_join("spell_s1.png"))


## Besværgelsens eget ikon (own_art/icons/spells/spell_<nøgle>.png, Christians egne billeder), eller null.
static func spell_icon(sid: String) -> Texture2D:
	var p := OWN_SPELL_DIR.path_join("spell_%s.png" % sid)
	return _own(p) if ResourceLoader.exists(p) else null


static func own_item_icon(it: Dictionary, base: String = "", generic: bool = false) -> Texture2D:
	# Kun Modern UI; det klassiske udseende beholder typeikonerne.
	if not generic and base != "" and Display.modern:
		var p := OWN_ITEM_DIR.path_join("item_%s.png" % base)
		if ResourceLoader.exists(p):
			return _own(p)
	var t := int(it.get("itype", -1))
	if String(it.get("type", "")) == "mana" and not generic:
		return _own(OWN_DIR.path_join("icons/mana.png"))
	if t < 0 or t > 34:
		t = int(OWN_TYPE.get(String(it.get("type", "")), 33))
	return _own(OWN_DIR.path_join("icons/type_%d.png" % t))


## Ikonet til genstanden `id`. Med `generic` (identificeret under niveau 2) kun typens ikon.
static func item_icon(id: String, generic: bool = false) -> Texture2D:
	var base := id.split("@")[0]
	if not DB.ITEMS.has(base):
		return null
	var it: Dictionary = DB.ITEMS[base]
	# Mordor II-ikonerne hører til det klassiske udseende; Modern UI bruger altid vores egne.
	if Display.modern or use_own():
		return own_item_icon(it, base, generic)
	var m := _icons()
	var n := -1
	if not generic:
		n = int(m["names"].get(String(it.get("name_en", it.get("en", it["name"]))), m["names"].get(String(it["name"]), -1)))
	if n < 0:
		n = int(m["itype"].get(str(int(it.get("itype", -1))), -1))
	if n < 0:
		n = int(m["type"].get(String(it.get("type", "")), -1))
	if n <= 0:
		return null
	if _icon_tex.has(n):
		return _icon_tex[n]
	var hdt := hd_texture("icon_%d" % (n - 1))
	if hdt != null:
		_icon_tex[n] = hdt
		return hdt
	var tex := _m2_tex(ICON_DIR.path_join("icon_%d.png" % (n - 1)), "icon_%d" % (n - 1))
	_icon_tex[n] = tex
	return tex


# --- Portrætter ---------------------------------------------------------------------
## 1-24: Mordor II's "Character Sketch" (MGRAPH32.DLL, bitmap 1-24) i res://portraits, 1-8 kvinder og
## 9-24 mænd. Med egne billeder vises de gamle own_art-portrætter 1-24 i stedet.
## 25-78: moddens malede raceportrætter (own_art/portraits/races) og 79-132: moddens skitser
## (own_art/portraits/sketch), begge uden baggrund og med seks pr. race i RACE_KEYS' rækkefølge:
## kvinde 1-3 og mand 1-3.
const M2_PORTRAITS := 24
const RACE_KEYS := ["human", "elf", "giant", "gnome", "dwarf", "ogre", "morloch", "osiri", "troll"]
const PER_RACE := 6
const SET_SIZE := PER_RACE * 9
## Stilarter: "m2" (Mordor II), "painted" og "sketch".
const RACE_FIRST := 25
const SKETCH_FIRST := RACE_FIRST + SET_SIZE
const PORTRAITS := SKETCH_FIRST - 1 + SET_SIZE
const STYLE_FIRST := {"painted": RACE_FIRST, "sketch": SKETCH_FIRST}
static var _portraits := {}


## Racens nøgle i RACE_KEYS ud fra race-id'et ("human", "r_human" ...). Ukendte racer bliver mennesker.
static func race_key(race: String) -> String:
	var k := race.to_lower().trim_prefix("r_")
	return k if k in RACE_KEYS else "human"


## Raceportrættets nummer: k = 0-2 inden for køn, style "painted" eller "sketch".
static func race_portrait(race: String, gender: String, k: int = 0, style: String = "painted") -> int:
	return int(STYLE_FIRST.get(style, RACE_FIRST)) + RACE_KEYS.find(race_key(race)) * PER_RACE \
		+ (3 if gender == "m" else 0) + clampi(k, 0, 2)


static func is_race_portrait(n: int) -> bool:
	return n >= RACE_FIRST and n <= PORTRAITS


static func style_of(n: int) -> String:
	if n >= SKETCH_FIRST:
		return "sketch"
	return "painted" if n >= RACE_FIRST else "m2"


## [racenøgle, køn, 1-3] for et raceportræt.
static func _race_info(n: int) -> Array:
	var r := (n - RACE_FIRST) % SET_SIZE
	return [RACE_KEYS[r / PER_RACE], "f" if (r % PER_RACE) < 3 else "m", (r % 3) + 1]


## Classic mode med Mordor II's billeder (styrer kun startportrættet).
static func m2_mode() -> bool:
	return not (Display.modern or use_own())


## 0 = intet portræt (None).
const NO_PORTRAIT := 0


## Startportrættet for en ny figur: i Modern UI racens første maleri af det køn, i classic mode
## Mordor II's første (1/9), eller racens skitse, hvis Mordor II ikke bruges.
static func default_portrait(gender: String, race: String = "human") -> int:
	if m2_mode():
		return 1 if gender == "f" else 9
	return race_portrait(race, gender, 0, "painted" if Display.modern else "sketch")


## Stilarterne, man kan vælge imellem: malerier og skitser altid, og Mordor II's portrætter,
## når de findes (og "Own Pictures" ikke er slået til). Tilstandens egen stil står først.
static func styles() -> Array:
	var out := ["sketch", "painted"] if not Display.modern else ["painted", "sketch"]
	if not use_own():
		if Display.modern:
			out.append("m2")
		else:
			out.push_front("m2")
	return out


## De portrætter, man kan vælge imellem i den nuværende tilstand. (None vælges for sig.)
static func portrait_list() -> Array:
	var out := []
	for st in styles():
		if st == "m2":
			out.append_array(range(1, M2_PORTRAITS + 1))
		else:
			out.append_array(range(int(STYLE_FIRST[st]), int(STYLE_FIRST[st]) + SET_SIZE))
	return out


## Racens seks portrætter i én stil, eller kun de tre af det ene køn.
static func race_portraits(race: String, gender: String = "", style: String = "painted") -> Array:
	var out := []
	for g in (["f", "m"] if gender == "" else [gender]):
		for k in 3:
			out.append(race_portrait(race, g, k, style))
	return out


## Portrætterne til vælgerens filtre; "" = alle. Mordor II's 24 har ingen race og kommer
## kun med, når alle racer vises.
static func filter_portraits(race: String, gender: String, style: String = "") -> Array:
	var out := []
	for n in portrait_list():
		if style != "" and style_of(n) != style:
			continue
		if is_race_portrait(n):
			var info := _race_info(n)
			if race != "" and info[0] != race_key(race):
				continue
			if gender != "" and info[1] != gender:
				continue
		else:
			if race != "":
				continue
			if gender != "" and (("f" if n <= 8 else "m") != gender):
				continue
		out.append(n)
	return out


## Racens navn som i spillet (fx "Dværg" på dansk), ellers nøglen med stort.
static func race_label(key: String) -> String:
	for id in DB.RACES:
		if race_key(String(id)) == key and String(id).to_lower().trim_prefix("r_") == key:
			return String(DB.RACES[id].get("name", key.capitalize()))
	return key.capitalize()


## Stilartens navn til dropdownen.
static func style_label(style: String) -> String:
	return {"m2": "Mordor II", "painted": "Painted", "sketch": "Sketch"}.get(style, style)


## Tekst til portrættet, fx "Dwarf, Female 2 (Sketch)".
static func portrait_name(n: int) -> String:
	if not is_race_portrait(n):
		return "Portrait %d" % n
	var info := _race_info(n)
	var sex := "Female" if info[1] == "f" else "Male"
	return "%s, %s %d (%s)" % [String(info[0]).capitalize(), Lang.t(sex), info[2], Lang.t(style_label(style_of(n)))]


## Det næste (step = 1) eller forrige (step = -1) portræt i listen.
static func step_portrait(n: int, step: int) -> int:
	var lst := portrait_list()
	var i := lst.find(n)
	if i < 0:
		return lst[0]
	return lst[posmod(i + step, lst.size())]


static func portrait(n: int) -> Texture2D:
	if n == NO_PORTRAIT:
		return null
	n = clampi(n, 1, PORTRAITS)
	if is_race_portrait(n):
		var info := _race_info(n)
		if style_of(n) == "sketch":
			return _own(OWN_DIR.path_join("portraits/sketch/legacy_%s_%s%d.png" % info))
		return _own(OWN_DIR.path_join("portraits/races/portrait_%s_%s%d.png" % info))
	# Mordor II's portrætter, når de findes; ellers (gamle figurer) moddens gamle egne 1-24.
	if use_own():
		return _own(OWN_DIR.path_join("portraits/portrait_%d.png" % n))
	if _portraits.has(n):
		return _portraits[n]
	var hdt := hd_texture("portrait_%d" % n)
	if hdt != null:
		_portraits[n] = hdt
		return hdt
	var tex := _m2_tex("res://portraits/portrait_%d.png" % n, "portrait_%d" % n)
	_portraits[n] = tex
	return tex


# --- Import fra Mordor II ------------------------------------------------------------
## Mordor II's billeder kan følge med i spillet (res://item_icons og res://portraits) eller
## – i en udgave uden originalens filer – hentes fra brugerens egen Mordor II. Så læses de
## direkte ud af MGRAPH32.DLL og gemmes i user://mordor_pics som m2_icon_N / m2_portrait_N.

const M2_ICONS := 79
## Steder, Mordor II normalt ligger. Findes den, hentes billederne selv første gang.
const M2_PATHS := ["C:/Program Files (x86)/Mordor II", "C:/Program Files/Mordor II", "C:/Mordor II", "C:/MORDOR2"]


## Det indbyggede billede, ellers det importerede, ellers null.
static func _m2_tex(res_path: String, name: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path)
	var up := "%s/m2_%s.png" % [DIR, name]
	if not FileAccess.file_exists(up):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(up))
	return ImageTexture.create_from_image(img) if img != null else null


## "builtin", "imported" eller "" (ingen Mordor II-billeder).
static func m2_state() -> String:
	if ResourceLoader.exists("res://portraits/portrait_1.png"):
		return "builtin"
	if FileAccess.file_exists("%s/m2_portrait_1.png" % DIR) and FileAccess.file_exists("%s/m2_icon_0.png" % DIR):
		return "imported"
	return ""


## Mordor II-mappen på et af de sædvanlige steder, eller "".
static func find_m2() -> String:
	for p in M2_PATHS:
		if MordorImport.find_file(p, "MGRAPH32.DLL") != "":
			return p
	return ""


## Hent ikoner og portrætter fra Mordor II i `folder`. Giver {"ok", "msg"}.
static func import_m2(folder: String) -> Dictionary:
	var dll := MordorImport.find_file(folder, "MGRAPH32.DLL")
	if dll == "":
		return {"ok": false, "msg": "MGRAPH32.DLL was not found in %s." % folder}
	var res := pe_bitmaps(FileAccess.get_file_as_bytes(dll))
	if res.is_empty():
		return {"ok": false, "msg": "Could not read the pictures in MGRAPH32.DLL."}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var icons := 0
	var portraits := 0
	for i in M2_ICONS:
		var img := decode_dib(res.get(1000 + i, PackedByteArray()))
		if img != null:
			img.save_png(ProjectSettings.globalize_path("%s/m2_icon_%d.png" % [DIR, i]))
			icons += 1
	for n in range(1, M2_PORTRAITS + 1):
		var img := decode_dib(res.get(n, PackedByteArray()))
		if img != null:
			img.save_png(ProjectSettings.globalize_path("%s/m2_portrait_%d.png" % [DIR, n]))
			portraits += 1
	_icon_tex.clear()
	_portraits.clear()
	if icons == 0 and portraits == 0:
		return {"ok": false, "msg": "No pictures were found in MGRAPH32.DLL."}
	return {"ok": true, "msg": "Mordor II: %d item icons and %d portraits imported." % [icons, portraits]}


## Alle bitmap-ressourcer (RT_BITMAP = 2) i en 32-bit Windows-DLL: id -> DIB (uden filhoved).
static func pe_bitmaps(b: PackedByteArray) -> Dictionary:
	var out := {}
	if b.size() < 0x40 or b[0] != 0x4D or b[1] != 0x5A:
		return out
	var pe := b.decode_u32(0x3C)
	if pe + 24 > b.size() or b.decode_u32(pe) != 0x4550:
		return out
	var nsec := b.decode_u16(pe + 6)
	var opt := pe + 24
	var opt_size := b.decode_u16(pe + 20)
	var magic := b.decode_u16(opt)
	var dd := opt + (96 if magic == 0x10b else 112)
	var res_rva := b.decode_u32(dd + 2 * 8)
	if res_rva == 0:
		return out
	var secs := []
	var so := opt + opt_size
	for i in nsec:
		var s := so + i * 40
		secs.append([b.decode_u32(s + 12), maxi(b.decode_u32(s + 8), b.decode_u32(s + 16)), b.decode_u32(s + 20)])
	var to_off := func(rva: int) -> int:
		for s in secs:
			if rva >= int(s[0]) and rva < int(s[0]) + int(s[1]):
				return rva - int(s[0]) + int(s[2])
		return -1
	var root: int = to_off.call(res_rva)
	if root < 0:
		return out
	# Niveau 1: typer. Find RT_BITMAP.
	for e in _res_entries(b, root):
		if e[0] != 2 or not e[2]:
			continue
		# Niveau 2: id'er, niveau 3: sprog (den første).
		for e2 in _res_entries(b, root + int(e[1])):
			if not e2[2]:
				continue
			var langs := _res_entries(b, root + int(e2[1]))
			if langs.is_empty() or langs[0][2]:
				continue
			var de := root + int(langs[0][1])
			var off: int = to_off.call(b.decode_u32(de))
			var size := b.decode_u32(de + 4)
			if off >= 0 and off + size <= b.size():
				out[int(e2[0])] = b.slice(off, off + size)
	return out


## [id, offset, er_mappe] for hver post i en ressourcemappe.
static func _res_entries(b: PackedByteArray, d: int) -> Array:
	var r := []
	if d + 16 > b.size():
		return r
	var n := b.decode_u16(d + 12) + b.decode_u16(d + 14)
	for i in n:
		var e := d + 16 + i * 8
		if e + 8 > b.size():
			break
		var nm := b.decode_u32(e)
		var od := b.decode_u32(e + 4)
		r.append([nm if nm < 0x80000000 else -1, od & 0x7FFFFFFF, od >= 0x80000000])
	return r


## En DIB (BITMAPINFOHEADER + farver + pixels), 8 eller 24 bit, ukomprimeret.
static func decode_dib(b: PackedByteArray) -> Image:
	if b.size() < 40:
		return null
	var hs := b.decode_u32(0)
	var w := b.decode_s32(4)
	var h := b.decode_s32(8)
	var bpp := b.decode_u16(14)
	var comp := b.decode_u32(16)
	if comp != 0 or w <= 0 or w > 4096 or h == 0 or absi(h) > 4096 or not bpp in [8, 24]:
		return null
	var top_down := h < 0
	h = absi(h)
	var ncol := b.decode_u32(32)
	if bpp == 8 and ncol == 0:
		ncol = 256
	if bpp == 24:
		ncol = 0
	var pix := hs + ncol * 4
	var stride := ((w * bpp / 8) + 3) & ~3
	if pix + stride * h > b.size():
		return null
	var rgb := PackedByteArray()
	rgb.resize(w * h * 3)
	for row in h:
		var y := row if top_down else h - 1 - row
		var src := pix + row * stride
		var dst := y * w * 3
		for x in w:
			if bpp == 8:
				var p := hs + b[src + x] * 4
				rgb[dst] = b[p + 2]
				rgb[dst + 1] = b[p + 1]
				rgb[dst + 2] = b[p]
			else:
				var s := src + x * 3
				rgb[dst] = b[s + 2]
				rgb[dst + 1] = b[s + 1]
				rgb[dst + 2] = b[s]
			dst += 3
	return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, rgb)


## Figurens portræt. Classic mode med Mordor II viser kun dens 24, ellers raceportrætterne; et
## portræt fra den anden tilstand vises som tilstandens startportræt. 0 = None.
static func portrait_of(c: Dictionary) -> int:
	var g := String(c.get("gender", "m"))
	var race := String(c.get("race", "human"))
	if c.has("portrait") and int(c["portrait"]) == NO_PORTRAIT:
		return NO_PORTRAIT
	var n := int(c.get("portrait", -1))
	# Et portræt fra den anden tilstand bliver til tilstandens eget startportræt.
	if n in portrait_list():
		return n
	return default_portrait(g, race)
