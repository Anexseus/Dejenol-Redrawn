extends Node
## All the game's fixed data: races, guilds, items, spells and monsters.

const BASE_MAX_DEPTH := 4

## As in the original: one item of each kind (gloves, boots, ring ...) can be worn at a time.
const SLOTS := ["weapon", "armor", "shield", "head", "hands", "cloak", "bracers", "belt",
	"boots", "ring", "amulet", "extra", "misc1", "misc2", "misc3", "misc4"]
const SLOT_NAMES := {"weapon": "Våben", "armor": "Rustning", "shield": "Skjold", "head": "Hoved",
	"hands": "Hænder", "cloak": "Kappe", "bracers": "Armskinner", "belt": "Bælte",
	"boots": "Støvler", "ring": "Ring", "amulet": "Amulet", "extra": "Smykke/tøj",
	"misc1": "Andet", "misc2": "Andet", "misc3": "Andet", "misc4": "Andet"}
## The import's (Danish) type name -> place on the body.
const KIND_SLOT := {"Handsker": "hands", "Panserhandsker": "hands", "Kappe": "cloak",
	"Armskinner": "bracers", "Skærf": "belt", "Bælte": "belt", "Støvler": "boots",
	"Ring": "ring", "Amulet": "amulet"}

# These are filled at startup: either with the game's own data or with data
# imported from the player's own copy of Mordor (see MordorImport).
var ITEMS: Dictionary = {}
var MONSTERS: Dictionary = {}
var SHOP_ORDER: Array = []
var RARE_LOOT: Array = []
var RACES: Dictionary = {}
var RACE_ORDER: Array = []
var GUILDS: Dictionary = {}
var GUILD_ORDER: Array = []
var SPELLS: Dictionary = {}
var SPELL_ORDER: Array = []
var MAPS: Array = []
var MONSTER_BY_ID: Dictionary = {}
## All monsters in table order (also those sharing an Id, for example Morgul and Shadow Ninja).
var MONSTER_LIST: Array = []
var MAX_DEPTH := BASE_MAX_DEPTH
var mordor_loaded := false
var mordor_source := ""
var mordor_counts := ""


func _ready() -> void:
	reload()


## The bundled copy of the original's files: the folder "mordor" next to the program
## (the standalone version). "" if it does not exist.
func bundled_folder() -> String:
	var p := OS.get_executable_path().get_base_dir().path_join("mordor")
	if DirAccess.dir_exists_absolute(p.path_join("DATA")):
		return p
	# Android (and other packages without a folder next to them): the original's files are one
	# zip inside the game (res://mordor.dat) and are unpacked into the user folder the first time.
	var u := ProjectSettings.globalize_path("user://mordor")
	if DirAccess.dir_exists_absolute(u.path_join("DATA")):
		return u
	if FileAccess.file_exists("res://mordor.dat") and _unpack_bundled("res://mordor.dat", u):
		return u
	return ""


func _unpack_bundled(src: String, dest: String) -> bool:
	# On Android the file is compressed inside the APK, and you cannot seek around in
	# it, as the zip reader needs to. So it is first copied out to the user folder.
	var bytes := FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		push_error("mordor.dat: could not read " + src)
		return false
	var tmp := "user://mordor_dat.zip"
	var tf := FileAccess.open(tmp, FileAccess.WRITE)
	if tf == null:
		return false
	tf.store_buffer(bytes)
	tf.close()
	bytes = PackedByteArray()
	var zr := ZIPReader.new()
	if zr.open(tmp) != OK:
		push_error("mordor.dat: could not open zip")
		return false
	for f in zr.get_files():
		if f.ends_with("/"):
			continue
		var out := dest.path_join(f)
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var fa := FileAccess.open(out, FileAccess.WRITE)
		if fa == null:
			zr.close()
			return false
		fa.store_buffer(zr.read_file(f))
		fa.close()
	zr.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	return DirAccess.dir_exists_absolute(dest.path_join("DATA"))


## Where the original's files (sound, help) are read from: the imported folder if it exists,
## otherwise the bundled copy.
func data_root() -> String:
	if mordor_source != "" and DirAccess.dir_exists_absolute(mordor_source):
		return mordor_source
	var b := bundled_folder()
	return b if b != "" else mordor_source


## Loads the data from scratch; also used when the language is changed.
func reload() -> void:
	var cache := MordorImport.load_cache()
	if cache.is_empty():
		use_base()
		_localize()
	else:
		apply_mordor(cache)


## Items with an alignment exist in one version per alignment: "id@g", "id@n", "id@e".
## The name gets the original's mark, for example "Iron Dagger (g)".
const ALIGN_BIT := {"g": 2, "n": 4, "e": 8}


func _make_aligned_variants() -> void:
	for id in ITEMS.keys():
		var it: Dictionary = ITEMS[id]
		if it.get("variant", false):
			continue
		var bits := int(it.get("aligns", 1))
		for a in ALIGN_BIT:
			if bits & int(ALIGN_BIT[a]):
				var v := it.duplicate(true)
				v["base"] = id
				v["align"] = a
				v["variant"] = true
				v["name"] = "%s (%s)" % [it["name"], a]
				ITEMS["%s@%s" % [id, a]] = v


## Names and descriptions are in Danish in the data; here they are translated to the chosen language.
func _localize() -> void:
	for iid in ITEMS:
		var it: Dictionary = ITEMS[iid]
		if String(it.get("slot", "")) == "extra" and KIND_SLOT.has(String(it.get("kind", ""))):
			it["slot"] = KIND_SLOT[String(it["kind"])]
		# Stones, artifacts, miscellaneous and guild crests are worn too (Character.IsWearable); the original
		# has no limit for Misc, here there are four slots.
		if int(it.get("itype", -1)) in [29, 32, 33, 34]:
			it["slot"] = "misc"
	if Lang.lang() == "da":
		# Mordor's own items, monsters and spells come in English; give them Danish names.
		for iid in ITEMS:
			var it: Dictionary = ITEMS[iid]
			if it.get("mordor", false) or it.get("variant", false):
				var en := String(it.get("name_en", it.get("name", "")))
				it["name_en"] = en
				it["name"] = DaNames.item(en)
		for sid in SPELLS:
			var sp: Dictionary = SPELLS[sid]
			if sp.get("mordor", false) and not sp.has("name_en"):
				sp["name_en"] = String(sp.get("name", ""))
				sp["name"] = DaNames.spell(String(sp["name_en"]))
		# Data read before this name was changed still call the Mage guild "Mager".
		for gid in GUILDS:
			if typeof(GUILDS[gid]) == TYPE_DICTIONARY and String(GUILDS[gid].get("name", "")) == "Mager":
				GUILDS[gid]["name"] = "Magiker"
		for m in MONSTER_LIST:
			if typeof(m) == TYPE_DICTIONARY and not m.has("name_en"):
				m["name_en"] = String(m.get("name", ""))
				m["name"] = DaNames.monster(String(m["name_en"]))
		return
	var rx := RegEx.new()
	rx.compile("^(\\d+) LP pr\\. niveau-terning, (\\d+) besværgelser(, desarmerer fælder)?$")
	for table in [ITEMS, MONSTERS, RACES, GUILDS, SPELLS]:
		for id in table:
			if typeof(table[id]) == TYPE_ARRAY:
				for e in table[id]:
					if typeof(e) == TYPE_DICTIONARY and Lang.EN.has(String(e.get("name", ""))):
						e["name"] = Lang.EN[String(e["name"])]
				continue
			if typeof(table[id]) != TYPE_DICTIONARY:
				continue
			var rec: Dictionary = table[id]
			for k in rec.keys():
				if typeof(rec[k]) != TYPE_STRING:
					continue
				var v := String(rec[k])
				var m := rx.search(v)
				if m:
					v = "%s Hits per level die, %s spells" % [m.get_string(1), m.get_string(2)]
					if m.get_string(3) != "":
						v += ", disarms traps"
					rec[k] = v
				elif Lang.EN.has(v):
					rec[k] = Lang.EN[v]
				elif k == "name" and v.length() > 4 and v.substr(v.length() - 4, 2) == " (" \
						and Lang.EN.has(v.substr(0, v.length() - 4)):
					rec[k] = String(Lang.EN[v.substr(0, v.length() - 4)]) + v.substr(v.length() - 4)
	for m2 in MONSTER_BY_ID.values():
		if typeof(m2) == TYPE_DICTIONARY and Lang.EN.has(String(m2.get("name", ""))):
			m2["name"] = Lang.EN[String(m2["name"])]


func use_base() -> void:
	ITEMS = BASE_ITEMS.duplicate(true)
	MONSTERS = BASE_MONSTERS.duplicate(true)
	SHOP_ORDER = BASE_SHOP_ORDER.duplicate()
	RARE_LOOT = BASE_RARE_LOOT.duplicate()
	RACES = BASE_RACES.duplicate(true)
	RACE_ORDER = BASE_RACE_ORDER.duplicate()
	GUILDS = BASE_GUILDS.duplicate(true)
	GUILD_ORDER = BASE_GUILD_ORDER.duplicate()
	SPELLS = BASE_SPELLS.duplicate(true)
	SPELL_ORDER = BASE_SPELL_ORDER.duplicate()
	MAPS = []
	MONSTER_BY_ID = {}
	MONSTER_LIST = []
	MAX_DEPTH = BASE_MAX_DEPTH
	mordor_loaded = false
	mordor_source = ""
	mordor_counts = ""


func apply_mordor(data: Dictionary) -> void:
	use_base()
	var items: Dictionary = data.get("items", {})
	for id in items:
		ITEMS[id] = items[id]
	# Maps: with Mordor's own levels the dungeon gets as deep as the original.
	MAPS = data.get("maps", [])
	if MAPS.size() >= 2:
		MAX_DEPTH = MAPS.size()
	var total := 0
	var by_level := {}
	for m in data.get("monster_list", []):
		MONSTER_LIST.append(m)
		if not MONSTER_BY_ID.has(int(m.get("mid", -1))):
			MONSTER_BY_ID[int(m.get("mid", -1))] = m
		var lv := int(m.get("mlevel", 1))
		var d := MordorImport.depth_for_level(lv) if MAX_DEPTH <= BASE_MAX_DEPTH else clampi(lv, 1, MAX_DEPTH)
		if not by_level.has(d):
			by_level[d] = []
		by_level[d].append(m)
		total += 1
	for d in range(1, MAX_DEPTH + 1):
		var near := d
		while near > 1 and not by_level.has(near):
			near -= 1
		if by_level.has(near):
			MONSTERS[d] = by_level[near]
		elif not MONSTERS.has(d):
			MONSTERS[d] = BASE_MONSTERS[BASE_MAX_DEPTH]
	# Races, guilds and spells
	var races: Dictionary = data.get("races", {})
	if not races.is_empty():
		for id in races:
			RACES[id] = races[id]
		RACE_ORDER = races.keys()
	var guilds: Dictionary = data.get("guilds", {})
	if not guilds.is_empty():
		for id in guilds:
			GUILDS[id] = guilds[id]
		GUILD_ORDER = guilds.keys()
	var spells: Dictionary = data.get("spells", {})
	for id in spells:
		SPELLS[id] = spells[id]
		SPELL_ORDER.append(id)
	_make_aligned_variants()
	# The store carries the ordinary, non-cursed items from Mordor's first levels.
	var shop := []
	for id in items:
		var it: Dictionary = items[id]
		if int(it.get("level", 99)) > 1 or int(it.get("rarity", 0)) <= 0:
			continue
		if int(it.get("hit", 0)) < 0 or int(it.get("ac", 0)) < 0:
			continue
		if it["type"] in ["weapon", "armor"]:
			shop.append(id)
	shop.sort_custom(func(a, b):
		var sa := SLOTS.find(String(items[a].get("slot", "")))
		var sb := SLOTS.find(String(items[b].get("slot", "")))
		if sa != sb:
			return sa < sb
		return int(items[a]["price"]) < int(items[b]["price"]))
	SHOP_ORDER = shop + ["potion", "mana_potion"]
	mordor_loaded = true
	mordor_source = String(data.get("source", ""))
	_localize()
	mordor_counts = Lang.t("%d ting, %d monstre, %d besværgelser, %d laug, %d niveauer") % [
		items.size(), total, spells.size(), guilds.size(), MAPS.size()]


const STATS := ["str", "int", "wis", "con", "cha", "dex"]
const STAT_NAMES := {
	"str": "Styrke",
	"int": "Intelligens",
	"wis": "Visdom",
	"con": "Udholdenhed",
	"cha": "Karisma",
	"dex": "Smidighed",
}
const STAT_SHORT := {"str": "STY", "int": "INT", "wis": "VIS", "con": "UDH", "cha": "KAR", "dex": "SMI"}

const BASE_RACE_ORDER := ["human", "elf", "dwarf", "gnome", "troll"]
const BASE_RACES := {
	"human": {"name": "Menneske", "mods": {}},
	"elf": {"name": "Elver", "mods": {"int": 2, "dex": 1, "con": -2}},
	"dwarf": {"name": "Dværg", "mods": {"con": 2, "str": 1, "dex": -1}},
	"gnome": {"name": "Gnom", "mods": {"wis": 2, "int": 1, "str": -2}},
	"troll": {"name": "Trold", "mods": {"str": 3, "con": 2, "int": -2, "wis": -2}},
}

const BASE_GUILD_ORDER := ["warrior", "thief", "cleric", "mage"]
const BASE_GUILDS := {
	"warrior": {"name": "Kriger", "hit_die": 10, "atk": 2, "caster": "", "min": {"str": 11},
		"desc": "Mange livspoint og de tungeste våben."},
	"thief": {"name": "Tyv", "hit_die": 6, "atk": 1, "caster": "", "min": {"dex": 11},
		"desc": "Desarmerer fælder og rammer kritisk oftere."},
	"cleric": {"name": "Præst", "hit_die": 8, "atk": 0, "caster": "wis", "min": {"wis": 11},
		"desc": "Helbreder gruppen og bekæmper ondskab."},
	"mage": {"name": "Magiker", "hit_die": 4, "atk": -1, "caster": "int", "min": {"int": 11},
		"desc": "Skrøbelig, men kaster ødelæggende ild."},
}

# guilds: [] means everyone can use the item. shop: false = only found in the dungeon.
const BASE_ITEMS := {
	"dagger": {"name": "Dolk", "type": "weapon", "dice": [1, 4], "price": 20, "guilds": []},
	"staff": {"name": "Stav", "type": "weapon", "dice": [1, 5], "price": 15,
		"guilds": ["mage", "cleric", "warrior"]},
	"short_sword": {"name": "Kortsværd", "type": "weapon", "dice": [1, 6], "price": 60,
		"guilds": ["warrior", "thief"]},
	"mace": {"name": "Stridskølle", "type": "weapon", "dice": [1, 7], "price": 80,
		"guilds": ["warrior", "cleric"]},
	"long_sword": {"name": "Langsværd", "type": "weapon", "dice": [1, 8], "price": 160,
		"guilds": ["warrior"]},
	"battle_axe": {"name": "Stridsøkse", "type": "weapon", "dice": [1, 11], "price": 350,
		"guilds": ["warrior"]},
	"flame_blade": {"name": "Flammeklinge", "type": "weapon", "dice": [2, 6], "price": 900,
		"guilds": ["warrior", "thief"], "shop": false},
	"moon_staff": {"name": "Månestav", "type": "weapon", "dice": [2, 4], "price": 700,
		"guilds": ["mage", "cleric"], "shop": false, "mp_bonus": 4},
	"robe": {"name": "Kappe", "type": "armor", "slot": "armor", "ac": 1, "price": 10, "guilds": []},
	"leather": {"name": "Læderrustning", "type": "armor", "slot": "armor", "ac": 2, "price": 50,
		"guilds": ["warrior", "thief", "cleric"]},
	"chain": {"name": "Ringbrynje", "type": "armor", "slot": "armor", "ac": 4, "price": 220,
		"guilds": ["warrior", "cleric"]},
	"plate": {"name": "Pladerustning", "type": "armor", "slot": "armor", "ac": 6, "price": 650,
		"guilds": ["warrior"]},
	"elven_mail": {"name": "Elverbrynje", "type": "armor", "slot": "armor", "ac": 5, "price": 800,
		"guilds": ["warrior", "thief", "cleric"], "shop": false},
	"potion": {"name": "Helbredende eliksir", "type": "potion", "heal": [2, 8, 4], "price": 500,
		"guilds": []},
	"mana_potion": {"name": "Magieliksir", "type": "mana", "mana": [2, 4, 2], "price": 800,
		"guilds": []},
}
const BASE_SHOP_ORDER := ["dagger", "staff", "short_sword", "mace", "long_sword", "battle_axe",
	"robe", "leather", "chain", "plate", "potion", "mana_potion"]
const BASE_RARE_LOOT := ["flame_blade", "moon_staff", "elven_mail"]

const BASE_SPELL_ORDER := ["firebolt", "fireball", "lightning", "heal", "smite", "heal_all"]
const BASE_SPELLS := {
	"firebolt": {"name": "Ildpil", "guild": "mage", "level": 1, "mp": 2, "type": "dmg_one",
		"dice": [2, 6, 0]},
	"fireball": {"name": "Ildkugle", "guild": "mage", "level": 3, "mp": 5, "type": "dmg_all",
		"dice": [2, 6, 2]},
	"lightning": {"name": "Lynnedslag", "guild": "mage", "level": 5, "mp": 7, "type": "dmg_one",
		"dice": [5, 8, 0]},
	"heal": {"name": "Helbred", "guild": "cleric", "level": 1, "mp": 2, "type": "heal_one",
		"dice": [2, 6, 2]},
	"smite": {"name": "Hellig ild", "guild": "cleric", "level": 2, "mp": 3, "type": "dmg_one",
		"dice": [2, 6, 1]},
	"heal_all": {"name": "Helbred alle", "guild": "cleric", "level": 4, "mp": 6,
		"type": "heal_all", "dice": [2, 6, 2]},
}

# Monsters per level. shape controls how they are drawn.
const BASE_MONSTERS := {
	1: [
		{"name": "Kæmperotte", "hp": [2, 4], "atk": 1, "dmg": [1, 3, 0], "ac": 0, "xp": 8,
			"gold": [1, 6], "color": Color(0.55, 0.42, 0.31), "shape": "beast", "size": 0.8},
		{"name": "Kobold", "hp": [2, 6], "atk": 2, "dmg": [1, 4, 0], "ac": 1, "xp": 12,
			"gold": [2, 6], "color": Color(0.45, 0.5, 0.3), "shape": "humanoid", "size": 0.8},
		{"name": "Grønt slim", "hp": [3, 6], "atk": 1, "dmg": [1, 4, 0], "ac": -1, "xp": 10,
			"gold": [1, 4], "color": Color(0.3, 0.75, 0.3), "shape": "blob", "size": 0.9},
		{"name": "Flagermus", "hp": [1, 6], "atk": 3, "dmg": [1, 2, 0], "ac": 3, "xp": 6,
			"gold": [0, 1], "color": Color(0.35, 0.25, 0.4), "shape": "flyer", "size": 0.7},
	],
	2: [
		{"name": "Ork", "hp": [3, 8], "atk": 3, "dmg": [1, 8, 0], "ac": 2, "xp": 30,
			"gold": [3, 8], "color": Color(0.4, 0.5, 0.25), "shape": "humanoid", "size": 1.0},
		{"name": "Kæmpeedderkop", "hp": [3, 6], "atk": 4, "dmg": [1, 6, 0], "ac": 3, "xp": 25,
			"gold": [1, 8], "color": Color(0.25, 0.2, 0.2), "shape": "spider", "size": 0.9},
		{"name": "Skelet", "hp": [3, 8], "atk": 3, "dmg": [1, 6, 1], "ac": 3, "xp": 30,
			"gold": [2, 8], "color": Color(0.85, 0.82, 0.72), "shape": "humanoid", "size": 1.0},
	],
	3: [
		{"name": "Ogre", "hp": [6, 8], "atk": 5, "dmg": [2, 6, 0], "ac": 3, "xp": 80,
			"gold": [4, 10], "color": Color(0.65, 0.52, 0.38), "shape": "humanoid", "size": 1.25},
		{"name": "Genfærd", "hp": [4, 8], "atk": 6, "dmg": [1, 8, 2], "ac": 5, "xp": 90,
			"gold": [3, 10], "color": Color(0.7, 0.8, 0.95), "shape": "ghost", "size": 1.0},
		{"name": "Huletrold", "hp": [6, 8], "atk": 5, "dmg": [2, 6, 0], "ac": 4, "xp": 100,
			"gold": [4, 10], "color": Color(0.3, 0.45, 0.35), "shape": "humanoid", "size": 1.2},
	],
	4: [
		{"name": "Minotaur", "hp": [10, 8], "atk": 7, "dmg": [2, 8, 0], "ac": 5, "xp": 250,
			"gold": [6, 12], "color": Color(0.4, 0.25, 0.15), "shape": "beast", "size": 1.3},
		{"name": "Gargoyle", "hp": [6, 8], "atk": 6, "dmg": [2, 6, 0], "ac": 6, "xp": 150,
			"gold": [4, 12], "color": Color(0.5, 0.5, 0.52), "shape": "flyer", "size": 1.1},
		{"name": "Mørk kultist", "hp": [5, 8], "atk": 6, "dmg": [2, 6, 2], "ac": 4, "xp": 140,
			"gold": [6, 10], "color": Color(0.2, 0.12, 0.2), "shape": "humanoid", "size": 1.0},
	],
}

const BOSS := {"name": "Dybets Herre", "hp": [20, 8], "atk": 8, "dmg": [2, 8, 3], "ac": 6,
	"xp": 1000, "gold": [50, 10], "color": Color(0.55, 0.08, 0.12), "shape": "ghost",
	"size": 1.6}
