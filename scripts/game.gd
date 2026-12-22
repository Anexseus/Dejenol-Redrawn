extends Node
## The game state: the party, gold, bag, position in the dungeon, and rules.

signal screen_requested(screen: String, args: Dictionary)

const SAVE_PATH := "user://dybet_save.json"
const MAX_PARTY := 4
const INT_KEYS := ["level", "xp", "hp", "max_hp", "mp", "max_mp", "str", "int", "wis", "con", "cha", "dex"]
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const DIR_NAMES := ["Nord", "Øst", "Syd", "Vest"]

var party: Array = []
var depth: int = 0
var pos: Vector2i = Vector2i(1, 1)
var facing: int = 1
var base_seed: int = 0
var explored: Dictionary = {}
var opened_chests: Dictionary = {}
var boss_dead: bool = false
var turn: int = 0
var rooms: Dictionary = {}
## The room count per level (fn0DDC), saved in the world.
var room_tally: Dictionary = {}
var known_items: Dictionary = {}
## The Library: shared by all characters, saved in the world (see "Library" at the bottom).
var library: Dictionary = {}
## Chests lying in the dungeon: "depth:x,y" -> chest. They stay until they are opened
## or the room is populated again.
var chests: Dictionary = {}
## Is the party standing on an Anti-Magic or Extinguish square? Read from the map at the square the party
## stands on right now (MAINMOD2.BAS:520-526 asks the square at every cast). Before, it was a flag
## that was only set on an ordinary step, so it could be stale after a step during
## combat, a teleport or the trip up to town.
var anti_magic: bool:
	get:
		return (square_flags() & (Levels.ANTI_MAGIC | Levels.EXTINGUISH)) != 0
## The container from the latest victory; the dungeon puts it on the square.
var pending_chest: Dictionary = {}

# --- Characters as in the original -------------------------------------------------
## Each character is created in the main menu and saved separately with their own gold, bag and
## bank box. The character you play ("active") is the one the store and bank deal with.
const ROSTER_PATH := "user://characters.json"
const WORLD_PATH := "user://dybet_world.json"
## The world for the game's own data, when the main world belongs to Mordor data (see world_path).
const WORLD_BASE_PATH := "user://dybet_world_egne.json"
const START_GOLD := 1500  # as in the original
var roster: Dictionary = {}
## Characters made with Mordor data while the Mordor data is not loaded (for example after "Use the game's
## own data", or if the cache is stale and the folder is gone). They cannot be used without the data,
## so they stay untouched here and are written back unchanged at every save. Nothing is removed from them.
var parked: Dictionary = {}
## The character loaded in the main menu (the original's Load/Run/Unload).
var loaded := ""
## Has the password for the loaded character been typed in this session? (The remembered character from last time
## is loaded, but the password must still be typed before you can run it.)
var loaded_verified := false
var _last_restored := false
const LAST_PATH := "user://last_character.json"


## Remember (or forget, with "") the last loaded character for the next time the game starts.
func remember_loaded(nm: String) -> void:
	var f := FileAccess.open(LAST_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"name": nm}))


## The first time the main menu is shown: load the character that was last selected.
func restore_loaded() -> void:
	if _last_restored:
		return
	_last_restored = true
	if loaded != "" or not FileAccess.file_exists(LAST_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(LAST_PATH))
	if d is Dictionary and roster.has(String(d.get("name", ""))):
		loaded = String(d["name"])
		loaded_verified = String(roster[loaded].get("pw", "")) == ""
var active := 0
var day := 1
var _nobody := {"gold": 0, "bag": [], "bank_gold": 0, "bank_items": [], "companions": []}


func active_char() -> Dictionary:
	if party.is_empty():
		return _nobody
	return party[clampi(active, 0, party.size() - 1)]


var bag: Array:
	get:
		return active_char()["bag"]
	set(v):
		active_char()["bag"] = v
var gold: int:
	get:
		return int(active_char().get("gold", 0))
	set(v):
		active_char()["gold"] = v
var bank_gold: int:
	get:
		return int(active_char().get("bank_gold", 0))
	set(v):
		active_char()["bank_gold"] = v
## What a character can pay with in town: gold on them + in the bank (the original's Purse).
var purse: int:
	get:
		return gold + bank_gold
var bank_items: Array:
	get:
		return active_char()["bank_items"]
	set(v):
		active_char()["bank_items"] = v
var companions: Array:
	get:
		return active_char()["companions"]
	set(v):
		active_char()["companions"] = v

const ALIGN_NAMES := {"good": "God", "neutral": "Neutral", "evil": "Ond"}
const ALIGN_BITS := {"good": 1, "neutral": 2, "evil": 4}
const MAX_COMPANIONS := 4
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()


func goto(screen: String, args: Dictionary = {}) -> void:
	screen_requested.emit(screen, args)


func new_world() -> void:
	depth = 0
	pos = Vector2i(1, 1)
	facing = 1
	base_seed = rng.randi() % 1000000
	world_map = {}
	explored = world_map
	seer_mark = []
	map_notes = {}
	opened_chests = {}
	chests = {}
	boss_dead = false
	turn = 0
	day = 1
	rooms = {}
	room_tally = {}
	known_items = {}
	library = {}
	store_stock = {}
	pens = {}
	tavern = {}
	guildmasters = {}


# --- Dice and rules -------------------------------------------------

func roll(n: int, s: int, bonus: int = 0) -> int:
	var total := bonus
	for i in n:
		total += rng.randi_range(1, maxi(1, s))
	return total


func roll_arr(a: Array) -> int:
	var b := 0
	if a.size() > 2:
		b = int(a[2])
	return roll(int(a[0]), int(a[1]), b)


func mod(v: int) -> int:
	return floori((v - 10) / 2.0)


func roll_stats() -> Dictionary:
	var st := {}
	for k in DB.STATS:
		# 4d6, drop the lowest
		var dice: Array = []
		for i in 4:
			dice.append(rng.randi_range(1, 6))
		dice.sort()
		st[k] = int(dice[1]) + int(dice[2]) + int(dice[3])
	return st


func apply_race(stats: Dictionary, race: String) -> Dictionary:
	var out := {}
	var r: Dictionary = DB.RACES[race]
	var mods: Dictionary = r["mods"]
	for k in DB.STATS:
		var lo := 3
		var hi := 25
		if r.has("min"):
			lo = int(r["min"].get(k, 3))
			hi = int(r["max"].get(k, 25))
		out[k] = clampi(int(stats.get(k, 10)) + int(mods.get(k, 0)), lo, hi)
	return out


func align_name(c: Dictionary) -> String:
	return Lang.t(String(ALIGN_NAMES.get(c.get("align", "neutral"), "Neutral")))


func gender_name(c: Dictionary) -> String:
	return Lang.t("Kvinde") if c.get("gender", "m") == "f" else Lang.t("Mand")


func guild_allows_align(guild: String, align: String) -> bool:
	var mask := int(DB.GUILDS[guild].get("align", 7))
	return (mask & int(ALIGN_BITS.get(align, 2))) != 0


## Change the active guild (you keep the level in each guild).
func switch_guild(c: Dictionary, guild: String) -> void:
	var gl: Dictionary = c.get("guild_levels", {c["guild"]: c["level"]})
	gl[c["guild"]] = c["level"]
	if not gl.has(guild):
		gl[guild] = 1
	# In the original each guild has its own quest: a quest from Nomad comes along when you
	# switch back to Nomad, but does not stop levels in Warrior.
	# Experience is also per guild (GuildMembership.Experience): a new guild starts at 0.
	var gx: Dictionary = c.get("guild_xp", {})
	gx[c["guild"]] = int(c["xp"])
	c["xp"] = int(gx.get(guild, 0))
	gx.erase(guild)
	c["guild_xp"] = gx
	var qs: Dictionary = c.get("quests", {})
	qs[c["guild"]] = c.get("quest", {})
	c["quest"] = qs.get(guild, {})
	qs.erase(guild)
	c["quests"] = qs
	c["guild"] = guild
	c["level"] = int(gl[guild])
	c["guild_levels"] = gl
	c["mp"] = mini(int(c["mp"]), max_mp_total(c))


## The manual: you can join one more guild for free, after that it costs.
## The most expensive guilds give the most or the highest stats.
## The original's price to join (the dejenol.com forum). Sorcerer, Wizard and Healer
## were not on the list and are estimates.
const JOIN_PRICE := {"g_nomad": 1695394, "g_warrior": 5009672, "g_paladin": 3214939,
	"g_ninja": 10886091, "g_villain": 6191500, "g_seeker": 8216267, "g_thief": 7465060,
	"g_scavenger": 4569336, "g_mage": 9132004, "g_sorcerer": 8500000, "g_wizard": 12500000,
	"g_healer": 7500000}
const GUILD_FEES := {"g_nomad": 0, "g_warrior": 2000, "g_thief": 5000, "g_scavenger": 7500,
	"g_seeker": 10000, "g_paladin": 15000, "g_mage": 15000, "g_sorcerer": 15000,
	"g_villain": 20000, "g_ninja": 25000, "g_healer": 30000, "g_wizard": 50000}


func join_cost(c: Dictionary, g: String = "") -> int:
	var n := int(c.get("guild_levels", {}).size())
	if n <= 1:
		return 0
	var gd: Dictionary = DB.GUILDS.get(g, {})
	if gd.has("abil"):
		# FRMCTYG.BAS: (Σ(stat+1)×1.25 + Σ spell cap/3)² × 5356, which matches the original's prices exactly.
		var sum := 0.0
		for k in mini(6, gd["abil"].size()):
			if float(gd["abil"][k]) > 0.0:
				sum += snappedf((float(gd["abil"][k]) + 1.0) * 1.25, 0.0001)
		for k in mini(18, gd["caps"].size()):
			if int(gd["caps"][k]) > 0:
				sum += snappedf(int(gd["caps"][k]) / 3.0, 0.0001)
		return roundi(sum * sum * 5356.0)
	return int(JOIN_PRICE.get(g, GUILD_FEES.get(g, 10000)))


## The guild's fee to gain a level (the video: ~141,600 gold for level 57).
func level_fee(c: Dictionary) -> int:
	var gd: Dictionary = DB.GUILDS[c["guild"]]
	if not gd.has("gold"):
		var nxt := int(c["level"]) + 1
		return 43 * nxt * nxt
	# fn12B2 (MAINMOD2.BAS via OpenDejenol): the gold for the next level.
	var lv := int(c["level"])
	var acc := 0
	for i in range(1, lv + 1):
		var a := roundi(float(i) / 2.0 * 2.0 + (i - 1))
		acc = roundi(acc + (lv / 2.0) * a * 60.2 / lv)
	return roundi(acc + acc * (int(gd["gold"]) / 10.0))


# --- Identification and curses -------------------------------------
func is_known(item_id: String) -> bool:
	return id_level(item_id) >= 3


## Identification in four steps: 0 Barely, 1 Partially, 2 Mostly, 3 Completely identified.
## (Saved per item type, not per slot in the bag.)
func id_level(item_id: String) -> int:
	if not DB.ITEMS.has(item_id) or not DB.ITEMS[item_id].get("mordor", false):
		return 3
	var best := -1
	for k in [item_id, base_of(item_id)]:
		if known_items.has(k):
			var v = known_items[k]
			best = maxi(best, (3 if bool(v) else 0) if typeof(v) == TYPE_BOOL else clampi(int(v), 0, 3))
	return maxi(0, best)


func learn_item(item_id: String, lvl: int) -> void:
	if lvl > id_level(item_id) or not known_items.has(item_id):
		known_items[item_id] = maxi(lvl, id_level(item_id))


const ID_LEVEL_NAMES := ["Barely identified", "Partially identified", "Mostly identified", "Completely Identified"]
## MDATA1: type names (Partially) and descriptions (Barely), in the original's order.
const ITEM_TYPE_NAMES := ["Hands", "Dagger", "Cross", "Sword", "Staff", "Mace", "Axe", "Hammer",
	"Leather Armor", "Chain Armor", "Plate Armor", "Shield", "Cap", "Helmet", "Gloves", "Gauntlets",
	"Cloak", "Bracers", "Sash", "Belt", "Boots", "Ring", "Amulet", "Potion", "Scroll", "Tome", "Dust",
	"Crystal", "Rod", "Stone", "Sphere", "Cube", "Artifact", "Miscellaneous Item", "Guild Crest"]
const ITEM_TYPE_DESC := [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 2, 3, 3, 4, 4, 5, 7, 8, 18, 6, 9, 15, 10,
	12, 13, 11, 21, 14, 20, 16, 17, 19, 23, 22]
const ITEM_DESC_NAMES := ["Weapon", "Armor", "Shield", "Head Protection", "Hand Protection", "Cloth",
	"Foot Protection", "Wrist Protection", "Garment", "Ornament", "Liquid", "Particles", "Parchment",
	"Book", "Stick", "Neck Ornament", "Round Object", "Square Object", "Waist Protection", "Old Object",
	"Element", "Glittering Object", "Crest", "Miscellaneous Object"]
## Danish names for unidentified items (the same order as the English ones above).
const ITEM_TYPE_NAMES_DA := ["Kamphænder", "Dolk", "Kors", "Sværd", "Stav", "Stridskølle", "Økse", "Hammer",
	"Læderrustning", "Ringbrynje", "Pladerustning", "Skjold", "Hue", "Hjelm", "Handsker", "Panserhandsker",
	"Kappe", "Armskinner", "Skærf", "Bælte", "Støvler", "Ring", "Amulet", "Eliksir", "Skriftrulle", "Bog", "Støv",
	"Krystal", "Stav (magisk)", "Sten", "Kugle", "Terning", "Artefakt", "Diverse ting", "Laugsmærke"]
const ITEM_DESC_NAMES_DA := ["Våben", "Rustning", "Skjold", "Hovedbeskyttelse", "Håndbeskyttelse", "Klæde",
	"Fodbeskyttelse", "Håndledsbeskyttelse", "Klædning", "Smykke", "Væske", "Støvkorn", "Pergament",
	"Bog", "Pind", "Halssmykke", "Rund ting", "Firkantet ting", "Taljebeskyttelse", "Gammel ting",
	"Element", "Glitrende ting", "Mærke", "Diverse ting"]
const MONSTER_GROUP_NAMES := ["Humanoid", "Slime", "Demon", "Devil", "Elemental", "Reptile", "Dragon",
	"Animal", "Insect", "Undead", "Water-Dweller", "Giant", "Mythical", "Lycanthrope", "Humanoid",
	"Humanoid", "Humanoid", "Indigini"]
const MONSTER_GROUP_NAMES_DA := ["Humanoid", "Slim", "Dæmon", "Djævel", "Elementar", "Krybdyr", "Drage",
	"Dyr", "Insekt", "Udød", "Vandvæsen", "Kæmpe", "Fabeldyr", "Lykantrop", "Humanoid",
	"Humanoid", "Humanoid", "Indigini"]


## What you can read from the item itself (fn12F0): Mostly if within the skill and from level 5 or
## higher up, otherwise Partially; Barely when it is 20 too hard.
func readable_level(c: Dictionary, id: String) -> int:
	var it: Dictionary = DB.ITEMS[id]
	var skill := round_even(id_skill(c))
	var diff := round_even(25.0 + (log(float(it.get("mult", 1.0)) + 1.0) + 0.3) * log(float(it.get("use", 0)) + 1.0) \
		* int(it.get("level", 0)))
	if diff <= skill:
		return 2 if int(it.get("level", 0)) <= 5 else 1
	return 0 if diff - skill >= 20 else 1


## mdrcharGetIDSkill: (Int + Wis) / 2 × Log((highest guild level + 5) / 10 + 1).
func id_skill(c: Dictionary) -> float:
	var top := highest_guild_level(c)
	if top <= 0:
		return 0.0
	return (stat(c, "int") + stat(c, "wis")) / 2.0 * log((top + 5) / 10.0 + 1.0)


func is_cursed(item_id: String) -> bool:
	var it: Dictionary = DB.ITEMS[item_id]
	if it.has("cursed_flag"):
		return bool(it["cursed_flag"])
	return int(it.get("hit", 0)) < 0 or int(it.get("ac", 0)) < 0


func item_label(item_id: String) -> String:
	var lvl := id_level(item_id)
	if lvl >= 3:
		return item_desc(item_id)
	var it: Dictionary = DB.ITEMS[item_id]
	if lvl == 2:
		return String(it["name"])
	var t := int(it.get("itype", -1))
	if t < 0 or t >= ITEM_TYPE_NAMES.size():
		return Lang.t("Ukendt %s") % String(it.get("kind", "ting")).to_lower()
	var da := Lang.lang() == "da"
	if lvl == 1:
		return ITEM_TYPE_NAMES_DA[t] if da else ITEM_TYPE_NAMES[t]
	return ITEM_DESC_NAMES_DA[ITEM_TYPE_DESC[t]] if da else ITEM_DESC_NAMES[ITEM_TYPE_DESC[t]]


func role(c: Dictionary) -> String:
	return String(DB.GUILDS[c["guild"]].get("role", c["guild"]))


func has_role_alive(r: String) -> bool:
	for c in alive_members():
		if role(c) == r:
			return true
	return false


func meets_guild(stats: Dictionary, guild: String) -> bool:
	var req: Dictionary = DB.GUILDS[guild]["min"]
	for k in req:
		if int(stats[k]) < int(req[k]):
			return false
	return true


func create_character(cname: String, race: String, guild: String, final_stats: Dictionary,
		align: String = "neutral", gender: String = "m") -> Dictionary:
	var g: Dictionary = DB.GUILDS[guild]
	var c := {
		"name": cname, "race": race, "guild": guild, "level": 1, "xp": 0, "alive": true,
		"weapon": "", "armor": "", "shield": "", "head": "", "extra": "",
		"hands": "", "cloak": "", "bracers": "", "belt": "", "boots": "", "ring": "", "amulet": "",
		"align": align, "gender": gender, "age": 16,
		"guild_levels": {guild: 1}, "cursed": {}, "ail": {}, "weeks": 0,
		"gold": START_GOLD, "bag": [], "bank_gold": 0, "bank_items": [],
		"companions": [], "pw": "", "loc": [0, 1, 1, 1],
	}
	for k in DB.STATS:
		c[k] = int(final_stats[k])
	# The original: 15 hits regardless of Constitution, and spell points = (Int + Wis) × 5.
	c["max_hp"] = 15 if DB.mordor_loaded else maxi(1, int(g["hit_die"]) + mod(c["con"]))
	c["hp"] = c["max_hp"]
	c["max_mp"] = (int(c["int"]) + int(c["wis"])) * 5
	c["mp"] = c["max_mp"]
	# As in the original you start without equipment, only with the gold.
	return c


func caster_stat(c: Dictionary) -> String:
	return String(DB.GUILDS[c["guild"]]["caster"])


func mp_gain(c: Dictionary, first: bool) -> int:
	var cs := caster_stat(c)
	if cs == "":
		return 0
	var base := 4 if first else 2
	return base + maxi(0, mod(int(c[cs])))


func max_mp_total(c: Dictionary) -> int:
	if DB.mordor_loaded:
		# Spellbook.MaxSpellPoints: (Int + Wis) × 5.
		return (int(c["int"]) + int(c["wis"])) * 5
	var bonus := 0
	if c["weapon"] != "":
		bonus = int(DB.ITEMS[c["weapon"]].get("mp_bonus", 0))
	return int(c["max_mp"]) + bonus


func attack_bonus(c: Dictionary) -> int:
	var stat_mod := mod(stat(c, "str"))
	if role(c) == "thief":
		stat_mod = maxi(stat_mod, mod(stat(c, "dex")))
	return int(c["level"]) + stat_mod + int(DB.GUILDS[c["guild"]]["atk"]) + _gear_sum(c, "hit")


func weapon_dice(c: Dictionary) -> Array:
	if c["weapon"] == "":
		return [1, 2]
	return DB.ITEMS[c["weapon"]]["dice"]


func weapon_damage(c: Dictionary) -> int:
	var d := weapon_dice(c)
	return maxi(1, roll(int(d[0]), int(d[1]), maxi(-1, mod(stat(c, "str")))))


func armor_class(c: Dictionary) -> int:
	return _gear_sum(c, "ac") + mod(stat(c, "dex"))


# --- The original's combat formulas ----------------------------------------------
# Sources: dejenol.com (Monster Attack Formulas, Spell Damage Formula), the forum's
# measurements of guild A/D and the player community's tables. Where nothing could be found,
# the numbers are estimates (marked).

## Highest Att/Def and the level where it is reached (the Mordor wiki). Guild A/D grows
## as (level / max level)^0.75, which fits measured characters (for example Warrior 167 =
## 118.8/129.6 and Nomad 32 = 45/45). Sorcerer/Wizard/Healer are fitted to measurements.
const GUILD_AD := {"g_nomad": [175, 175, 197], "g_warrior": [254, 276, 450],
	"g_paladin": [223, 258, 430], "g_ninja": [254, 254, 457], "g_villain": [243, 272, 433],
	"g_seeker": [208, 251, 428], "g_thief": [168, 204, 394], "g_scavenger": [196, 222, 522],
	"g_mage": [102, 194, 475], "g_sorcerer": [92, 192, 475], "g_wizard": [79, 182, 475],
	"g_healer": [115, 192, 475]}
## The ability table (Mordor PlayGuide): critical hits and backstabs.
## Guild level to use an item = use level × factor (rounded, at least 1).
## The factors are read from the original's Info window (for example Sword of the Winds: Nomad 48,
## Warrior 66, Ninja 83, Villain 77 at use level 15).
const USE_K := {"g_nomad": 3.2, "g_warrior": 4.4, "g_paladin": 4.4, "g_ninja": 83.0 / 15.0,
	"g_villain": 77.0 / 15.0, "g_seeker": 77.0 / 15.0, "g_thief": 4.8, "g_scavenger": 77.0 / 15.0,
	"g_mage": 4.8, "g_sorcerer": 83.0 / 15.0, "g_wizard": 77.0 / 15.0, "g_healer": 6.0}


func item_use_level(item_id: String, g: String) -> int:
	var u := int(DB.ITEMS[item_id].get("use", 0))
	var gd: Dictionary = DB.GUILDS.get(g, {})
	if gd.has("usef"):
		# fn030F (MODULE1.BAS via OpenDejenol): (factor + factor × 2.97) × use level, at least 1.
		var f := float(gd["usef"])
		return maxi(1, roundi((f + f * 2.97) * u))
	return maxi(1, roundi(u * float(USE_K.get(g, 5.0))))


## Guilds that may use the item, with the guild level it needs.
func item_guild_levels(item_id: String) -> Array:
	var out := []
	var it: Dictionary = DB.ITEMS[item_id]
	var mask := int(it.get("mask", 4095))
	for gid in DB.GUILD_ORDER:
		var gd: Dictionary = DB.GUILDS[gid]
		if not gd.has("bit") or mask == 0 or (mask & (1 << int(gd["bit"]))) != 0:
			out.append([String(gd["name"]), item_use_level(item_id, gid)])
	return out


const CRIT := {"g_warrior": 9.0, "g_paladin": 5.0, "g_ninja": 5.0, "g_villain": 1.0, "g_seeker": 3.0}
const BACKSTAB := {"g_ninja": 2.0, "g_villain": 4.0, "g_thief": 9.0, "g_scavenger": 5.0}


func _levels_of(c: Dictionary) -> Dictionary:
	var out := {}
	var levels: Dictionary = c.get("guild_levels", {c["guild"]: c["level"]})
	for g in levels:
		out[g] = int(c["level"]) if g == c["guild"] else int(levels[g])
	if not out.has(c["guild"]):
		out[c["guild"]] = int(c["level"])
	return out


func highest_guild_level(c: Dictionary) -> int:
	var best := 1
	var lv := _levels_of(c)
	for g in lv:
		best = maxi(best, int(lv[g]))
	return best


const BASE_AD := 10
var _f32 := PackedFloat32Array([0.0])


## Round to Single, as VB stores A/D.
func _single(v: float) -> float:
	_f32[0] = v
	return _f32[0]


## VB's rounding: halves to the nearest even number.
func round_even(x: float) -> int:
	var f := floorf(x)
	var d := x - f
	if absf(d - 0.5) < 0.0000001:
		return int(f) if int(f) % 2 == 0 else int(f) + 1
	return roundi(x)


## fn13D4: how often the guild gives A/D above its hits cap (Single accumulator, VB rounding).
func _ad_interval(gd: Dictionary, level: int, nomad: bool) -> int:
	var acc := 0.0
	var ml := int(gd["ml"])
	if level > ml:
		acc = float(ml)
		var bonus := 3.0 if nomad else 0.0
		for i in range(ml, level + 1):
			var step := round_even((ml / 2.0 + _single(acc / 18.0)) / (float(gd["adevery"]) + bonus))
			acc = _single(acc + step)
			if acc > level:
				break
		if absf(acc - ml) < 0.000001:
			acc = level + 1
	if level > int(gd["admax"]):
		acc = acc * 1.1
	return round_even(acc)


## Guild A/D exactly like the original (FRMCTYG.BAS via OpenDejenol's Rules.GuildADSingle).
func guild_ad_single(g: String, level: int) -> Vector2:
	var gd: Dictionary = DB.GUILDS.get(g, {})
	if not gd.has("attpl") or float(gd["attpl"]) <= 0.0:
		return Vector2.ZERO
	var nomad := g == "g_nomad"
	var att := 0.0
	var def := 0.0
	var cached := 0
	var every := maxi(1, int(gd["adevery"]))
	for l in range(1, mini(level, int(gd["admax"])) + 1):
		var r := 0
		if l <= int(gd["ml"]):
			r = l % every
		else:
			if cached < l:
				cached = _ad_interval(gd, l, nomad)
			r = 0 if cached <= 0 else l % cached
		if r == 0:
			att = _single(att + _single(float(gd["attpl"])))
			def = _single(def + _single(float(gd["defpl"])))
			if l >= int(gd["ml"]):
				cached = _ad_interval(gd, l, nomad)
		cached = _ad_interval(gd, l, nomad)
	return Vector2(att, def)


## Best attack and best defense among the guilds (can come from different ones).
func guild_ad(c: Dictionary) -> Vector2:
	var best := Vector2.ZERO
	var lv := _levels_of(c)
	for g in lv:
		var v := guild_ad_single(g, int(lv[g]))
		best.x = maxf(best.x, floorf(v.x))
		best.y = maxf(best.y, floorf(v.y))
	return best


## A stat with all worn equipment counted (StatWithMods/EffectiveStat, MAINMOD2.BAS:1848-1852):
## same alignment full value, one step away half (rounded down), opposite minus the value. At least 1.
func stat(c: Dictionary, k: String) -> int:
	return maxi(1, _stat_raw(c, k))


## Stat with worn equipment, without a floor. skip_slot is not counted.
func _stat_raw(c: Dictionary, k: String, skip_slot: String = "") -> int:
	var v := int(c.get(k, 10))
	for slot in DB.SLOTS:
		if slot == skip_slot:
			continue
		var id: String = c.get(slot, "")
		if id == "" or not DB.ITEMS.has(id):
			continue
		var mods: Dictionary = DB.ITEMS[id].get("mods", {})
		if not mods.has(k):
			continue
		var raw := int(mods[k])
		if align_fits(c, id):
			v += raw
		elif align_opposite(c, id):
			v -= raw
		else:
			v += int(floorf(raw / 2.0))
	return v


## What worn equipment adds to (or takes from) a stat.
func gear_bonus(c: Dictionary, k: String) -> int:
	return _stat_raw(c, k) - int(c.get(k, 10))


## The natural stat with the equipment's share next to it: "18 (+2)", or just "18" without one.
func stat_text(c: Dictionary, k: String) -> String:
	var bonus := gear_bonus(c, k)
	return "%d (%+d)" % [int(c.get(k, 10)), bonus] if bonus != 0 else str(int(c.get(k, 10)))


## The same spelled out, one part per line, for the tooltip and the controller sheet's detail pane.
func stat_detail(c: Dictionary, k: String) -> String:
	return "%s: %d\n%s: %+d\n%s: %d" % [Lang.t("Naturlig evne"), int(c.get(k, 10)),
		Lang.t("Fra udstyr"), gear_bonus(c, k), Lang.t("I alt"), _stat_raw(c, k)]


## Stats A/D (mdrcharSetAD): Str and Dex ±2 per point outside 8-12, Int and Wis ±1 outside 8-14.
func stats_ad(c: Dictionary) -> int:
	var t := 0
	for k in ["str", "dex"]:
		var v := stat(c, k)
		t += 2 * (maxi(0, v - 12) - maxi(0, 8 - v))
	for k in ["int", "wis"]:
		var v := stat(c, k)
		t += maxi(0, v - 14) - maxi(0, 8 - v)
	return t


func item_ad(c: Dictionary) -> Vector2:
	var a := 0
	var d := 0
	for slot in DB.SLOTS:
		var id: String = c.get(slot, "")
		if id == "" or not DB.ITEMS.has(id):
			continue
		var it: Dictionary = DB.ITEMS[id]
		# Same alignment full value, one step away half, opposite minus the value.
		var f := 1.0 if align_fits(c, id) else (-1.0 if align_opposite(c, id) else 0.5)
		a += int(int(it.get("raw_atk", int(it.get("hit", 0)) * 3)) * f)
		d += int(int(it.get("raw_def", int(it.get("ac", 0)) * 3)) * f)
	return Vector2(a, d)


func char_atk(c: Dictionary) -> int:
	var sa := 0 if is_paralyzed(c) else stats_ad(c)
	return maxi(0, roundi(BASE_AD + sa + guild_ad(c).x + item_ad(c).x))


## Defend gives nothing extra in the original (that code is dead); Protection is added in combat.
func char_def(c: Dictionary) -> int:
	var sa := 0 if is_paralyzed(c) else stats_ad(c)
	return maxi(0, roundi(BASE_AD + sa + guild_ad(c).y + item_ad(c).y))


## Paralysis (Ailments(2)): holds the monster's guild level. While it lasts, the stat part
## of Att/Def is missing, and you cannot strike, walk or open chests.
func is_paralyzed(c: Dictionary) -> bool:
	return int(c.get("ail", {}).get("para", 0)) != 0


## Does the paralysis wear off this tick? (Rules.ParalysisPasses, FRMDUNM.BAS:550-560.) Always when
## there are no monsters on the square.
func paralysis_passes(c: Dictionary, monsters_present: bool) -> bool:
	if not monsters_present:
		return true
	var p := maxf(1.0, float(c["ail"].get("para", 1)))
	var hold := log(p / 2.0 + p / 10.0) / log(1.02)
	var lvl := maxf(1.0, float(highest_guild_level(c)))
	var fight := ((log(lvl) + lvl / 10.0) / log(1.05) / 10.0 + stat(c, "con") * 1.5) + resist_of(c, 8)
	var chance := clampf(hold - fight, 5.0, 90.0)
	return int(rng.randf() * 100) + 1 > chance


## Protection: Int(LN(p) × LN(p) × 3).
## p is the Protection value: from a spell the caster's spell level / 2 + 1 (MAINMOD2.BAS:1046),
## from equipment the current guild level / 2 + 1 (Effects.cs:104). The largest applies.
func protect_bonus(c: Dictionary) -> float:
	var p := 0
	var v = c.get("ail", {}).get("protect", null)
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		p = int(v)
	elif v != null:
		p = int(c["level"]) / 2 + 1
	if (gear_bits(c) & (1 << int(GEAR_STATE_BIT["protect"]))) != 0:
		p = maxi(p, int(c["level"]) / 2 + 1)
	return float(int(log(float(p)) * log(float(p)) * 3.0)) if p > 1 else 0.0


## Chance for at ramme (fn0DEE), 2-98 %.
func hit_chance(atk: float, def: float) -> float:
	var p := 0.5
	if atk == 0 and def == 0:
		p = 0.5
	elif atk > def:
		p = 0.5 + 0.5 * (atk - def) / atk
	elif def == 0:
		p = 0.5 + 0.5 * atk
	else:
		p = 0.5 - 0.5 * (def - atk) / def
	return clampf(p * 100.0, 2.0, 98.0)


## fn0DEE (MONSMOD.BAS via OpenDejenol): the one damage function both sides use.
## Returns 0 on a miss.
func fn0dee(atk: int, def: int, level: int, strength: int, dammod: float) -> int:
	var threshold := hit_chance(atk, def)
	if dammod <= 0.0:
		dammod = 0.1
	var st := maxi(1, strength)
	var sv := roundi(st - log(float(st)) * ((log(float(st)) - 2.4) * 2.25)) + 1
	if dammod > 1.0:
		dammod -= log(dammod) * log(dammod)
	var lvl_term := (log(float(level) + 5.0) + 1.0) / log(1.2)
	var str_term := sv / 30.0
	var roll := floorf(rng.randf() * ((sv + 10) / 2.0) + (sv + 10) / 4.0) / 10.0
	var dmg := int(floorf(lvl_term * str_term * roll * dammod))
	var adj := int(floorf(((def - atk) / 2.0) / 4.0))
	adj = adj - int(floorf(rng.randf() * (adj + 1))) + 1
	if int(rng.randf() * 1000) + 1 > 1:
		dmg -= adj
	if dmg < 1:
		dmg = 0
	if float(int(rng.randf() * 100) + 1) >= threshold:
		dmg = 0
	return dmg


## Which guild gives a skill (fn122A): fighting by its curve, the others skill × level.
func winning_guild(c: Dictionary, ability: int) -> Array:
	var best := 0.0
	var best_mod := 0.0
	var best_lvl := 0
	var lv := _levels_of(c)
	for g in DB.GUILD_ORDER:
		if not lv.has(g):
			continue
		var ab: Array = DB.GUILDS[g].get("abil", [])
		var m := float(ab[ability]) if ability < ab.size() else 0.0
		var level := int(lv[g])
		var value := 0.6 + ((log(100.0 + level) / 1.75) - 2.3) * (m * m) / 2.0 if ability == 4 else m * level
		if value > best:
			best = value
			best_mod = m
			best_lvl = level
	return [best_mod, best_lvl]


func race_size(c: Dictionary) -> int:
	return int(DB.RACES.get(String(c["race"]), {}).get("size", 2))


func weapon_dammod(c: Dictionary) -> float:
	var w := String(c.get("weapon", ""))
	if w == "" or not DB.ITEMS.has(w):
		return 1.0
	return maxf(0.1, float(DB.ITEMS[w].get("mult", 1.0)))


func weapon_floor(c: Dictionary) -> int:
	var w := String(c.get("weapon", ""))
	return int(DB.ITEMS[w].get("level", 0)) if w != "" and DB.ITEMS.has(w) else 0


## Critical hit (÷3, Log(10), 1-50 %) and backstab (÷2, Log(100), 2-75 %), MODULE4.BAS.
func _special_chance(level: int, m: float, mon_level: int, divisor: float, lo: float, hi: float) -> float:
	var p := ((log(level / 999.0 + 1.0) * 100.0) * log(m + 1.0)) / divisor
	p -= log(mon_level / 999.0 + 1.0) * 100.0
	p /= 2.0
	if p < lo and level > 0:
		p = lo
	return minf(p, hi)


func crit_chance(c: Dictionary, mon_level: int = 1) -> float:
	return _gear_special(c, mon_level, 2, 4, 3.0, 10.0, 1.0, 50.0)


func backstab_chance(c: Dictionary, mon_level: int = 1) -> float:
	return _gear_special(c, mon_level, 1, 5, 2.0, 100.0, 2.0, 75.0)


## Critical hit/backstab with the weapon's own ability (bit 4/5): Log(found level + 1) · Log(10 or 100)
## is added, and the chance is at least that (Rules.SpecialHitChance).
func _gear_special(c: Dictionary, mon_level: int, ability: int, bit: int, divisor: float, wlog: float,
		lo: float, hi: float) -> float:
	var w := winning_guild(c, ability)
	var level := int(w[1]) if float(w[0]) > 0.0 else 0
	var m := float(w[0])
	var weapon := String(c.get("weapon", ""))
	var has_it := weapon != "" and DB.ITEMS.has(weapon) and (int(DB.ITEMS[weapon].get("iabil", 0)) & (1 << bit)) != 0
	if level <= 0 and not has_it:
		return 0.0
	var p := ((log(level / 999.0 + 1.0) * 100.0) * log(m + 1.0)) / divisor
	p -= log(mon_level / 999.0 + 1.0) * 100.0
	p /= 2.0
	if has_it:
		var fw := log(float(weapon_floor(c)) + 1.0) * log(wlog)
		p = maxf(p + fw, fw)
	if p < lo and (level > 0 or has_it):
		p = lo
	return minf(p, hi)


## A strike from a character (sub1019): fighting term, the weapon's modifier, +5 critical, +2 backstab,
## a tenth of the size difference; the monster's defense counts as 0 (the original's bug),
## unless "Fix: Monster Defense" is turned on in Options.
func character_damage(c: Dictionary, m: Dictionary, crit: bool, stab: bool) -> int:
	var fw := winning_guild(c, 4)
	var fight_mod := float(fw[0])
	var lvl := maxi(1, int(fw[1]))
	var dm := 0.6 + ((log(100.0 + lvl) / 1.75 - 2.3) * fight_mod * fight_mod / 2.0)
	dm *= weapon_dammod(c)
	if crit:
		dm += 5.0
	if stab:
		dm += 2.0
	# An invisible target takes half damage from one who cannot see it (MODULE4.BAS:422-426).
	if monster_invisible(m) and not sees_invisible(c):
		dm -= dm / 2.0
	var sd := race_size(c) - int(m.get("msize", 2))
	dm += sd / 10.0
	var mdef := int(m.get("mdef", 0)) if Display.fix_mdef else 0
	return fn0dee(char_atk(c), mdef, lvl, stat(c, "str"), dm)


## The monsters' properties (SpecialPropertyFlags): bit 0 sees invisible, bit 1 is invisible.
func monster_invisible(m: Dictionary) -> bool:
	return (int(m.get("pflags", 0)) & 2) != 0


func monster_sees_invisible(m: Dictionary) -> bool:
	return (int(m.get("pflags", 0)) & 1) != 0


func sees_invisible(c: Dictionary) -> bool:
	return has_state(c, "seeinv")


func is_invisible(c: Dictionary) -> bool:
	return has_state(c, "invis")


## Does a worn item count? Only if it is unaligned or has your own alignment
## (Character.ItemHelps).
func item_helps(c: Dictionary, id: String) -> bool:
	var a := item_align(id)
	return a == "u" or a == "" or a == String(ALIGN_SHORT.get(String(c.get("align", "neutral")), "n"))


## The abilities from what you wear (sub120F): bit 0 Levitate, 1 Invisible, 2 Protect,
## 3 See Invisible, 4 Critical Hit, 5 Backstab.
func gear_bits(c: Dictionary) -> int:
	var mask := 0
	for slot in DB.SLOTS:
		var id := String(c.get(slot, ""))
		if id != "" and DB.ITEMS.has(id) and item_helps(c, id):
			mask |= int(DB.ITEMS[id].get("iabil", 0))
	return mask


const GEAR_STATE_BIT := {"levitate": 0, "invis": 1, "protect": 2, "seeinv": 3}


## A state from a spell or from the equipment (sub0894).
func has_state(c: Dictionary, k: String) -> bool:
	if c.get("ail", {}).has(k):
		return true
	if GEAR_STATE_BIT.has(k):
		return (gear_bits(c) & (1 << int(GEAR_STATE_BIT[k]))) != 0
	return false


## The states in the original's order (gv07E2$), shown in red next to the stats.
const STATE_NAMES := ["Poisoned", "Diseased", "Paralyzed", "Levitating", "Invisible", "See Invisible", "Protected"]
const STATE_KEYS := ["poison", "disease", "para", "levitate", "invis", "seeinv", "protect"]


func states_of(c: Dictionary) -> Array:
	var out := []
	var ail: Dictionary = c.get("ail", {})
	for i in STATE_KEYS.size():
		var k: String = STATE_KEYS[i]
		var on := has_state(c, k) if GEAR_STATE_BIT.has(k) else ail.has(k)
		out.append(STATE_NAMES[i] if on and (k != "para" or int(ail[k]) != 0) else "")
	return out


## --- The monsters' special attacks (MonsterAttack via OpenDejenol) ---

func _hurt_char(c: Dictionary, dmg: int, cause: String) -> String:
	if dmg <= 0:
		return ""
	c["hp"] = int(c["hp"]) - dmg
	if int(c["hp"]) <= 0:
		c["hp"] = 0
		c["alive"] = false
		c["killed_by"] = cause
		return Lang.t(" [color=#c00000]%s falder![/color]") % c["name"]
	return ""


func _vb_int(x: float) -> int:
	return round_even(x)


## Fire/cold breath (bit 3/4), once per group before melee.
func monster_breath(m: Dictionary, c: Dictionary) -> String:
	var af := int(m.get("aflags", 0))
	var fire := (af & (1 << 3)) != 0
	var cold := (af & (1 << 4)) != 0
	if not fire and not cold:
		return ""
	var ml := int(m.get("glvl", 1))
	var chance := 50
	var top := highest_guild_level(c)
	if top > ml + ml / 4.0:
		chance = 80
	if top < ml - ml / 4.0:
		chance = 20
	if rng.randi_range(0, 99) >= chance:
		return ""
	var l := _vb_int(ml * log(ml + 1.0))
	if l <= 0:
		return ""
	var rng_v := int(floorf(((log(float(l)) + l / 15.0) / log(1.08) - int(c["level"]) / 20.0) + 1.0))
	var dmg := _vb_int(((floorf((rng.randf() * rng_v + 1.0) / 2.0) + rng_v / 4.0) * 0.7) / 2.0)
	# The companions first; their resistance is subtracted for those who come after.
	var comps: Array = c.get("companions", [])
	for comp in comps.duplicate():
		if int(comp["hp"]) <= 0:
			continue
		var cr := _comp_res(comp, 0 if fire else 1)
		if cr > 0:
			dmg = _vb_int(dmg - dmg * ((cr / 2.0) * 0.01))
		comp["hp"] = int(comp["hp"]) - dmg
		if int(comp["hp"]) <= 0:
			comp["hp"] = 0
	companions_fall(c)
	var res := resist_of(c, 0 if fire else 1)
	if res > 0:
		dmg = _vb_int(dmg - dmg * ((res / 2.0) * 0.01))
	if dmg <= 0:
		return ""
	Sound.play("FIRE")
	return "[color=#b00000]%s was Breathed on for %d![/color]%s" % [c["name"], dmg,
		_hurt_char(c, dmg, "the breath attack of a " + String(m["name"]))]


## After a strike that hit: acid, electricity, aging, drain, stoning, poison, disease,
## destroyed items and theft, each by its own flag and chances.
## After the group's attack (MonsterAttack.cs:576-760). Aging, drain, stoning, poison, disease and
## paralysis need a strike that hits and does damage; destruction (bit 12) and theft (bit 13)
## are rolled on each of the group's turns. watched_defends: the selected character is defending (×1.5).
func monster_after_hit(m: Dictionary, c: Dictionary, dealt: int, any_hit: bool = true, watched_defends: bool = false) -> Array:
	var out := []
	var af := int(m.get("aflags", 0))
	var ml := int(m.get("glvl", 1))
	var found := int(m.get("found", 1))
	var con := stat(c, "con")
	var lvl := int(c["level"])
	if not c["alive"] or lvl < 0:
		return out
	if dealt > 0 and any_hit:
		_after_hit_ailments(m, c, out, af, ml, found, con)
		if not c["alive"]:
			return out
	_after_hit_items(m, c, dealt, out, af, ml, found, lvl, watched_defends)
	return out


func _after_hit_ailments(m: Dictionary, c: Dictionary, out: Array, af: int, ml: int, found: int, con: int) -> void:
	# Aging (bit 9)
	if af & (1 << 9) and rng.randi_range(1, 100) > con * 2.5 - found * 2:
		var years := clampi(_vb_int(ml / 50.0), 1, 5)
		var days := mini(int(floorf(rng.randf() * 365 * 5)) + 1, years * 365)
		_age_days(c, days)
		Sound.play("WITHER")
		out.append("%s %s" % [age_text(days), "%s is now older!" % c["name"]])
	# Drain (bit 7)
	if af & (1 << 7):
		var drained := false
		var tries := int(floorf(rng.randf() * _vb_int(found / 2.0 + 0.5))) + 1
		var lim := race_limits(String(c["race"]))
		for i in tries:
			if rng.randi_range(1, 100) <= resist_of(c, 9):
				continue
			if rng.randi_range(1, 100) <= con * 2.5 - found * 2:
				continue
			var pick := int(floorf(rng.randf() * 6.0 + 1.0))
			drained = true
			if pick <= 5:
				var st: String = DB.STATS[pick]
				c[st] = maxi(int(lim["min"].get(st, 3)), int(c[st]) - 1)
				out.append("%s had %s decreased by 1." % [c["name"], Lang.t(DB.STAT_NAMES[st])])
			else:
				c["max_hp"] = maxi(highest_guild_level(c), int(c["max_hp"]) - 2)
				c["hp"] = mini(int(c["hp"]), int(c["max_hp"]))
		if drained:
			Sound.play("DRAIN")
			out.append("%s has been drained!" % c["name"])
	# Stoning (bit 8)
	if af & (1 << 8) and rng.randi_range(1, 100) > resist_of(c, 7):
		var ch := minf(95.0, con * (log(float(maxi(1, con))) / log(2.5)) - found)
		if rng.randi_range(1, 100) > ch:
			Sound.play("STONE")
			c["hp"] = 0
			c["alive"] = false
			c["stoned"] = true
			c["killed_by"] = "being turned to stone by a " + String(m["name"])
			out.append("[color=#c00000]%s was turned to stone by a %s.[/color]" % [c["name"], m["name"]])
			return
	# Poison (bit 0) and disease (bit 1)
	if af & 1 and rng.randi_range(1, 100) > resist_of(c, 5) and not c["ail"].has("poison"):
		c["ail"]["poison"] = found
		Sound.play("POISON")
		out.append("%s has been Poisoned!" % c["name"])
	if af & 2 and rng.randi_range(1, 100) > resist_of(c, 4) and not c["ail"].has("disease"):
		c["ail"]["disease"] = found
		Sound.play("DISEASE")
		out.append("%s has been Diseased!" % c["name"])
	# Paralysis (bit 2)
	if af & (1 << 2) and not is_paralyzed(c):
		var pch := mini(95, resist_of(c, 8) + con)
		if rng.randi_range(1, 100) > pch:
			c["ail"]["para"] = maxi(1, ml)
			Sound.play("PARAL")
			out.append("%s has been Paralyzed!" % c["name"])


func _after_hit_items(m: Dictionary, c: Dictionary, dealt: int, out: Array, af: int, ml: int, found: int, lvl: int, watched_defends: bool) -> void:
	# Destroy an item (bit 12): a random one of the pack's 39 slots. The original rolls a slot and sees
	# what is in it (MONSMOD.BAS:3288-3315), so worn equipment can be lost too
	# (OpenDejenol MonsterAttack.cs: no Equipped check), as with the slime trap.
	if af & (1 << 12):
		var slot := int(floorf(rng.randf() * 39)) + 1
		var held := held_slots(c)
		if slot <= held.size():
			var h: Array = held[slot - 1]
			var id := String(c[h[1]]) if String(h[0]) == "worn" else String(c["bag"][int(h[1])])
			if DB.ITEMS.has(id) and destructible(id):
				var dex := int(c["dex"])
				var chance3 := clampi((45 - found) + (dex + dex) * 2 - int(m.get("dex", 10)) * 2, 25, 90)
				if is_paralyzed(c):
					chance3 = clampi(round_even((45 - found) + (dex + dex) / 2.0 - int(m.get("dex", 10)) * 2), 25, 90)
				if rng.randi_range(1, 100) > chance3 and int(DB.ITEMS[id].get("level", 0)) - 2 <= found:
					Sound.play("SLIMETR")
					out.append("%s: %s destroyed!." % [m.get("shown", m["name"]), DB.ITEMS[id]["name"]])
					# That exact copy, with its own charges and its own identification.
					destroy_held(c, h)
	# Theft (bit 13): gold
	if af & (1 << 13):
		# The theft skill is the selected character's, whoever is robbed (MONSMOD.BAS:3316ff).
		var w := winning_guild(active_char() if not active_char().is_empty() else c, 0)
		var score := rng.randi_range(0, 99) + int(floorf(rng.randf() * (int(w[1]) * float(w[0])) + int(w[1]) / 2.0 * 1.5))
		if watched_defends:
			score += score / 2
		score -= _vb_int(float(dealt) / maxi(1, int(c["max_hp"])) * 100.0)
		if score - ml * 2 < 50:
			var gold := int(floorf(rng.randf() * (((depth + int(m.get("matk", 0))) * (3353.452 * ml)) / maxi(1, lvl))))
			gold = mini(gold, int(c["gold"]))
			if gold > 0:
				c["gold"] = int(c["gold"]) - gold
				out.append("%s had %s Gold Stolen!" % [c["name"], fmt(gold)])
			var took := ""
			# If it goes really well, the thief also takes an item (MONSMOD.BAS:3351). The original rolls
			# Int(Rnd * 39) + 2, so the item in the first slot can never be stolen (OpenDejenol
			# MonsterAttack.TheftSlot). With "Fix: Thief's Reach" the roll covers all the slots.
			# The guilds' quest items cannot be stolen (ChestTraps.Destructible, MonsterAttack.cs:762).
			if score - ml * 2 <= 10:
				var k := rng.randi_range(0, 38) if Display.fix_theft else rng.randi_range(1, 39)
				var pack: Array = c["bag"]
				if k < pack.size() and destructible(String(pack[k])):
					took = String(pack[k])
					out.append("%s: \"Thanks for the %s, %s!\"" % [m.get("shown", m["name"]), DB.ITEMS[took]["name"], c["name"]])
					remove_item_at(c, k)
			if gold > 0 or took != "":
				Sound.play("STEAL")
			# The thief runs off (70 %); otherwise it still has the loot on it when it dies.
			if (rng.randi_range(1, 100) > 30 and gold > 0) or took != "":
				m["thief_leaves"] = true
				m["thief_gold"] = gold
				m["thief_item"] = String(DB.ITEMS[took]["name"]) if took != "" else ""
			else:
				m["stolen_gold"] = int(m.get("stolen_gold", 0)) + gold


## The pack's slots in order, as the original counts them: worn equipment included (it is
## in the same pack and just marked as worn). ["worn", slot] or ["bag", number].
func held_slots(c: Dictionary) -> Array:
	var held := []
	for sl in DB.SLOTS:
		if String(c.get(sl, "")) != "":
			held.append(["worn", sl])
	for k in c.get("bag", []).size():
		held.append(["bag", k])
	return held


## The item in one of the pack's slots is lost (slime, monsters' destruction). That exact copy
## is removed, with its own charges and its own identification.
func destroy_held(c: Dictionary, h: Array) -> void:
	if String(h[0]) == "worn":
		var sl := String(h[1])
		c[sl] = ""
		c.get("cursed", {}).erase(sl)
		c.get("eqch", {}).erase(sl)
		c.get("eqidl", {}).erase(sl)
		c["mp"] = mini(int(c["mp"]), max_mp_total(c))
	else:
		remove_item_at(c, int(h[1]))


## ChestTraps.Destructible: quest/guild items (SpecialType 500 + guild) cannot be destroyed.
func destructible(id: String) -> bool:
	if not DB.ITEMS.has(id):
		return false
	var sp := int(DB.ITEMS[id].get("special", 0))
	return sp < 500 or sp > 500 + DB.GUILDS.size() - 1


## Monsters' and companions' critical hits/backstabs (MONSMOD.BAS).
func monster_crit_chance(glvl: int, found: int, target_level: int, stab: bool) -> float:
	var p := (log(glvl / (500.0 if stab else 650.0) + 1.0) * 100.0) * log(found + 1.0) \
		- log(target_level / 999.0 + 1.0) * 100.0
	return clampf(p, 4.0 if stab else 2.0, 75.0 if stab else 50.0)


## Extra swings from the guild's Multiple Swings (FRMCTYG.BAS): the threshold doubles each time.
func extra_swings(c: Dictionary) -> int:
	var best := 0
	var lv := _levels_of(c)
	for g in lv:
		var ab: Array = DB.GUILDS.get(g, {}).get("abil", [])
		var m := float(ab[3]) if ab.size() > 3 else 0.0
		if m <= 0.0:
			continue
		var step := log(10.0 - m + 1.0)
		var threshold := float(roundi(step * 50.0))
		var extra := 0
		for level in range(1, int(lv[g]) + 1):
			if level > threshold:
				extra += 1
				threshold = float(roundi(step * (threshold * 2.0)))
		best = maxi(best, extra)
	return best


## Experience for damage (sub0CDF): Exp_Awarded_Formula, the party size takes off 4 % per extra member.
func exp_awarded(hits: int, mon_glvl: int, cur_level: int, by_companion: bool = false) -> int:
	if hits <= 0:
		return 0
	var h := float(hits)
	var xp := h * (9.0 - log(h + 1.0)) * (20.0 - log(h)) * (mon_glvl + 50) * (0.25 if by_companion else 1.0) \
		* (1.0 / (1.0 + cur_level / 333.0)) / 1000.0
	var pf := 1.0 - (maxi(1, party.size()) - 1) * 0.04
	return roundi(pf * roundi(xp))


func spell_level_of_level(guild_level: int) -> int:
	return clampi(int(guild_level / 2.0 + 0.5), 1, 255)


## Caster level: the highest among the guilds that can cast the spell.
func spell_level(c: Dictionary, sid: String, current_only: bool = false) -> int:
	if item_level_override > 0:
		return item_level_override
	var lv := _levels_of(c)
	var best := 1
	for g in lv:
		if current_only and g != c["guild"]:
			continue
		if DB.GUILDS.has(g) and DB.GUILDS[g].get("spells", {}).has(sid):
			best = maxi(best, spell_level_of_level(int(lv[g])))
	return best


## monGetSpellHits / mdrcharCastSpell (via OpenDejenol).
func spell_amount(c: Dictionary, sid: String) -> int:
	var sp: Dictionary = DB.SPELLS[sid]
	var heal := String(sp.get("type", "")).begins_with("heal")
	if not sp.has("base"):
		return maxi(1, roll_arr(sp.get("dice", [1, 6])))
	var sl := maxi(1, spell_level(c, sid, heal))  # heal: the current guild's level (FIDELITY:205)
	var base := float(sp["base"])
	var power := float(sp.get("power", 1))
	var mod1 := 0.0
	if heal:
		mod1 = base + base * log(float(sl)) / log(10.0) + int(sl / 10.0 * (power - 1.0))
	else:
		mod1 = base + base * log(float(sl) + 1.0) / log(5.0) + int(sl / 10.0 * (power - 1.0))
	var mod2 := int(rng.randf() * (mod1 - (sl - 1) / float(sl * sl)) / 2.0) + 1
	return maxi(1 if heal else 0, int(mod1 - mod2))


## Which resistance (of the monster's 12) a spell hits.
func spell_resist(sp: Dictionary, m: Dictionary) -> int:
	var r: Array = m.get("resist", [])
	if r.size() < 12:
		return 0
	if int(sp.get("resist", -1)) >= 0 and int(sp["resist"]) < r.size():
		return clampi(int(r[int(sp["resist"])]), 0, 100)
	# The original (monGetSpellHits): no resistance index = no resistance.
	if sp.get("mordor", false):
		return 0
	var cls := int(sp.get("mclass", -1))
	var idx := cls if cls >= 0 and cls <= 3 else 6
	return clampi(int(r[idx]), 0, 100)


## Spell points for a spell (fn1485 / Spellbook.Cost via OpenDejenol).
func spell_cost(c: Dictionary, sp: Dictionary) -> int:
	var n := _spell_cost_raw(c, sp)
	# An item (for example a potion) also works for someone who cannot cast the spell themselves
	# (the cost is then 0). item_cast checks whether the cost was paid to use a charge,
	# so here at least 1 is counted.
	if _item_casting and n <= 0:
		return 1
	return n


func _spell_cost_raw(c: Dictionary, sp: Dictionary) -> int:
	if not sp.has("u4"):
		return int(sp.get("mp", 1))
	var cls := int(sp.get("mclass", 0))
	var best := 0
	var floor_v := -1
	var lv := _levels_of(c)
	for g in DB.GUILD_ORDER:
		if not lv.has(g) or int(lv[g]) <= 0:
			continue
		var gd: Dictionary = DB.GUILDS[g]
		var caps: Array = gd.get("caps", [])
		var rates: Array = gd.get("rate", [])
		if cls < 0 or cls >= caps.size() or int(sp["level"]) > int(caps[cls]) or int(caps[cls]) <= 0:
			continue
		var rate := float(rates[cls]) if cls < rates.size() else 1.0
		if rate == 0.0:
			rate = 1.0
		var sl := spell_level_of_level(int(lv[g]))
		var rated := roundi(int(sp["level"]) * rate)
		var exact := float(rated) * int(sp["u4"]) * rate * 19.0 / (10.0 * sl)
		var cost := int(floorf(exact))
		if absf(exact - roundf(exact)) < 0.0000001:
			cost = roundi(exact) - 1
		if cost > best and best != 0:
			continue
		best = cost
		if rated < floor_v or floor_v == -1:
			floor_v = rated
		if best < floor_v:
			best = floor_v
	return maxi(0, best)

func _gear_sum(c: Dictionary, key: String) -> int:
	var total := 0
	for slot in DB.SLOTS:
		var id: String = c.get(slot, "")
		if id != "" and DB.ITEMS.has(id):
			total += int(DB.ITEMS[id].get(key, 0))
	return total


func item_slot(item_id: String) -> String:
	var it: Dictionary = DB.ITEMS[item_id]
	if it.has("slot"):
		return String(it["slot"])
	if it["type"] == "weapon" or it["type"] == "armor":
		return String(it["type"])
	return ""


func is_drinkable(item_id: String) -> bool:
	return DB.ITEMS.has(item_id) and DB.ITEMS[item_id]["type"] in ["potion", "mana"]


func potion_count() -> int:
	var n := 0
	for id in bag:
		if DB.ITEMS.has(id) and DB.ITEMS[id]["type"] == "potion":
			n += 1
	return n


func use_stat_item(c: Dictionary, item_id: String) -> String:
	var it: Dictionary = DB.ITEMS[item_id]
	var stat := String(it["stat"])
	# As in the original: at most 5 above the race's natural maximum.
	var cap := int(race_limits(String(c["race"]))["max"].get(stat, 20)) + 5
	if int(c[stat]) >= cap:
		return "%s cannot raise %s any further." % [c["name"], Lang.t(DB.STAT_NAMES[stat])]
	bag.remove_at(bag.find(item_id))
	c[stat] = mini(cap, int(c[stat]) + 1)
	return Lang.t("%s drikker %s og får +1 %s.") % [c["name"], it["name"], Lang.t(DB.STAT_NAMES[stat])]


## Random treasure from a chest. With Mordor data it is chosen among the original's
## items from the matching levels, weighted by how rare they are.
func random_loot(at_depth: int) -> String:
	if not DB.mordor_loaded:
		return DB.RARE_LOOT[rng.randi_range(0, DB.RARE_LOOT.size() - 1)]
	var bands := {1: [0, 2], 2: [1, 5], 3: [3, 9], 4: [6, 16]}
	var band: Array = [maxi(0, at_depth - 2), at_depth + 1]
	if DB.MAX_DEPTH <= DB.BASE_MAX_DEPTH:
		band = bands[clampi(at_depth, 1, 4)]
	var pool := []
	var weights := []
	var total := 0
	for id in DB.ITEMS:
		var it: Dictionary = DB.ITEMS[id]
		if not it.get("mordor", false) or it.get("variant", false):
			continue
		var lv := int(it.get("level", 0))
		if lv < int(band[0]) or lv > int(band[1]):
			continue
		var w := maxi(1, int(it.get("rarity", 1)))
		pool.append(id)
		weights.append(w)
		total += w
	if pool.is_empty():
		return ""
	var r := rng.randi_range(1, total)
	for i in pool.size():
		r -= int(weights[i])
		if r <= 0:
			return random_alignment(String(pool[i]))
	return random_alignment(String(pool[pool.size() - 1]))


# --- Alignment on items ---------------------------------------------

func base_of(id: String) -> String:
	return String(DB.ITEMS[id].get("base", id)) if DB.ITEMS.has(id) else id


## "u", "g", "n" or "e".
func item_align(id: String) -> String:
	return String(DB.ITEMS[id].get("align", "u")) if DB.ITEMS.has(id) else "u"


func variant_of(base: String, a: String) -> String:
	if a == "u":
		return base
	var v := "%s@%s" % [base, a]
	return v if DB.ITEMS.has(v) else base


## Found items get a random one of the alignments the item can have.
func random_alignment(base: String) -> String:
	var bits := int(DB.ITEMS[base].get("aligns", 1))
	var opts := []
	for a in ["u", "g", "n", "e"]:
		if bits & int({"u": 1, "g": 2, "n": 4, "e": 8}[a]):
			opts.append(a)
	if opts.is_empty():
		return base
	return variant_of(base, String(opts[rng.randi_range(0, opts.size() - 1)]))


const ALIGN_SHORT := {"good": "g", "neutral": "n", "evil": "e"}


## Does the item's alignment fit the character? Without alignment it always fits.
func align_fits(c: Dictionary, id: String) -> bool:
	var a := item_align(id)
	return a == "u" or a == String(ALIGN_SHORT.get(String(c.get("align", "neutral")), "n"))


## A good item on an evil character (and the other way round) binds like a curse.
func align_opposite(c: Dictionary, id: String) -> bool:
	var a := item_align(id)
	var me := String(ALIGN_SHORT.get(String(c.get("align", "neutral")), "n"))
	return (a == "g" and me == "e") or (a == "e" and me == "g")


# --- The store's stock -------------------------------------------------------
## {base_id: {"u": n, "g": n, "n": n, "e": n}}; saved with the world.
var store_stock: Dictionary = {}
## The tavern (Mordor II): news and bounties, see tavern.gd.
var tavern: Dictionary = {}
## Confinement: "ref:a" -> count (a = g/n/e). Empty until the store opens the first time.
var pens: Dictionary = {}
## Is the party standing in fog? Monsters are then only seen as their class. Read from the map like anti_magic.
var in_fog: bool:
	get:
		return (square_flags() & Levels.FOG) != 0
var _sq_level: Dictionary = {}
var _sq_key := ""


## The map's flags on the square the party stands on. 0 in town (depth 0): there are no special squares.
func square_flags() -> int:
	if depth <= 0:
		return 0
	var key := "%d|%d|%d|%s" % [depth, base_seed, DB.MAPS.size(), DB.mordor_source]
	if key != _sq_key or _sq_level.is_empty():
		_sq_level = Levels.get_level(depth, DB.MAPS, level_seed(depth), DB.MAX_DEPTH)
		_sq_key = key
	return Levels.flags(_sq_level, pos)
## The big automap is open instead of the minimap (remembered between levels).
var big_map_on := false


## The store's starting stock as in the original (MAINMOD.BAS via OpenDejenol): the six artifacts
## one of each; items from level 0-1 up to 200,000: with alignment one G, N and E, without
## alignment 99 (level 0, the store's fixed goods) or 5.
func stock_of(base: String) -> Dictionary:
	if not store_stock.has(base):
		var st := {"u": 0, "g": 0, "n": 0, "e": 0}
		var it: Dictionary = DB.ITEMS.get(base, {})
		var rid := int(it.get("rid", 0))
		var price := int(it.get("price", 0))
		if not it.get("mordor", false):
			st["u"] = 99
		elif is_guild_item(base):
			pass   # the guild's crests have no price in the original (Price = 0) and never go on the shelf
		elif rid >= 356 and rid <= 361:
			st[{358: "g", 359: "e"}.get(rid, "n")] = 1
		elif int(it.get("level", 0)) > 1 or price > 200000 or price == 0 or is_cursed(base):
			pass
		elif int(it.get("aligns", 1)) > 1:
			st["g"] = 1
			st["n"] = 1
			st["e"] = 1
		else:
			st["u"] = 99 if int(it.get("level", 0)) == 0 else 5
		store_stock[base] = st
	return store_stock[base]


## The guild's items (crests): special 500 + the guild's number (ItemUse.IsGuildIssued). Cannot be bought or sold.
func is_guild_item(id: String) -> bool:
	var base := base_of(id)
	return DB.ITEMS.has(base) and int(DB.ITEMS[base].get("special", 0)) >= 500


func stock_count(base: String, a: String) -> int:
	return int(stock_of(base).get(a, 0))


## modItemCost: fixed goods (level 0) at the list price, otherwise cheaper the more there are in stock.
func store_price(base: String, a: String) -> int:
	var it: Dictionary = DB.ITEMS[base]
	var p := float(it["price"])
	if int(it.get("level", 0)) == 0 or not it.get("mordor", false):
		return int(p)
	var n := stock_count(base, a)
	if n <= 0:
		return 0
	var shelf := mini(n - 1, 9)
	return roundi(1.5 * p / (log(float(shelf + 1)) + 1.15) - log(float(it.get("charges", 0)) + 1.0) * 0.05 * p)


## Drinks, scrolls and the like are bought a whole item's charges at a time (StoreStock.SoldByCharge).
func sold_by_charge(id: String) -> bool:
	var it: Dictionary = DB.ITEMS[base_of(id)]
	return int(it.get("charges", 0)) > 0 and int(it.get("itype", -1)) in [23, 24, 25, 26, 27, 28, 30, 31]


## What the store pays (fn273B): 0.9 × price / (stock + 1.15) / (ID step + 1),
## minus 5 % per log(|charges - full| + 1) (×5 for items sold per charge).
func store_sell_price(id: String, lvl: int = -1, charges: int = -1) -> int:
	var base := base_of(id)
	var it: Dictionary = DB.ITEMS[base]
	var stock := stock_count(base, item_align(id))
	if stock == 0:
		for a in ["u", "g", "n", "e"]:
			if stock_count(base, a) > 0:
				stock = 1
				break
	stock = mini(stock, 9)
	var idc := 3 - (id_level(id) if lvl < 0 else lvl)
	if idc == 0 and is_cursed(id):
		return 0
	var full := int(it.get("charges", 0))
	var ch := full if charges < 0 else charges
	var factor := 1.0
	if sold_by_charge(id):
		factor = 5.0
		if ch > full:
			ch = full
	factor *= log(float(absi(ch - full)) + 1.0)
	var based := round_even(0.9 * float(it["price"]) / (stock + 1.15) / (idc + 1))
	return round_even(based - factor * (0.05 * based))


## Identification (fn271B).
func identify_fee(id: String, lvl: int = -1) -> int:
	var base := base_of(id)
	var stock := mini(stock_count(base, item_align(id)), 9)
	var countdown := 3 - (id_level(id) if lvl < 0 else lvl)
	if countdown <= 0:
		return 0
	return round_even(0.23 * float(DB.ITEMS[base]["price"]) / ((stock / 2.0 + 1.0) * 0.9) / countdown + 1.0)


## Realign (cmdRealign_Click): 0.72 × price, double from G to E and the other way round.
func realign_cost(id: String, to: String) -> int:
	var from := item_align(id)
	var steps := {"u": 0, "g": 1, "n": 2, "e": 3}
	var far := absi(int(steps.get(from, 0)) - int(steps.get(to, 0))) > 1
	return roundi(0.72 * float(DB.ITEMS[base_of(id)]["price"]) * (2.0 if far else 1.0))


func can_realign(id: String, to: String) -> bool:
	var from := item_align(id)
	# Unaligned can be realigned too (FRMCTYS.BAS:863-871: Items.Align > 1).
	if from == to:
		return false
	var rid := int(DB.ITEMS[base_of(id)].get("rid", 0))
	if rid >= 356 and rid <= 361:
		return false
	return (int(DB.ITEMS[base_of(id)].get("aligns", 1)) & int({"g": 2, "n": 4, "e": 8}[to])) != 0


## Other adventurers trade with the store while you are away (mdrReplenishStore via OpenDejenol).
## Runs when the party's first person rests in town: each round 60 % someone sells something,
## 40 % someone buys something; the chance of one more round is the days (1-50 %).
func replenish_store(days: int, pens_too: bool = true) -> void:
	if not DB.mordor_loaded:
		return
	if pens_too:
		replenish_pens(days)
	var items := _items_in_order()
	if items.is_empty():
		return
	var deepest := 1
	for c in roster.values():
		deepest = maxi(deepest, int(c.get("deepest", 1)))
	deepest = clampi(deepest, 1, 14)
	var chance := clampf(float(days), 1.0, 50.0)
	var last := 0
	for guard in 500:
		if rng.randf() * 100.0 > chance:
			break
		var adding := rng.randf() * 100.0 < 60.0
		var roll := int(floorf(rng.randf() * 100.0)) + 1
		var fl := 0
		for f in range(1, deepest + 1):
			if roll < 100.0 - (f / float(deepest + 1)) * 100.0:
				fl = f
			else:
				break
		fl = clampi(fl, 1, deepest)
		for tries in range(1, 101):
			var kind := round_even(rng.randf() * 35.0)
			var first := -1
			for k in items.size():
				var it: Dictionary = DB.ITEMS[items[k]]
				if int(it.get("itype", -1)) == kind and int(it.get("level", 0)) <= fl:
					first = k
					break
			var chosen := -1
			if first >= 0:
				for k in range(first, items.size()):
					var it2: Dictionary = DB.ITEMS[items[k]]
					if int(it2.get("level", 0)) > fl or int(it2.get("itype", -1)) != kind:
						last = k - 1
						break
				last = maxi(last, first)
				var total := 0.0
				for k in range(first, last + 1):
					total += float(DB.ITEMS[items[k]].get("rarity", 0))
				var pick := rng.randf() * 100.0
				var acc := 0.0
				for k in range(first, last + 1):
					var r := float(DB.ITEMS[items[k]].get("rarity", 0))
					acc += round_even(r / total * 100.0) if r > 0.0 and total > 0.0 else 0
					if pick <= acc:
						chosen = k
						break
			if chosen >= 0:
				var base := String(items[chosen])
				var it3: Dictionary = DB.ITEMS[base]
				if is_cursed(base) or int(it3.get("level", 0)) <= 0:
					chosen = -1
				else:
					var st := stock_of(base)
					if adding:
						var a := "u"
						var bits := int(it3.get("aligns", 1))
						if bits > 1:
							var names := ["u", "g", "n", "e"]
							for t in 50:
								var k2 := int(floorf(rng.randf() * 4.0))
								if bits & (1 << k2):
									a = names[k2]
									break
						if int(st[a]) < 9:
							st[a] = int(st[a]) + 1
					else:
						if int(st["u"]) <= 0:
							chosen = -1
						else:
							var opts := []
							for a2 in ["u", "g", "n", "e"]:
								if int(st[a2]) > 0:
									opts.append(a2)
							var take: String = opts[rng.randi_range(0, opts.size() - 1)]
							st[take] = int(st[take]) - 1
			if chosen >= 0:
				break


## Buying takes from the shelf, except the store's fixed goods without alignment.
func store_take(base: String, a: String) -> void:
	var it: Dictionary = DB.ITEMS[base]
	if int(it.get("level", 0)) > 0 or a != "u":
		var st := stock_of(base)
		st[a] = maxi(0, int(st[a]) - 1)


## Sold items go on the shelf (not cursed, at most 9 per alignment).
func store_put(id: String) -> void:
	var base := base_of(id)
	var a := item_align(id)
	var it: Dictionary = DB.ITEMS[base]
	if int(it.get("level", 0)) == 0 and a == "u":
		return
	if is_cursed(id) or is_guild_item(id):
		return
	var st := stock_of(base)
	if int(st[a]) < 9:
		st[a] = int(st[a]) + 1


func xp_needed(c: Dictionary) -> int:
	return xp_for(c, int(c["level"]))


func xp_for(c: Dictionary, lv: int) -> int:
	var gd: Dictionary = DB.GUILDS[c["guild"]]
	if not gd.has("expf"):
		return roundi(50 * lv * lv * float(gd.get("xp_factor", 1.0)))
	# fn12A1 (MAINMOD2.BAS via OpenDejenol): the guild's and the race's Exp numbers.
	var gexp := float(gd["expf"])
	var rexp := float(DB.RACES.get(String(c["race"]), {}).get("expf", 0.0)) + 1.0
	var acc := 0.0
	for i in range(1, lv + 1):
		var a := snappedf((i + i) * gexp, 0.0001)
		var bb := snappedf(float(i) / 2.0 * 2.0 + (i - 1), 0.0001)
		acc = snappedf((a / 12.0 * 500.0 * i + 344.0 * bb - 2.0) / 10.0, 0.0001)
	var f := (log(rexp) / log(rexp + 1.0) + 1.0) - 0.7 + rexp / 25.0
	return roundi(snappedf(acc * f, 0.0001))


## The experience at the start of `lv` in guild `g` (fn12A1 one level down).
func _xp_start(c: Dictionary, g: String, lv: int) -> int:
	if lv <= 1 or not DB.GUILDS.has(g):
		return 0
	var tmp := {"guild": g, "race": c.get("race", "")}
	return xp_for(tmp, lv - 1)


func can_train(c: Dictionary) -> bool:
	return c["alive"] and int(c["xp"]) >= xp_needed(c)


## For Party Information: [text, colour, explanation] about whether the character can level, is pinned,
## or how far it has got toward the next level.
func level_tag(c: Dictionary) -> Array:
	if not c.get("alive", true):
		return ["", Color(0.27, 0.27, 0.27), ""]
	if is_pinned(c):
		return ["Pin", Color(0.55, 0.0, 0.55),
			Lang.t("Låst fast: du får ikke mere erfaring, før du stiger et niveau i dit laug.")]
	if can_train(c):
		return ["Level", Color(0.0, 0.45, 0.0), Lang.t("Kan stige et niveau i dit laug.")]
	var lv := int(c["level"])
	var lo := xp_for(c, lv - 1) if lv > 1 else 0
	var hi := xp_for(c, lv)
	var pct := clampi(int(floor(100.0 * float(int(c["xp"]) - lo) / float(maxi(1, hi - lo)))), 0, 99)
	return ["%d%%" % pct, Color(0.27, 0.27, 0.27),
		Lang.t("%d%% af vejen til næste niveau (%d af %d erfaring).") % [pct, int(c["xp"]), hi]]


## "Pinned": has enough experience for the next level and lacks 1 point for the level after.
func is_pinned(c: Dictionary) -> bool:
	return int(c["xp"]) >= xp_for(c, int(c["level"]) + 1) - 1


## Experience goes to the one who hits/kills (the manual), and there is less to gain
## the more there are in the party ("For best experience, run solo!").
func give_xp(c: Dictionary, amount: int) -> String:
	if amount <= 0 or not c["alive"]:
		return ""
	# The party size is already counted in exp_awarded (as in the original).
	var was := is_pinned(c)
	var cap := xp_for(c, int(c["level"]) + 1) - 1
	var gain := mini(cap - int(c["xp"]), amount)
	# Total Exp. is counted from the experience BEFORE the gain. Before, the first gain was counted twice
	# when the character did not have a total yet (it was read after xp was added).
	var before := int(c["xp"])
	c["xp"] = before + maxi(0, gain)
	c["total_xp"] = int(c.get("total_xp", before)) + maxi(0, gain)
	if not was and is_pinned(c):
		return "%s is now pinned." % c["name"]
	return ""


# The guilds' QP (chance of a quest after a level) from the manual's Guild Statistics.
## From the player community's tables (Mordor PlayGuide / RPG Codex / the Mordor wiki):
## hits per level (AH) up to level ML, then MH; experience parameter (Nomad = 8).
const GUILD_HITS := {"g_nomad": [5, 30, 1], "g_warrior": [6, 28, 2], "g_paladin": [5, 29, 2],
	"g_ninja": [4, 25, 2], "g_villain": [4, 26, 2], "g_seeker": [4, 27, 2], "g_thief": [3, 21, 2],
	"g_scavenger": [4, 24, 2], "g_mage": [3, 27, 2], "g_sorcerer": [2, 29, 2], "g_wizard": [2, 41, 2],
	"g_healer": [2, 28, 2]}
const GUILD_XP := {"g_nomad": 8, "g_warrior": 16, "g_paladin": 19, "g_ninja": 21, "g_villain": 21,
	"g_seeker": 18, "g_thief": 15, "g_scavenger": 18, "g_mage": 27, "g_sorcerer": 27, "g_wizard": 30,
	"g_healer": 32}
## Guild levels where you get the 1st, 2nd, 3rd ... extra swing (the dejenol.com forum).
## Only the best guild counts; extra swings are only used when the previous swing killed.
func weapon_swings(c: Dictionary) -> int:
	var w := String(c.get("weapon", ""))
	if w == "" or not DB.ITEMS.has(w):
		return 1
	return maxi(0, int(DB.ITEMS[w].get("swings", 1)))


## Hits at a new level: only if it is the character's highest guild level (alone).
func level_hits(c: Dictionary) -> int:
	var g := String(c["guild"])
	var lv := int(c["level"])
	var levels: Dictionary = c.get("guild_levels", {})
	for other in levels:
		if String(other) != g and int(levels[other]) >= lv:
			return 0
	var gd: Dictionary = DB.GUILDS[g]
	var t: Array = [int(gd["ah"]), int(gd["ml"]), int(gd["mh"])] if gd.has("ah") \
		else GUILD_HITS.get(g, [4, 25, 2])
	if lv > int(t[1]):
		return int(t[2])
	# cmdMake_Click (via OpenDejenol): AH, plus two times out of three 1..AH/5, plus 1..CON-16.
	var gain := int(t[0])
	if rng.randi_range(1, 3) <= 2:
		gain += int(rng.randf() * int(t[0]) / 5.0) + 1
	if int(c["con"]) > 16 and lv < int(t[1]):
		gain += int(rng.randf() * (int(c["con"]) - 16)) + 1
	return gain


const GUILD_QP := {"g_nomad": 20, "g_warrior": 20, "g_paladin": 25, "g_ninja": 35, "g_villain": 25,
	"g_seeker": 20, "g_thief": 15, "g_scavenger": 20, "g_mage": 15, "g_sorcerer": 10,
	"g_wizard": 15, "g_healer": 15}


func quest_text(c: Dictionary) -> String:
	var q: Dictionary = c.get("quest", {})
	if q.is_empty():
		return ""
	if String(q["type"]) == "monster":
		return Lang.t("Dræb: %s") % q["name"]
	return "Bring: %s" % q["name"]


## After a level the guild can give a quest (FRMCTYG.BAS via OpenDejenol): never below
## level 5, the guild's QP % chance, difficulty = level / 25 (1..10), 5 % "lets you off the hook",
## and only above level 15 is there a 25 % chance of having to fetch an item instead of killing.
func _maybe_quest(c: Dictionary) -> String:
	c["quest"] = {}
	var lv := int(c["level"])
	if lv < 5:
		return ""
	var qp := int(DB.GUILDS[c["guild"]].get("quest", GUILD_QP.get(String(c["guild"]), 15)))
	if roundi(rng.randf() * 100.0) > qp:
		return ""
	var tier := clampi(roundi(lv / 25.0), 1, 10)
	if roundi(rng.randf() * 100.0) <= 5:
		return " The Questmaster lets you off the hook."
	if roundi(rng.randf() * 100.0) < 25 and lv > 15 and DB.mordor_loaded:
		var qid := _quest_item(tier)
		if qid != "":
			c["quest"] = {"type": "item", "name": String(DB.ITEMS[qid]["name"]), "id": qid, "guild": c["guild"]}
	if c["quest"].is_empty():
		var m := _quest_monster(tier)
		if m.is_empty():
			return ""
		c["quest"] = {"type": "monster", "name": String(m["name"]), "id": def_id(m), "guild": c["guild"]}
	return Lang.t(" Lauget giver en opgave: %s.") % quest_text(c)


## The monster for a "kill" quest: a random monster class, and within it, 40 % of the time, an
## arbitrary monster from level 1 to `tier`, otherwise one of those on the deepest level ≤ tier.
## Rare monsters are mostly skipped.
func _quest_monster(tier: int) -> Dictionary:
	var by_class := {}
	var seen := {}
	for d in DB.MONSTERS:
		for m in DB.MONSTERS[d]:
			var id := def_id(m)
			if seen.has(id) or int(m.get("found", m.get("mlevel", 1))) > tier:
				continue
			seen[id] = true
			var k := int(m.get("mtype", 0))
			if not by_class.has(k):
				by_class[k] = []
			by_class[k].append(m)
	if by_class.is_empty():
		return {}
	var keys := by_class.keys()
	for tries in 200:
		var list: Array = by_class[keys[rng.randi_range(0, keys.size() - 1)]]
		var pool := list
		if rng.randf() >= 0.4:
			var top := 0
			for m in list:
				top = maxi(top, int(m.get("found", m.get("mlevel", 1))))
			pool = list.filter(func(m): return int(m.get("found", m.get("mlevel", 1))) == top)
		var pick: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
		if int(pick.get("mchance", 100)) < 10 and rng.randf() * 100.0 > 25.0:
			continue
		return pick
	return {}


## The item for a "fetch" quest: at most from level int(tier / 1.5) + 1, worth at least 100 gold,
## not cursed and not from level 0.
func _quest_item(tier: int) -> String:
	var band := int(tier / 1.5) + 1
	var by_kind := {}
	for id in DB.ITEMS:
		var it: Dictionary = DB.ITEMS[id]
		if not it.get("mordor", false) or it.get("variant", false):
			continue
		var l := int(it.get("level", 0))
		# Cursed items cannot become a quest. The import stores the curse as "cursed_flag"
		# (the field "cursed" does not exist on the item, so the filter used to let all cursed items through).
		if l < 1 or l > band or int(it.get("price", 0)) < 100 or bool(it.get("cursed_flag", false)):
			continue
		var k := String(it.get("type", ""))
		if not by_kind.has(k):
			by_kind[k] = []
		by_kind[k].append(id)
	if by_kind.is_empty():
		return ""
	var keys := by_kind.keys()
	for tries in 200:
		var list: Array = by_kind[keys[rng.randi_range(0, keys.size() - 1)]]
		var id: String = list[rng.randi_range(0, list.size() - 1)]
		if int(DB.ITEMS[id].get("rarity", 100)) < 5 and rng.randf() * 100.0 > 25.0:
			continue
		return id
	return ""


## A monster is killed: everyone in the party with it as a quest gets it credited.
func quest_kill(m: Dictionary) -> Array:
	var msgs := []
	for c in party:
		var q: Dictionary = c.get("quest", {})
		if q.is_empty() or String(q["type"]) != "monster":
			continue
		if (String(q["id"]) == def_id(m)) if q.has("id") else (String(q["name"]) == String(m["name"])):
			c["quest"] = {}
			msgs.append(Lang.t("%s har løst sin opgave (%s)!") % [c["name"], m["name"]])
	return msgs


## Forfeit a quest (only when pinned): demoted Int(Log(level + 1)) levels
## (FRMCTYG.BAS:285-296, sub29BD via OpenDejenol Character.ForfeitQuest).
func forfeit_quest(c: Dictionary) -> String:
	if c.get("quest", {}).is_empty() or not is_pinned(c):
		return Lang.t("Man kan kun opgive en opgave, når man er låst fast.")
	# Worn cursed equipment stops it completely (FRMCTYG.BAS:845-850; the spelling mistake is the original's).
	for slot in c.get("cursed", {}):
		if c["cursed"][slot] and String(c.get(slot, "")) != "":
			return "Your Aura is Tainted!\nCnanot forfeit quest until cursed items are removed."
	var from := int(c["level"])
	var drop := int(floorf(log(from + 1.0)))
	var g := String(c["guild"])
	var gd: Dictionary = DB.GUILDS[g]
	var t: Array = [int(gd["ah"]), int(gd["ml"]), int(gd["mh"])] if gd.has("ah") \
		else GUILD_HITS.get(g, [4, 25, 2])
	var levels: Dictionary = c.get("guild_levels", {})
	# Each lost level takes its hits back, from the top (FRMCTYG.BAS:862-885). Never below 15.
	var mh := int(c["max_hp"])
	for lvl in range(from, from - drop, -1):
		var highest := true
		for other in levels:
			if String(other) != g and int(levels[other]) >= lvl:
				highest = false
		if lvl > int(t[1]) or not highest:
			if highest:
				mh -= int(t[2])
		else:
			if rng.randi_range(1, 3) <= 2:
				# A new level gives Int(Rnd × AH / 5) + 1 extra; the original takes Int(...) - 1
				# back (FRMCTYG.BAS:862-885), so two too few. With "Fix: Forfeit Quest Hit
				# Points" the same is taken back as the level gave.
				mh -= int(rng.randf() * int(t[0]) / 5.0) + (1 if Display.fix_forfeit else -1)
			mh -= int(t[0])
		mh = maxi(15, mh)
	c["max_hp"] = mh
	c["hp"] = mh
	c["level"] = maxi(1, from - drop)
	levels[g] = c["level"]
	c["guild_levels"] = levels
	c["quest"] = {}
	c["xp"] = xp_for(c, int(c["level"]) - 1) if int(c["level"]) > 1 else 0
	# What the lower level no longer allows is taken off (fn11B6 without hands).
	var off := []
	for slot in DB.SLOTS:
		var id := String(c.get(slot, ""))
		if id == "" or not DB.ITEMS.has(id):
			continue
		if equip_problem(c, id, "", slot) != "":
			unequip_slot(c, slot)
			off.append(String(DB.ITEMS[id]["name"]))
	c["mp"] = mini(int(c["mp"]), max_mp_total(c))
	var txt := Lang.t("%s opgiver sin opgave og mister %d niveau(er).") % [c["name"], drop]
	if not off.is_empty():
		txt += " " + Lang.t("Taget af: %s.") % ", ".join(off)
	return txt


func train(c: Dictionary) -> String:
	if not can_train(c):
		return Lang.t("%s har ikke nok erfaring endnu.") % c["name"]
	var q: Dictionary = c.get("quest", {})
	if not q.is_empty():
		var qi := -1
		if String(q["type"]) == "item":
			for k in c["bag"].size():
				if base_of(String(c["bag"][k])) == String(q["id"]):
					qi = k
					break
		if qi < 0:
			return Lang.t("%s skal først løse sin opgave: %s.") % [c["name"], quest_text(c)]
	# The gold is checked before the quest item is taken (otherwise it is lost with too little gold).
	var fee := level_fee(c)
	if int(c["gold"]) + int(c["bank_gold"]) < fee:
		return Lang.t("Lauget kræver %s guld for næste niveau.") % fmt(fee)
	if not q.is_empty():
		if String(q["type"]) == "item":
			for k in c["bag"].size():
				if base_of(String(c["bag"][k])) == String(q["id"]):
					remove_item_at(c, k)
					break
		c["quest"] = {}
	# If you lack gold on you, the rest is taken from the bank (as in the original).
	var from_hand := mini(fee, int(c["gold"]))
	c["gold"] = int(c["gold"]) - from_hand
	c["bank_gold"] = int(c["bank_gold"]) - (fee - from_hand)
	c["level"] = int(c["level"]) + 1
	var gl: Dictionary = c.get("guild_levels", {})
	gl[c["guild"]] = c["level"]
	c["guild_levels"] = gl
	var hp_gain := level_hits(c)
	c["max_hp"] = int(c["max_hp"]) + hp_gain
	c["hp"] = c["max_hp"]
	var mp_up := 0 if DB.mordor_loaded else mp_gain(c, false)
	c["max_mp"] = int(c["max_mp"]) + mp_up
	c["mp"] = max_mp_total(c)
	# The original: stats do not go up when you gain a level.
	var stat := ""
	if not DB.mordor_loaded:
		stat = DB.STATS[rng.randi_range(0, DB.STATS.size() - 1)]
		c[stat] = mini(25, int(c[stat]) + 1)
	var txt := Lang.t("%s når niveau %d! +%d liv") % [c["name"], c["level"], hp_gain]
	if hp_gain == 0:
		txt = Lang.t("%s når niveau %d (ingen liv – et andet laug er højere).") % [c["name"], c["level"]]
	if mp_up > 0:
		txt += Lang.t(", +%d mana") % mp_up
	if stat != "":
		txt += ", +1 %s." % Lang.t(DB.STAT_NAMES[stat])
	var new_spells := []
	var before := c.duplicate()
	before["level"] = int(c["level"]) - 1
	var known := spells_for(before)
	for sid in spells_for(c):
		if not known.has(sid):
			new_spells.append(DB.SPELLS[sid]["name"])
	if not new_spells.is_empty():
		txt += Lang.t(" Ny besværgelse: %s.") % ", ".join(new_spells)
	txt += _maybe_quest(c)
	return txt


func spells_for(c: Dictionary) -> Array:
	var out := []
	var g: Dictionary = DB.GUILDS[c["guild"]]
	if g.has("spells"):
		# You can cast spells from all the guilds you are a member of.
		var levels: Dictionary = c.get("guild_levels", {c["guild"]: c["level"]})
		for sid in DB.SPELL_ORDER:
			for gid in levels:
				if not DB.GUILDS.has(gid):
					continue
				var learn: Dictionary = DB.GUILDS[gid].get("spells", {})
				var lv := int(c["level"]) if gid == c["guild"] else int(levels[gid])
				if learn.has(sid) and int(learn[sid]) <= lv:
					out.append(sid)
					break
		return out
	for sid in DB.SPELL_ORDER:
		var sp: Dictionary = DB.SPELLS[sid]
		if sp["guild"] == c["guild"] and int(sp["level"]) <= int(c["level"]):
			out.append(sid)
	return out


func can_use(c: Dictionary, item_id: String) -> bool:
	return _guild_ok(c, item_id)


## Guilds the character has joined (level above 0), with level.
func _joined_levels(c: Dictionary) -> Dictionary:
	var out := {}
	var lv := _levels_of(c)
	for g in lv:
		if int(lv[g]) > 0:
			out[g] = int(lv[g])
	return out


func _guild_bit_ok(it: Dictionary, g: String) -> bool:
	var gd: Dictionary = DB.GUILDS.get(g, {})
	if it.has("mask") and gd.has("bit"):
		# Deliberate deviation: an empty mask means "all" (the original refuses all).
		return int(it["mask"]) == 0 or (int(it["mask"]) & (1 << int(gd["bit"]))) != 0
	var gl: Array = it.get("guilds", [])
	return gl.is_empty() or gl.has(g)


## The guild half of fn11B6 (GuildData.CanUse): a class-bound item only asks the
## current guild, everything else accepts any joined guild.
func _guild_ok(c: Dictionary, item_id: String) -> bool:
	var it: Dictionary = DB.ITEMS[item_id]
	if not it.has("mask"):
		var g: Array = it["guilds"]
		return g.is_empty() or g.has(c["guild"]) or g.has(role(c))
	if int(it.get("classr", 0)) != 0:
		return _guild_bit_ok(it, String(c["guild"]))
	for g in _joined_levels(c):
		if _guild_bit_ok(it, g):
			return true
	return false


## MeetsUseLevel: class-bound → the current guild's level; otherwise any joined guild
## that may use the item and has reached its use level.
func _use_level_ok(c: Dictionary, item_id: String) -> bool:
	var it: Dictionary = DB.ITEMS[item_id]
	if int(it.get("classr", 0)) != 0 or not it.has("mask"):
		return int(c["level"]) >= item_use_level(item_id, String(c["guild"]))
	var lv := _joined_levels(c)
	for g in lv:
		if _guild_bit_ok(it, g) and int(lv[g]) >= item_use_level(item_id, g):
			return true
	return false


## fn11B6 (Character.EquipProblem): guild, guild level and stats; with slot also the hands.
## Returns "" when the item can be used. own_slot is the slot the item itself is in (it does not count
## toward its own requirements when Display.gear_stats is turned on).
func equip_problem(c: Dictionary, item_id: String, slot: String = "", own_slot: String = "") -> String:
	var it: Dictionary = DB.ITEMS[item_id]
	if slot != "":
		var used := 0
		for s in DB.SLOTS:
			var wid := String(c.get(s, ""))
			if s != slot and wid != "" and DB.ITEMS.has(wid):
				used += int(DB.ITEMS[wid].get("hands", 0))
		if used + int(it.get("hands", 0)) > 2:
			return "No Free Hands!"
	var cr := int(it.get("classr", 0)) != 0
	if not _guild_ok(c, item_id):
		return "Your current guild cannot use this item!" if cr else "Your currently joined guilds cannot use this item!"
	if not _use_level_ok(c, item_id):
		return "Your guild level is too low to use item!" if cr else "All guild levels too low to use item!"
	var req: Dictionary = it.get("req", {})
	for st in req:
		if req_stat(c, st, slot if slot != "" else own_slot) < int(req[st]):
			return "One or more stats are too low!"
	return ""


## The stat an item's requirement is measured against. The original (MODULE6.BAS:645) only uses the natural
## stat; with Display.gear_stats (a deviation, off by default) worn equipment counts,
## except what is in skip_slot.
func req_stat(c: Dictionary, st: String, skip_slot: String = "") -> int:
	if Display.gear_stats:
		return maxi(1, _stat_raw(c, st, skip_slot))
	return int(c.get(st, 0))


## WearRefusal: the item may not push a stat below the race's minimum.
func wear_refusal(c: Dictionary, item_id: String, slot: String) -> String:
	var why := equip_problem(c, item_id, slot)
	if why != "":
		return why
	var it: Dictionary = DB.ITEMS[item_id]
	var mods: Dictionary = it.get("mods", {})
	var lo: Dictionary = race_limits(String(c["race"]))["min"]
	for k in mods:
		var raw := int(mods[k])
		var worth := raw
		if align_opposite(c, item_id):
			worth = -raw
		elif not align_fits(c, item_id):
			worth = int(floorf(raw / 2.0))
		# Without the floor of 1, like the original's M55B5 + M584B; the item in the slot does not count.
		var v := _stat_raw(c, k, slot) + worth
		if v < int(lo.get(k, 3)):
			return "Your stats are too low for the item to properly attach!" if int(it.get("cursed_type", 0)) == 2 \
				else "You are too weak to equip this item!"
	return ""


## Effects.ClearSpellEffects: everything a spell keeps up: levitate, invisibility,
## see invisible, protect and the spells' resistances (the Blackout trap and Extinguish squares).
func clear_spell_effects(c: Dictionary) -> void:
	var ail: Dictionary = c.get("ail", {})
	for k in ail.keys():
		if k in ["levitate", "protect", "invis", "seeinv"] or String(k).begins_with("res"):
			ail.erase(k)


## The pack: 40 slots, of which slot 0 is the hands, so 39 for items, worn equipment included.
const PACK_SLOTS := 39


func pack_used(c: Dictionary) -> int:
	var n: int = c.get("bag", []).size()
	for s in DB.SLOTS:
		if String(c.get(s, "")) != "":
			n += 1
	return n


func pack_full(c: Dictionary) -> bool:
	return pack_used(c) >= PACK_SLOTS


## Can the character use the item: guild, guild level and stats (the original's fn11B6).
func usable_by(c: Dictionary, item_id: String) -> bool:
	return equip_problem(c, item_id) == ""


func item_desc(item_id: String) -> String:
	if not DB.ITEMS.has(item_id):
		return item_id
	var it: Dictionary = DB.ITEMS[item_id]
	var parts := []
	match String(it["type"]):
		"weapon":
			var d: Array = it["dice"]
			parts.append(Lang.t("%dd%d skade") % [d[0], d[1]])
		"armor":
			parts.append(Lang.t("%+d forsvar") % int(it.get("ac", 0)))
		"potion":
			parts.append(Lang.t("helbreder"))
		"mana":
			parts.append(Lang.t("giver mana"))
		"stat":
			parts.append("+1 %s" % Lang.t(DB.STAT_NAMES[it["stat"]]))
		"misc":
			parts.append(Lang.t("kan sælges"))
	if it["type"] == "weapon" and int(it.get("ac", 0)) != 0:
		parts.append(Lang.t("%+d forsvar") % int(it["ac"]))
	if int(it.get("hit", 0)) != 0:
		parts.append(Lang.t("%+d træf") % int(it["hit"]))
	if it.has("mp_bonus"):
		parts.append(Lang.t("+%d mana") % int(it["mp_bonus"]))
	if it.has("kind"):
		parts.push_front(String(it["kind"]))
	return "%s (%s)" % [it["name"], ", ".join(parts)]


func guild_names(item_id: String) -> String:
	var it: Dictionary = DB.ITEMS[item_id]
	if it.has("mask") and DB.GUILDS.has("g_warrior"):
		var mask := int(it["mask"])
		if mask == 0 or mask == 4095:
			return Lang.t("alle")
		var mn := []
		for gid in DB.GUILD_ORDER:
			var gd: Dictionary = DB.GUILDS[gid]
			if gd.has("bit") and mask & (1 << int(gd["bit"])):
				mn.append(gd["name"])
		return ", ".join(mn)
	var g: Array = it["guilds"]
	if g.is_empty():
		return Lang.t("alle")
	var names := []
	for gid in g:
		names.append(DB.GUILDS[gid]["name"])
	return ", ".join(names)


func char_title(c: Dictionary) -> String:
	return Lang.t("%s %s, niv. %d") % [DB.RACES[c["race"]]["name"], DB.GUILDS[c["guild"]]["name"], c["level"]]


func bag_count(item_id: String) -> int:
	return bag.count(item_id)


func alive_members() -> Array:
	var out := []
	for c in party:
		if c["alive"]:
			out.append(c)
	return out


func party_dead() -> bool:
	return alive_members().is_empty()


## Can nobody in the party hit anything? As in the original, a character without a weapon only defends
## (Combat._do_attack). Members in `busy` (party number -> order) cast or use something instead.
func party_unarmed(busy: Dictionary = {}) -> bool:
	if not DB.mordor_loaded:
		return false
	var any := false
	for i in party.size():
		var c: Dictionary = party[i]
		if not c["alive"]:
			continue
		if DB.ITEMS.has(String(c.get("weapon", ""))) or busy.has(i):
			return false
		any = true
	return any


func has_guild_alive(guild: String) -> bool:
	if has_role_alive(guild):
		return true
	for c in alive_members():
		if c["guild"] == guild:
			return true
	return false


# --- Monsters -------------------------------------------------------------

func make_monster(d: Dictionary) -> Dictionary:
	var hp := maxi(1, roll_arr(d["hp"]))
	if d.has("hp_avg"):
		# LoadRecord: Hits ± (Int(Rnd × Hits/2 / 2) + 1), equal chance of up and down.
		var hits := int(d["hp_avg"])
		var sign := int(floorf(rng.randf() * 2.0))
		var swing := int(floorf(rng.randf() * (hits * 0.5) / 2.0)) + 1
		hp = maxi(1, hits - swing if sign == 0 else hits + swing)
	return {
		"name": d["name"], "hp": hp, "max_hp": hp, "atk": d["atk"], "dmg": d["dmg"],
		"ac": d["ac"], "xp": d["xp"], "gold": d["gold"], "color": d["color"],
		"shape": d["shape"], "size": d.get("size", 1.0), "alive": true,
		"mtype": int(d.get("mtype", -1)),
		"pic": int(d.get("pic", 0)),
		"mlevel": int(d.get("mlevel", 1)),
		"matk": int(d.get("matk", int(d["atk"]) * 12 + 5)),
		"goldf": int(d.get("goldf", 1)),
		"drops": d.get("drops", []),
		"droplvl": int(d.get("droplvl", d.get("mlevel", 1))),
		"itemch": int(d.get("itemch", 20)),
		"dex": int(d.get("dex", 10)),
		"boxes": d.get("boxes", [0, 30, 8, 0]),
		"found": int(d.get("found", d.get("mlevel", 1))),
		"aflags": int(d.get("aflags", 0)),
		"msize": int(d.get("msize", 2)),
		"mdef": int(d.get("mdef", maxi(0, int(d["ac"])) * 12)),
		"str": int(d.get("str", 10 + int(d["atk"]) / 2)),
		"glvl": int(d.get("glvl", maxi(1, int(d.get("mlevel", 1)) * 3))),
		"dammod": float(d.get("dammod", 1.0)),
		"resist": d.get("resist", []),
		# The game's own monsters (without Mordor data) get typical Mordor values.
		"chance": d.get("chance", [50, 30, 8]),
		"traps": int(d.get("traps", 31)),
		"lock": int(d.get("lock", 15)),
		"align": int(d.get("align", 2)),
		"grp": 0,
		"mid": int(d.get("mid", -1)),
		"ref": int(d.get("ref", -1)),
		"sub": int(d.get("sub", -1)),
		"pflags": int(d.get("pflags", 0)),
		"con": int(d.get("con", 10)),
		# Spell schools (SpellFlags) and found level: used by ChooseSpell when the monster
		# (or a companion) casts, and by the value in Confinement.
		"sflags": int(d.get("sflags", 0)),
		"found0": int(d.get("found0", d.get("found", d.get("mlevel", 1)))),
		"resraw": d.get("resraw", d.get("resist", [])),
	}


func encounter(at_depth: int) -> Array:
	var tier := clampi(at_depth, 1, DB.MAX_DEPTH)
	if tier > 1 and rng.randf() < 0.3:
		tier -= 1
	var list: Array = DB.MONSTERS[tier]
	var defn: Dictionary = list[rng.randi_range(0, list.size() - 1)]
	return monsters_from_groups(build_groups(defn, tier))


## As in the original the monsters come in groups (at most four). The monster's own data
## says how many groups and how many in each group. The other groups are
## either the same kind or other monsters from the same level.
func build_groups(lead: Dictionary, d: int) -> Array:
	var groups := []
	var ng := rng.randi_range(1, clampi(int(lead.get("group", 1)), 1, 4))
	var list: Array = DB.MONSTERS[clampi(d, 1, DB.MAX_DEPTH)]
	for g in ng:
		var def: Dictionary = lead
		if g > 0 and rng.randf() < 0.5 and not list.is_empty():
			def = list[rng.randi_range(0, list.size() - 1)]
		var n := rng.randi_range(1, clampi(int(def.get("maxn", 3)), 1, 20))
		groups.append([def_id(def), n])
	return groups


func def_id(def: Dictionary) -> String:
	if def.has("mid") and DB.MONSTER_BY_ID.has(int(def["mid"])):
		return str(int(def["mid"]))
	return "n:" + String(def["name"])


func _def_from_id(id: String) -> Dictionary:
	if id.begins_with("r:"):
		var t := monster_table()
		var k := int(id.substr(2))
		return t[k] if k >= 0 and k < t.size() else {}
	if id.begins_with("n:"):
		var nm := id.substr(2)
		for tier in DB.MONSTERS:
			for d in DB.MONSTERS[tier]:
				if String(d["name"]) == nm:
					return d
		return {}
	return DB.MONSTER_BY_ID.get(int(id), {})


func monsters_from_groups(groups: Array) -> Array:
	var out := []
	var gi := 0
	for g in groups:
		var def := _def_from_id(str(g[0]))
		if def.is_empty():
			continue
		for i in int(g[1]):
			var m := make_monster(def)
			m["grp"] = gi
			m["gid"] = str(g[0])
			out.append(m)
		gi += 1
	return out


# --- Monsters in rooms (Mordor maps) ------------------------------------------
## Number of steps before a cleared room can be populated again. Surviving
## monsters you fled from are replaced after twice that (as in the original).
const RESPAWN_TURNS := 350


func room_key(d: int, area_id: int) -> String:
	return "%d:%d" % [d, area_id]


## Return the room's monster groups ([[id, count], ...]), and create/refill the room
## when the time has passed. Lairs always have their fixed monster at the front.
func room_monsters(d: int, area_id: int, lair_mid: int, tier: int = -1, mask: int = -1, stud: bool = false) -> Array:
	if tier < 0:
		tier = d
	var key := room_key(d, area_id)
	var r: Dictionary = rooms.get(key, {})
	if DB.mordor_loaded and mask != -1:
		# RefillDue (DungeonState): an empty room is filled after 1200 + 150 × level seconds (real time);
		# a room with survivors after twice that.
		var now := int(Time.get_unix_time_from_system())
		# sub0A91: the time drops 5 seconds for each emptied room that has not been filled again (at least 120).
		var t := maxf(1200.0 + 5.0 * (d / 2.0) * 60.0 - (header_areas(d) - room_tally_of(d)) * 5.0, 120.0)
		var stamp := int(r.get("stamp", 0))
		var standing := String(r.get("state", "")) == "alive"
		var due := r.is_empty() or stamp == 0 or (not standing and now - stamp > t) or (standing and now - stamp > t * 2.0)
		if due:
			if not r.is_empty() and stamp != 0 and not standing:
				room_tally[str(d)] = room_tally_of(d) + 1
			var gen := generate_groups(d, area_id, mask, lair_mid, stud)
			r = {"state": "alive" if not gen["groups"].is_empty() else "empty", "stamp": now, "time": turn,
				"groups": gen["groups"], "engaged": gen["engaged"], "lair": lair_mid > 0, "lair_mid": lair_mid, "chest_rolled": false}
			rooms[key] = r
		if r["state"] != "alive":
			return []
		return r["groups"]
	if r.has("mons") and not r.has("groups"):
		r["groups"] = []
		for mid in r["mons"]:
			r["groups"].append([str(int(mid)), 1])
		r.erase("mons")
	var age := turn - int(r.get("time", -100000))
	var state := String(r.get("state", ""))
	var refresh := r.is_empty()
	if state == "dead" or state == "empty":
		refresh = age > RESPAWN_TURNS
	elif state == "alive":
		refresh = age > RESPAWN_TURNS * 2
	if refresh:
		var groups := []
		var def: Dictionary = {}
		if lair_mid > 0 and DB.MONSTER_BY_ID.has(lair_mid):
			def = DB.MONSTER_BY_ID[lair_mid]
		elif rng.randf() < 0.4:
			var list: Array = DB.MONSTERS[clampi(tier, 1, DB.MAX_DEPTH)]
			def = list[rng.randi_range(0, list.size() - 1)]
		if not def.is_empty():
			groups = build_groups(def, tier)
		r = {"state": "alive" if not groups.is_empty() else "empty", "time": turn, "groups": groups,
			"lair": lair_mid > 0, "lair_mid": lair_mid, "chest_rolled": false}
		rooms[key] = r
	if r["state"] != "alive":
		return []
	return r["groups"]


## The level's room count from the map's header (M5CF4).
func header_areas(d: int) -> int:
	if d < 1 or d > DB.MAPS.size():
		return 0
	return int(DB.MAPS[d - 1].get("nareas", 0))


## fn0DDC: the level's count; starts at the room count, -1 per won fight, +1 per refilled room.
func room_tally_of(d: int) -> int:
	return int(room_tally.get(str(d), header_areas(d)))


func room_cleared(key: String) -> void:
	if rooms.has(key):
		var d := int(key.get_slice(":", 0))
		room_tally[str(d)] = room_tally_of(d) - 1
		rooms[key]["stamp"] = int(Time.get_unix_time_from_system())
		rooms[key]["state"] = "dead"
		rooms[key]["time"] = turn
		rooms[key]["groups"] = []


## You leave a fight in a room without winning: the survivors stay in the room (the original stores
## the room's monsters with count). The killed and those who left as companions do not come back
## until the room is refilled after the usual time. If none are left, the room counts as cleared.
func room_survivors(key: String, mons: Array) -> void:
	if not rooms.has(key):
		return
	var order: Array = []
	var left := {}
	for m in mons:
		if not m.has("gid"):
			return
		var g := int(m.get("grp", 0))
		if not left.has(g):
			left[g] = [String(m["gid"]), 0]
			order.append(g)
		if m["alive"]:
			left[g][1] = int(left[g][1]) + 1
	var groups: Array = []
	for g in order:
		if int(left[g][1]) > 0:
			groups.append(left[g])
	if groups.is_empty():
		room_cleared(key)
		return
	rooms[key]["groups"] = groups


func monsters_from_ids(ids: Array) -> Array:
	var out := []
	for mid in ids:
		if DB.MONSTER_BY_ID.has(int(mid)):
			out.append(make_monster(DB.MONSTER_BY_ID[int(mid)]))
	return out


func boss_encounter() -> Array:
	var boss: Dictionary = DB.BOSS.duplicate(true)
	boss["name"] = Lang.t(String(boss["name"]))
	if DB.MAX_DEPTH > DB.BASE_MAX_DEPTH:
		boss["hp"] = [36, 8]
		boss["atk"] = 12
		boss["dmg"] = [3, 8, 6]
		boss["ac"] = 9
		boss["xp"] = 6000
		# The original's scale: the lord of the deep is stronger than anything else down there.
		boss["hp_avg"] = 900
		boss["matk"] = 330
		boss["mdef"] = 380
		boss["str"] = 28
		boss["glvl"] = 250
		boss["dammod"] = 1.5
	var out := [make_monster(boss)]
	var list: Array = DB.MONSTERS[DB.MAX_DEPTH]
	var minion: Dictionary = list[mini(1, list.size() - 1)]
	out.push_front(make_monster(minion))
	out.append(make_monster(minion))
	return out


# --- Exploration ---------------------------------------------------------
# The automap is shared by all characters, as in the original ("If one character goes down and
# completely maps level 1, then all of the other characters in the game have access to the same
# Map", SharedMap.cs). It is stored in the world ("wmap"). Older saves had one map per character;
# they are merged into the shared map the first time they are seen.

## The map from before maps became personal (the world's old "explored").
var legacy_explored: Dictionary = {}
## The shared map: level -> squares.
var world_map: Dictionary = {}


static func _merge_map(dst: Dictionary, ex: Dictionary) -> void:
	for lv in ex:
		var src = ex[lv]
		if typeof(src) != TYPE_DICTIONARY:
			continue
		if not dst.has(lv):
			dst[lv] = {}
		var to: Dictionary = dst[lv]
		for k in src:
			var v = src[k]
			if not to.has(k):
				to[k] = v
			elif typeof(v) == TYPE_BOOL or typeof(to[k]) == TYPE_BOOL:
				# true = fully known square; number = fog square with known walls.
				if (typeof(v) == TYPE_BOOL and v) or (typeof(to[k]) == TYPE_BOOL and to[k]):
					to[k] = true
			else:
				to[k] = int(to[k]) | int(v)


## A character's old, personal map is merged into the shared one and removed from the character.
func _absorb_map(c: Dictionary) -> bool:
	if not c.has("explored"):
		return false
	if typeof(c["explored"]) == TYPE_DICTIONARY and not is_same(c["explored"], world_map):
		_merge_map(world_map, c["explored"])
	c.erase("explored")
	return true


func share_maps() -> void:
	for c in party:
		_absorb_map(c)
	explored = world_map


func _split_map(_c: Dictionary) -> void:
	pass


# --- The Seer's marker and own notes on the map ----------------------------------------------
## The Seer's place (level, x, y in the map's own coordinates) or []; shown on the automap until
## the party goes there, or the player right-clicks it.
var seer_mark: Array = []
## The player's own notes: level -> {"x,y": text}.
var map_notes: Dictionary = {}


func set_seer_mark(d: int, p: Vector2i) -> void:
	seer_mark = [d, p.x, p.y]


func seer_mark_on(d: int) -> Vector2i:
	if seer_mark.size() == 3 and int(seer_mark[0]) == d:
		return Vector2i(int(seer_mark[1]), int(seer_mark[2]))
	return Vector2i(-1, -1)


func clear_seer_mark() -> void:
	seer_mark = []


## The Seer's coordinates as they appear in the text (x from 1, y counted north from 1), to the map's square.
func seer_cell(d: int, sx: int, sy: int) -> Vector2i:
	if d >= 1 and d <= DB.MAPS.size():
		return Vector2i(sx - 1, int(DB.MAPS[d - 1]["h"]) - sy)
	return Vector2i(sx - 1, sy - 1)


func map_note(d: int, p: Vector2i) -> String:
	var lv = map_notes.get(str(d), {})
	return String(lv.get("%d,%d" % [p.x, p.y], "")) if typeof(lv) == TYPE_DICTIONARY else ""


func set_map_note(d: int, p: Vector2i, text: String) -> void:
	var key := str(d)
	if typeof(map_notes.get(key)) != TYPE_DICTIONARY:
		map_notes[key] = {}
	var t := text.strip_edges()
	if t == "":
		(map_notes[key] as Dictionary).erase("%d,%d" % [p.x, p.y])
	else:
		map_notes[key]["%d,%d" % [p.x, p.y]] = t.left(80)


func explored_for(d: int) -> Dictionary:
	var key := str(d)
	if not explored.has(key):
		explored[key] = {}
	return explored[key]


## Found secret doors are remembered on the map (both sides of the door).
func find_secret(d: int, p: Vector2i, dir: int) -> void:
	var ex := explored_for(d)
	var q: Vector2i = p + DIRS[dir]
	ex["s%d,%d,%d" % [p.x, p.y, dir]] = true
	ex["s%d,%d,%d" % [q.x, q.y, (dir + 2) % 4]] = true


func knows_secret(d: int, p: Vector2i, dir: int) -> bool:
	return explored_for(d).has("s%d,%d,%d" % [p.x, p.y, dir])


func mark_explored(d: int, p: Vector2i) -> void:
	# While you are lost, the automap does not draw (MapRecord.MayWrite).
	if is_lost(lost_leader(), true):
		return
	explored_for(d)["%d,%d" % [p.x, p.y]] = true


## Fog squares: you only know the walls you have walked into (or discovered).
## The value is a bitmask of known sides (0=N, 1=E, 2=S, 3=W).
func mark_fog(d: int, p: Vector2i) -> void:
	if is_lost(lost_leader(), true):
		return
	var ex := explored_for(d)
	var k := "%d,%d" % [p.x, p.y]
	if not ex.has(k):
		ex[k] = 0


func learn_edge(d: int, p: Vector2i, dir: int) -> void:
	if is_lost(lost_leader(), true):
		return
	var ex := explored_for(d)
	var k := "%d,%d" % [p.x, p.y]
	var v = ex.get(k, 0)
	if typeof(v) == TYPE_BOOL:
		return
	ex[k] = int(v) | (1 << dir)


# Perception (the manual's "F - Perception Ability"): used to discover squares.
const PERCEPTION := {"g_nomad": 5.0, "g_warrior": 2.0, "g_paladin": 3.0, "g_ninja": 6.0,
	"g_villain": 4.0, "g_seeker": 9.0, "g_thief": 3.0, "g_scavenger": 3.0, "g_mage": 3.0,
	"g_sorcerer": 2.0, "g_wizard": 2.0, "g_healer": 2.0}


## Perception (fn122A, skill 5): (rating + Log(level)/Log(1.25)) × rating × 0.3 + Wis,
## minus 2 per dungeon level, 5-90 %.
func perception_chance(c: Dictionary) -> int:
	var best := 0.0
	var lv := _levels_of(c)
	for g in lv:
		var ab: Array = DB.GUILDS.get(g, {}).get("abil", [])
		var m := float(ab[5]) if ab.size() > 5 else float(PERCEPTION.get(g, 2.0))
		var l := maxf(1.0, float(lv[g]))
		var r := (m + log(l) / log(1.25)) * (m * 0.3) + stat(c, "wis")
		best = maxf(best, clampf(r - depth * 2, 5.0, 90.0))
	return int(best)


## What the automap itself writes down when you step onto a square (MapRecord.Features).
## Teleporter, rotator, anti-magic, rock, stud, extinguish and face squares only go on
## the map when perception has worked them out.
const MAP_FEATURES := Levels.PIT | Levels.STAIRS_UP | Levels.STAIRS_DOWN | Levels.WATER \
	| Levels.QUICKSAND | Levels.FOG | Levels.CHUTE
## gv194E (MODULE1.BAS:553-575) in bit order.
const SQUARE_NAMES := ["Right Wall", "Upper Wall", "Right Door", "Upper Door", "Right SDoor", "Upper SDoor",
	"Face North", "Face East", "Face South", "Face West", "Extinguish", "Pit",
	"Stairs Up", "Stairs Down", "Teleporter", "Water", "Quicksand", "Rotator",
	"Anti-Magic", "Rock", "Fog", "Chute", "Stud"]


func noted_features(d: int, p: Vector2i) -> int:
	return int(explored_for(d).get("f%d,%d" % [p.x, p.y], 0))


func note_feature(d: int, p: Vector2i, mask: int) -> void:
	if is_lost(lost_leader(), true):
		return
	var ex := explored_for(d)
	var k := "f%d,%d" % [p.x, p.y]
	ex[k] = int(ex.get(k, 0)) | mask


## mdrmazPerceiveSquare (Perception.PerceiveSquare): bit is the bit number (0-22) for the square you
## stands on. Returns the line or "". If it is worked out, it goes on the automap.
func perceive_square(bit: int) -> String:
	var c := best_perceiver()
	if c.is_empty():
		return ""
	var best := float(perception_chance(c))
	var tele := bit == 14
	if not tele and rng.randi_range(1, 100) > best:
		return ""
	if not tele and noted_features(depth, pos) & (1 << bit):
		return ""
	var got := tele or rng.randi_range(1, 100) <= best / 2.0
	var lost := is_lost(lost_leader(), true)
	var map_it := got and not lost
	if map_it:
		note_feature(depth, pos, 1 << bit)
	var named := bit
	if not got:
		while true:
			var b := rng.randi_range(0, 22)
			if b <= 5 or b in [11, 12, 13, 15, 16, 19, 20, 21, 14] or b == bit:
				continue
			named = b
			break
	var group := party.size() > 1
	var who := String(c["name"])
	if tele:
		return "The party just hit a teleporter!" if group else "You just hit a teleporter!"
	if best <= 35:
		return ("\"%s\" senses something different here..." % who) if group else "You sense something different here..."
	var cert := "completely"
	if not map_it:
		cert = "kind of" if best <= 39 else "fairly" if best <= 49 else "strongly" if best <= 59 \
			else "almost very" if best <= 69 else "very" if best <= 85 else "almost absolutely" if best <= 95 else "absolutely"
	var nm: String = SQUARE_NAMES[named]
	if group:
		return "\"%s\" is %s certain the party is standing on a %s square." % [who, cert, nm]
	return "You are %s certain you're standing on a %s square." % [cert, nm]


func best_perceiver() -> Dictionary:
	var best: Dictionary = {}
	for c in alive_members():
		if best.is_empty() or perception_chance(c) > perception_chance(best):
			best = c
	return best


func chest_opened(d: int, p: Vector2i) -> bool:
	var key := str(d)
	if not opened_chests.has(key):
		return false
	return opened_chests[key].has("%d,%d" % [p.x, p.y])


func open_chest(d: int, p: Vector2i) -> void:
	var key := str(d)
	if not opened_chests.has(key):
		opened_chests[key] = {}
	opened_chests[key]["%d,%d" % [p.x, p.y]] = true


func level_seed(d: int) -> int:
	return base_seed + d * 7919


# --- Save and load -------------------------------------------------------

func has_save() -> bool:
	return not roster.is_empty()


## Read a saved file. If it is gone or broken (for example if the game crashed in the middle of a save),
## the backup from the save before (.bak) is used.
func _read_json(path: String) -> Dictionary:
	var d := _parse_json_file(path)
	if d.is_empty() and FileAccess.file_exists(path + ".bak"):
		d = _parse_json_file(path + ".bak")
		if not d.is_empty():
			push_warning("%s kunne ikke læses; bruger backuppen %s.bak" % [path, path])
	return d


static func _parse_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if typeof(d) == TYPE_DICTIONARY else {}


## Save safely: first write a temporary file and check it, then move the old one to .bak and the new one
## into place. If the game crashes on the way, either the old one or the backup is whole.
func _write_json(path: String, data: Dictionary) -> void:
	var text := JSON.stringify(data)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Kunne ikke gemme %s (fejl %d)" % [path, FileAccess.get_open_error()])
		return
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		push_error("Gemningen af %s blev ikke skrevet helt; den gamle beholdes." % path)
		DirAccess.remove_absolute(tmp)
		return
	var g_path := ProjectSettings.globalize_path(path)
	var g_tmp := ProjectSettings.globalize_path(tmp)
	var g_bak := g_path + ".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(g_bak):
			DirAccess.remove_absolute(g_bak)
		DirAccess.rename_absolute(g_path, g_bak)
	if DirAccess.rename_absolute(g_tmp, g_path) != OK:
		# Could not move: put the old one back and write directly.
		if not FileAccess.file_exists(path) and FileAccess.file_exists(g_bak):
			DirAccess.copy_absolute(g_bak, g_path)
		var w := FileAccess.open(path, FileAccess.WRITE)
		if w != null:
			w.store_string(text)
			w.close()
		DirAccess.remove_absolute(g_tmp)


## Get a loaded character ready (old saves lack some fields).
func normalize_char(c: Dictionary) -> Dictionary:
	# Before, a character only had one quest for all guilds. A quest without a guild belongs to the
	# guild that had the highest level (that is where it was given); if that is not the
	# active guild, it is moved there.
	# Before, all guilds shared the same experience. It belongs to the guild with the highest level; the
	# other guilds get the experience from the start of their level.
	if not c.has("guild_xp") and c.has("guild_levels") and int(c["guild_levels"].size()) > 1:
		var gl1: Dictionary = c["guild_levels"]
		var top := String(c["guild"])
		for g in gl1:
			if int(gl1[g]) > int(gl1.get(top, c.get("level", 1))):
				top = String(g)
		var gx0 := {}
		var cur_g := String(c["guild"])
		for g in gl1:
			if String(g) == cur_g:
				continue
			gx0[g] = int(c["xp"]) if String(g) == top else _xp_start(c, String(g), int(gl1[g]))
		if top != cur_g:
			c["xp"] = _xp_start(c, cur_g, int(c["level"]))
		c["guild_xp"] = gx0
	var oq: Dictionary = c.get("quest", {})
	if not oq.is_empty() and not oq.has("guild") and c.has("guild_levels"):
		var best := String(c["guild"])
		var gl0: Dictionary = c["guild_levels"]
		for g in gl0:
			if int(gl0[g]) > int(gl0.get(best, c.get("level", 1))):
				best = String(g)
		oq["guild"] = best
		if best != String(c["guild"]):
			var qs0: Dictionary = c.get("quests", {})
			qs0[best] = oq
			c["quests"] = qs0
			c["quest"] = {}
	for k in INT_KEYS:
		if c.has(k):
			c[k] = int(c[k])
	for slot in DB.SLOTS:
		if not c.has(slot) or not DB.ITEMS.has(String(c[slot])):
			c[slot] = ""
	# Older characters had all small equipment in one slot; move it to the right one.
	var old := String(c.get("extra", ""))
	if old != "":
		var target := item_slot(old)
		if target != "extra" and String(c.get(target, "")) == "":
			c[target] = old
			c["extra"] = ""
			if typeof(c.get("cursed")) == TYPE_DICTIONARY and c["cursed"].has("extra"):
				c["cursed"].erase("extra")
				c["cursed"][target] = true
	var defaults := {"cha": 10, "align": "neutral", "gender": "m", "age": 18, "cursed": {}, "ail": {},
		"gold": 0, "bag": [], "bank_gold": 0, "bank_items": [], "companions": [], "pw": "",
		"loc": [0, 1, 1, 1]}
	for k in defaults:
		if not c.has(k):
			c[k] = defaults[k]
	c["weeks"] = int(c.get("weeks", 0))
	c["age"] = int(c["age"])
	c["gold"] = int(c["gold"])
	c["bank_gold"] = int(c["bank_gold"])
	for key in ["bag", "bank_items"]:
		var clean := []
		for it in c[key]:
			if DB.ITEMS.has(String(it)):
				clean.append(String(it))
		c[key] = clean
	var loc: Array = c["loc"]
	for i in loc.size():
		loc[i] = int(loc[i])
	for m in c["companions"]:
		for k in ["hp", "max_hp", "atk", "ac", "xp", "mtype", "pic"]:
			if m.has(k):
				m[k] = int(m[k])
	var gl: Dictionary = c.get("guild_levels", {})
	var fixed := {}
	for g in gl:
		fixed[g] = int(gl[g])
	if not DB.GUILDS.has(String(c.get("guild", ""))):
		c["guild"] = "warrior"
	if fixed.is_empty():
		fixed[c["guild"]] = c["level"]
	c["guild_levels"] = fixed
	if not DB.RACES.has(String(c.get("race", ""))):
		c["race"] = "human"
	refresh_names(c)
	return c


## Names stored in a character (quest, companions) follow the current language's data.
func refresh_names(c: Dictionary) -> void:
	var q: Dictionary = c.get("quest", {})
	if not q.is_empty() and q.has("id"):
		if String(q.get("type", "")) == "item":
			if DB.ITEMS.has(String(q["id"])):
				q["name"] = String(DB.ITEMS[String(q["id"])]["name"])
		else:
			var d := _def_from_id(String(q["id"]))
			if not d.is_empty():
				q["name"] = String(d["name"])
	for m in c.get("companions", []):
		if typeof(m) == TYPE_DICTIONARY and m.has("mid") and DB.MONSTER_BY_ID.has(int(m["mid"])):
			var d2: Dictionary = DB.MONSTER_BY_ID[int(m["mid"])]
			m["name"] = String(d2["name"])
			if d2.has("name_en"):
				m["name_en"] = String(d2["name_en"])


## A monster name in the plural: Danish names have their own plural, English ones get an "s".
## The Danish plural of the monster classes (an unidentified group is shown as its class).
const MONSTER_GROUP_PLURALS_DA := {"Humanoid": "Humanoider", "Slim": "Slim", "Dæmon": "Dæmoner",
	"Djævel": "Djævle", "Elementar": "Elementarer", "Krybdyr": "Krybdyr", "Drage": "Drager", "Dyr": "Dyr",
	"Insekt": "Insekter", "Udød": "Udøde", "Vandvæsen": "Vandvæsner", "Kæmpe": "Kæmper",
	"Fabeldyr": "Fabeldyr", "Lykantrop": "Lykantroper", "Indigini": "Indigini"}


func monster_plural(nm: String) -> String:
	if Lang.lang() == "da":
		if nm in ["Unseen Monster", "Uset monster"]:
			return "Usete monstre"
		if MONSTER_GROUP_PLURALS_DA.has(nm) and not DaNames.PLURALS.has(nm):
			return MONSTER_GROUP_PLURALS_DA[nm]
		if DaNames.PLURALS.has(nm) or DaNames.MONSTERS.values().has(nm):
			return DaNames.plural(nm)
	return nm if nm.ends_with("s") else nm + "s"


## After a change of language: rename what the loaded characters carry.
func refresh_all_names() -> void:
	for nm in roster:
		refresh_names(roster[nm])


func load_roster() -> void:
	roster = {}
	parked = {}
	_world_kind = ""
	var d := _read_json(ROSTER_PATH)
	if d.is_empty() and FileAccess.file_exists(SAVE_PATH):
		_migrate_old_save()
		return
	for nm in d.get("chars", {}):
		var c: Dictionary = d["chars"][nm]
		# Without Mordor data, normalize_char would remove everything it cannot look up (equipment, bag,
		# bank box, guild and race), and the next save would make the loss permanent. Park it instead.
		if needs_mordor(c):
			parked[nm] = c
		else:
			roster[nm] = normalize_char(c)


func save_roster() -> void:
	var all := {}
	for nm in parked:
		all[nm] = parked[nm]
	for nm in roster:
		all[nm] = roster[nm]
	_write_json(ROSTER_PATH, {"chars": all})


## Mordor's items are called "m<number>" (variants "m12@g"); the game's own have names like "mace".
func is_mordor_id(id: String) -> bool:
	return id.length() >= 2 and id[0] == "m" and id.substr(1, 1).is_valid_int()


## Was the character made with Mordor data that is not loaded right now?
func needs_mordor(c: Dictionary) -> bool:
	return not DB.mordor_loaded and uses_mordor(c)


## Does the character use Mordor data: a Mordor guild, a Mordor race or an item from Mordor?
func uses_mordor(c: Dictionary) -> bool:
	if String(c.get("guild", "")).begins_with("g_") or String(c.get("race", "")).begins_with("r_"):
		return true
	var gl = c.get("guild_levels", {})
	if typeof(gl) == TYPE_DICTIONARY:
		for g in gl:
			if String(g).begins_with("g_"):
				return true
	for slot in DB.SLOTS:
		if is_mordor_id(String(c.get(slot, ""))):
			return true
	for key in ["bag", "bank_items"]:
		var lst = c.get(key, [])
		if typeof(lst) == TYPE_ARRAY:
			for it in lst:
				if is_mordor_id(String(it)):
					return true
	return false


## The old party save turns into characters (without a password), so nothing is lost.
func _migrate_old_save() -> void:
	var d := _read_json(SAVE_PATH)
	var members: Array = d.get("party", [])
	if members.is_empty():
		return
	var g := int(d.get("gold", 0))
	for i in members.size():
		var c: Dictionary = members[i]
		c["gold"] = g / members.size()
		c["bag"] = d.get("bag", []) if i == 0 else []
		c["bank_gold"] = int(d.get("bank_gold", 0)) if i == 0 else 0
		c["bank_items"] = d.get("bank_items", []) if i == 0 else []
		c["companions"] = d.get("companions", []) if i == 0 else []
		var p: Array = d.get("pos", [1, 1])
		c["loc"] = [int(d.get("depth", 0)), int(p[0]), int(p[1]), int(d.get("facing", 1))]
		roster[String(c["name"])] = normalize_char(c)
	_load_world_dict(d)
	save_roster()
	save_world()


## "" = not checked yet, otherwise "mordor" or "base": which data the main world belongs to.
var _world_kind := ""


## The world (maps, chests, the store's shelves, tavern etc.) belongs to the data it was created
## with. With Mordor data the main file is always used. With the game's own data the main file is only used
## if it is not a Mordor world; otherwise the own data gets its own file, so the Mordor world
## stays untouched until the data is loaded again.
func world_path() -> String:
	if DB.mordor_loaded:
		return WORLD_PATH
	if _world_kind == "":
		_world_kind = "mordor" if _is_mordor_world(_read_json(WORLD_PATH)) else "base"
	return WORLD_BASE_PATH if _world_kind == "mordor" else WORLD_PATH


func _is_mordor_world(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	if d.has("mordor"):
		return bool(d["mordor"])
	# Older saves without a mark: parked characters or Mordor ids in the world decide it.
	if not parked.is_empty():
		return true
	for key in ["stock", "known"]:
		var part = d.get(key, {})
		if typeof(part) == TYPE_DICTIONARY:
			for k in part:
				if is_mordor_id(String(k)):
					return true
	var gm = d.get("gmasters", {})
	if typeof(gm) == TYPE_DICTIONARY:
		for k in gm:
			if String(k).begins_with("g_"):
				return true
	return false


func load_world() -> void:
	var d := _read_json(world_path())
	if d.is_empty():
		new_world()
		return
	_load_world_dict(d)


func _load_world_dict(d: Dictionary) -> void:
	base_seed = int(d.get("seed", 0))
	legacy_explored = d.get("explored", {})
	if d.has("wmap") and typeof(d["wmap"]) == TYPE_DICTIONARY:
		world_map = d["wmap"]
	else:
		world_map = legacy_explored.duplicate(true)
	explored = world_map
	seer_mark = []
	var sm = d.get("seer", [])
	if typeof(sm) == TYPE_ARRAY and sm.size() == 3:
		seer_mark = [int(sm[0]), int(sm[1]), int(sm[2])]
	map_notes = d.get("notes", {}) if typeof(d.get("notes", {})) == TYPE_DICTIONARY else {}
	opened_chests = d.get("chests", {})
	chests = d.get("dchests", {})
	for k in chests:
		var ch: Dictionary = chests[k]
		for key in ["kind", "trap", "guess", "time", "gold", "level", "traps", "depth"]:
			if ch.has(key):
				ch[key] = int(ch[key])
	boss_dead = bool(d.get("boss_dead", false))
	turn = int(d.get("turn", 0))
	day = int(d.get("day", 1))
	known_items = d.get("known", {})
	library = d.get("lib", {})
	store_stock = d.get("stock", {})
	# Older saved games could have guild crests on the shelf (the price 0 was read as 1): remove them.
	for k in store_stock.keys():
		if is_guild_item(String(k)):
			store_stock.erase(k)
	pens = d.get("pens", {})
	tavern = d.get("tavern", {})
	for b in tavern.get("bounties", []):
		for key in ["id", "ref", "level", "day", "gold"]:
			if b.has(key):
				b[key] = int(b[key])
	for n in tavern.get("news", []):
		n["day"] = int(n.get("day", 1))
	guild_logs = d.get("glogs", {})
	guildmasters = d.get("gmasters", {})
	for k in guildmasters:
		guildmasters[k]["level"] = int(guildmasters[k].get("level", 0))
	for k in pens:
		pens[k] = int(pens[k])
	for k in store_stock:
		for a in store_stock[k]:
			store_stock[k][a] = int(store_stock[k][a])
	rooms = d.get("rooms", {})
	room_tally = d.get("rtally", {})
	for k in rooms:
		var r: Dictionary = rooms[k]
		r["time"] = int(r.get("time", 0))


func save_world() -> void:
	var absorbed := false
	for nm in roster:
		if _absorb_map(roster[nm]):
			absorbed = true
	if absorbed:
		save_roster()
	explored = world_map
	_write_json(world_path(), {"mordor": DB.mordor_loaded, "seed": base_seed, "wmap": world_map, "chests": opened_chests,
		"dchests": chests, "boss_dead": boss_dead, "turn": turn, "day": day, "known": known_items, "lib": library, "stock": store_stock, "pens": pens, "glogs": guild_logs, "gmasters": guildmasters, "tavern": tavern,
		"rooms": rooms, "rtally": room_tally, "seer": seer_mark, "notes": map_notes})


## Save everyone in the party (also the dead the party carries) and the world.
func save_game() -> void:
	for c in party:
		c["loc"] = [depth, pos.x, pos.y, facing]
		roster[String(c["name"])] = c
		# Bodies the character carries come along (in town they end up in the morgue).
		var carry := String(c.get("carrying", ""))
		if carry != "" and roster.has(carry):
			roster[carry]["loc"] = [depth, pos.x, pos.y, facing]
	save_roster()
	save_world()


func pw_hash(pw: String) -> String:
	return "" if pw == "" else pw.sha256_text()


func check_pw(c: Dictionary, pw: String) -> bool:
	return String(c.get("pw", "")) == "" or String(c["pw"]) == pw_hash(pw)


func add_character(c: Dictionary, pw: String) -> String:
	var nm := String(c["name"]).strip_edges()
	if nm == "":
		return Lang.t("Karakteren skal have et navn.")
	if roster.has(nm) or parked.has(nm):
		return Lang.t("Der findes allerede en karakter med det navn.")
	c["pw"] = pw_hash(pw)
	roster[nm] = c
	save_roster()
	return ""


func delete_character(nm: String) -> void:
	roster.erase(nm)
	save_roster()
	if FileAccess.file_exists(world_path()):
		load_world()
		vacate_mastership(nm)
		save_world()


## Where is the character? Used in the character list.
func where_text(c: Dictionary) -> String:
	var loc: Array = c["loc"]
	if not c["alive"]:
		if int(loc[0]) > 0:
			return Lang.t("Død – tabt på niveau %d") % int(loc[0])
		return Lang.t("Død – i lighuset")
	if int(loc[0]) > 0:
		return Lang.t("I dybet, niveau %d") % int(loc[0])
	return Lang.t("I byen")


## Start a session with one character. If it is in the dungeon, you continue there.
func start_session(nm: String) -> void:
	load_world()
	var c: Dictionary = roster[nm]
	party = [c]
	active = 0
	var loc: Array = c["loc"]
	depth = int(loc[0]) if c["alive"] else 0
	pos = Vector2i(int(loc[1]), int(loc[2]))
	facing = int(loc[3])
	# As in the original the party comes back when the leader is run, if the others
	# are still alive and standing in the same place.
	if c["alive"]:
		for other in c.get("party_names", []):
			var o: Dictionary = roster.get(String(other), {})
			if o.is_empty() or not o["alive"] or in_party(String(other)) or party.size() >= MAX_PARTY:
				continue
			var ol: Array = o["loc"]
			if int(ol[0]) == depth and int(ol[1]) == pos.x and int(ol[2]) == pos.y:
				party.append(o)
	share_maps()


## Move the character `nm` to `onto`'s place in the party (drag in Party Information).
## The selected character stays selected. The front one is the party's leader.
func move_member(nm: String, onto: String) -> bool:
	var from := -1
	var to := -1
	for k in party.size():
		if String(party[k]["name"]) == nm:
			from = k
		if String(party[k]["name"]) == onto:
			to = k
	if from < 0 or to < 0 or from == to:
		return false
	var cur := active_char()
	var c: Dictionary = party[from]
	party.remove_at(from)
	party.insert(to, c)
	active = maxi(0, party.find(cur))
	save_game()
	return true


func end_session() -> void:
	if not party.is_empty():
		var names := []
		for i in range(1, party.size()):
			names.append(String(party[i]["name"]))
		party[0]["party_names"] = names
	save_game()
	for c in party:
		_split_map(c)
	party = []
	explored = world_map
	active = 0


func in_party(nm: String) -> bool:
	for c in party:
		if String(c["name"]) == nm:
			return true
	return false


## Characters who can join the party in town.
func joinable() -> Array:
	var out := []
	for nm in roster:
		var c: Dictionary = roster[nm]
		if not in_party(nm) and c["alive"] and int(c["loc"][0]) == 0:
			out.append(nm)
	return out


func join(nm: String, pw: String) -> String:
	if party.size() >= MAX_PARTY:
		return Lang.t("Gruppen er fuld.")
	var c: Dictionary = roster.get(nm, {})
	if c.is_empty():
		return Lang.t("Ukendt karakter.")
	if not check_pw(c, pw):
		return Lang.t("Forkert adgangskode!")
	var al := String(c["align"])
	for m in party:
		var ma := String(m["align"])
		if (al == "good" and ma == "evil") or (al == "evil" and ma == "good"):
			return Lang.t("Gode og onde karakterer kan ikke være i samme gruppe.")
	party.append(c)
	share_maps()
	save_game()
	return Lang.t("%s slutter sig til gruppen.") % nm


## Ask to Join in the dungeon (fn1521, FRMINTER.BAS:352-387): everyone outside the party on the same level
## and in the same area, the dead too.
func joinable_here(L: Dictionary) -> Array:
	var out := []
	var a := Levels.area(L, pos)
	for nm in roster:
		var c: Dictionary = roster[nm]
		var loc: Array = c["loc"]
		if in_party(nm) or is_carried(nm) or int(loc[0]) != depth:
			continue
		if Levels.area(L, Vector2i(int(loc[1]), int(loc[2]))) == a:
			out.append(nm)
	return out


## The refusal before a dead one can come along (MAINMOD2.BAS:3478-3499), or "".
func join_dead_refusal(nm: String) -> String:
	var c: Dictionary = roster.get(nm, {})
	if c.is_empty() or c["alive"]:
		return ""
	if pending_raise(c).is_empty():
		return "\"%s\" is Dead!  Cast a Resurrect spell on the character to have them re-join!" % nm
	return ""


## The new one steps onto the party's square.
func join_here(nm: String, pw: String) -> String:
	if not party.is_empty() and not party[0]["alive"]:
		return ""
	if party.size() >= MAX_PARTY:
		return "Your party is too full!"
	var c: Dictionary = roster.get(nm, {})
	if c.is_empty():
		return ""
	if not check_pw(c, pw):
		return "Incorrect Password!"
	var al := String(c["align"])
	for m in party:
		var ma := String(m["align"])
		if (al == "good" and ma == "evil") or (al == "evil" and ma == "good"):
			return "\"%s\" is oppositely aligned to one or more members of the party!" % nm
	if not c["alive"]:
		return join_dead_refusal(nm)
	c["loc"] = [depth, pos.x, pos.y, facing]
	party.append(c)
	share_maps()
	save_game()
	return ""


func leave(i: int) -> void:
	if i < 0 or i >= party.size():
		return
	var c: Dictionary = party[i]
	c["loc"] = [depth, pos.x, pos.y, facing]
	roster[String(c["name"])] = c
	party.remove_at(i)
	_split_map(c)
	active = clampi(active, 0, maxi(0, party.size() - 1))
	save_game()


## Dead characters lying on a square in the dungeon (and that nobody is carrying).
func bodies_at(d: int, p: Vector2i) -> Array:
	var out := []
	for nm in roster:
		var c: Dictionary = roster[nm]
		var loc: Array = c["loc"]
		if not c["alive"] and not in_party(nm) and not is_carried(nm) and int(loc[0]) == d \
				and int(loc[1]) == p.x and int(loc[2]) == p.y:
			out.append(nm)
	return out


func is_carried(nm: String) -> bool:
	for c in party:
		if String(c.get("carrying", "")) == nm:
			return true
	return false


## As in the original each character carries at most one body. The active one takes it, otherwise
## the first with free hands.
func pick_up(nm: String) -> String:
	var order := [active_char()]
	for c in party:
		order.append(c)
	for c in order:
		if c is Dictionary and c.has("name") and c["alive"] and String(c.get("carrying", "")) == "" \
				and carried_companion(c).is_empty():
			c["carrying"] = nm
			save_game()
			return Lang.t("%s bærer nu %s.") % [c["name"], nm]
	return Lang.t("Ingen i gruppen har hænderne fri.")


func drop_body() -> String:
	var c := active_char()
	var order := [c] + party
	for x in order:
		var carry := String(x.get("carrying", ""))
		if carry != "":
			x["carrying"] = ""
			if roster.has(carry):
				roster[carry]["loc"] = [depth, pos.x, pos.y, facing]
			save_game()
			return Lang.t("%s lægger %s fra sig.") % [x["name"], carry]
	# A carried, fallen companion can also be put down; then it is gone.
	for x in order:
		var cc := carried_companion(x)
		if not cc.is_empty():
			x["companions"].erase(cc)
			save_game()
			return "%s is no longer carrying %s." % [x["name"], comp_name(cc)]
	return Lang.t("I bærer ikke på nogen.")


func carried_bodies() -> Array:
	var out := []
	for c in party:
		var carry := String(c.get("carrying", ""))
		if carry != "" and roster.has(carry) and not roster[carry]["alive"]:
			out.append(carry)
	return out


## Dead party members leave the party; the body stays here (the manual:
## "they automatically are unloaded and treated like any other dead character").
func drop_dead() -> Array:
	var names := []
	if alive_members().is_empty():
		return names
	for i in range(party.size() - 1, -1, -1):
		var c: Dictionary = party[i]
		if c["alive"]:
			continue
		c["deaths"] = int(c.get("deaths", 0)) + 1
		c["loc"] = [depth, pos.x, pos.y, facing]
		var carry := String(c.get("carrying", ""))
		c["carrying"] = ""
		if carry != "" and roster.has(carry):
			roster[carry]["loc"] = [depth, pos.x, pos.y, facing]
		# sub0930: the dead one loses their companions and what they carried.
		c["companions"] = []
		roster[String(c["name"])] = c
		party.remove_at(i)
		_split_map(c)
		names.append(String(c["name"]))
	active = clampi(active, 0, maxi(0, party.size() - 1))
	if not names.is_empty():
		save_game()
	return names


## Raise a body the party carries (Raise Dead / Resurrect).
func raise_body(nm: String, tier: int) -> String:
	var b: Dictionary = roster.get(nm, {})
	if b.is_empty() or b["alive"]:
		return ""
	var kind: String = ["dead", "dead", "flesh", "resurrect"][clampi(tier, 1, 3)]
	var why := raise_refusal(b, kind)
	if why != "":
		return why
	var txt := resolve_raise(b, kind, raise_chance(b, tier))
	if not b["alive"]:
		save_game()
		return txt
	for c in party:
		if String(c.get("carrying", "")) == nm:
			c["carrying"] = ""
	if party.size() < MAX_PARTY:
		party.append(b)
		share_maps()
		save_game()
		return txt + " " + Lang.t("%s slutter sig til gruppen!") % nm
	b["loc"] = [depth, pos.x, pos.y, facing]
	save_game()
	return txt


## The teleporter trap: the opener vanishes from the party to a random place.
func strand(c: Dictionary, p: Vector2i) -> void:
	var i := party.find(c)
	c["loc"] = [depth, p.x, p.y, facing]
	roster[String(c["name"])] = c
	if i >= 0:
		party.remove_at(i)
		_split_map(c)
	active = clampi(active, 0, maxi(0, party.size() - 1))
	save_game()


## The whole party is dead: the bodies stay where they fell. No save to go back to.
func party_wiped() -> Array:
	var names := []
	for c in party:
		c["deaths"] = int(c.get("deaths", 0)) + 1
		c["alive"] = false
		c["hp"] = 0
		names.append(String(c["name"]))
	save_game()
	for c in party:
		c["carrying"] = ""
		_split_map(c)
	party = []
	explored = world_map
	active = 0
	return names


## "Wait for Rescue": a few days pass, then the body is found and brought to the morgue.
func wait_for_rescue(nm: String) -> int:
	load_world()
	var c: Dictionary = roster[nm]
	# Rescue.DaysUntilFound (FRMDUNM.BAS via OpenDejenol): a daily chance of (16 − level)
	# out of 10,000 at first and 1,000 later; at the top on level 1 much faster.
	var lv := maxi(1, int(c["loc"][0]))
	var area := 99
	var easy := false
	if lv <= DB.MAPS.size():
		var L := Levels.get_level(lv, DB.MAPS, level_seed(lv), DB.MAX_DEPTH)
		var lp := Vector2i(int(c["loc"][1]), int(c["loc"][2]))
		area = Levels.area(L, lp)
		easy = (Levels.flags(L, lp) & Levels.RESCUE) != 0
	var days := 0
	var threshold := log(float(lv)) * log(float(lv)) * 100.0 + 21.0
	while true:
		var ceiling := 10000.0 if days < threshold else 1000.0
		if lv == 1 and area <= 18:
			ceiling = 100.0
		days += 1
		var chance := maxf(0.1, 16.0 - lv)
		if easy:
			chance += 16.0 - lv
		if rng.randf() * ceiling <= chance or days > 200000:
			break
	day += days
	_age_days(c, days)
	c["last_age_msg"] = age_text(days)
	c["loc"] = [0, 1, 1, 1]
	save_roster()
	save_world()
	return days


func _age_days(c: Dictionary, days: int) -> void:
	# The original counts age in days and divides by 365 (Character.AgeYears).
	var total := int(c.get("weeks", 0)) * 7 + int(c.get("days", 0)) + days
	while total >= 365:
		total -= 365
		c["age"] = int(c["age"]) + 1
	c["weeks"] = total / 7
	c["days"] = total % 7


## Like the original's message: "You are now 7 week(s) and 5 day(s) older."
func age_text(days: int) -> String:
	var parts := []
	if days >= 7:
		parts.append("%d week(s)" % (days / 7))
	if days % 7 > 0:
		parts.append("%d day(s)" % (days % 7))
	return "You are now %s older." % " and ".join(parts)


func max_age(c: Dictionary) -> int:
	return maxi(30, int(DB.RACES.get(String(c["race"]), {}).get("maxage", 100)))


## Resting in town: you are healed, but you age (the manual: "aging in the process").
## DiesOfOldAge (FRMDUNM.BAS via OpenDejenol): from 98 % of the race's lifespan there is each turn
## in the dungeon a 5 + Log(percent − 98) % chance of dying of natural causes.
func old_age_tick() -> Array:
	var msgs := []
	for c in alive_members():
		var life := max_age(c)
		var pct := age_in_days(c) / 365.0 / life * 100.0
		if pct < 98.0:
			continue
		if rng.randi_range(0, 99) < 5.0 + log(maxf(pct - 98.0, 0.000000001)):
			c["hp"] = 0
			c["alive"] = false
			c["killed_by"] = "natural causes"
			msgs.append("[color=#c00000]%s has died of natural causes.[/color]" % c["name"])
	return msgs


## Resting in town (RestInCity / mdrcharAddAge via OpenDejenol): you are fully healed, but age
## according to how wounded you were, from 0 days unhurt to about 31 days near death.
func rest_in_town(c: Dictionary) -> String:
	recharge_guild_items(c)
	# FRMCTYM.BAS:113: the town heals the companions that are still standing.
	for comp in c.get("companions", []):
		if int(comp["hp"]) > 0:
			comp["hp"] = comp["max_hp"]
	# FRMCTYM.BAS:113-115: the town gate removes paralysis and the spells' resistances.
	var ail: Dictionary = c.get("ail", {})
	for k in ail.keys():
		if k in ["para", "levitate", "protect", "invis", "seeinv"] or String(k).begins_with("res"):
			ail.erase(k)
	var days := 0
	if int(c["max_hp"]) > 0 and int(c["hp"]) < int(c["max_hp"]):
		days = round_even((100.0 - float(c["hp"]) / int(c["max_hp"]) * 100.0) / 3.25)
	c["hp"] = c["max_hp"]
	c["mp"] = max_mp_total(c)
	if days <= 0:
		return ""
	_age_days(c, days)
	return "%s rested for %s." % [c["name"], age_text(days).trim_prefix("You are now ").trim_suffix(" older.")]


## Complications: the chance depends on the age compared to the race's max age.
## The character is pulled back to life, but drained of life and stats.
func age_in_days(c: Dictionary) -> int:
	return int(c.get("age", 18)) * 365 + int(c.get("weeks", 0)) * 7 + int(c.get("days", 0))


## Complications (Raising.ApplyComplications via OpenDejenol): the chance is age compared to
## half the race's lifespan. All stats −5 (not below the race's minimum), 15 years older,
## max hits ÷ 1.2, and equipment you no longer have the stats for is taken off.
func complication_chance(c: Dictionary) -> float:
	var life := max_age(c)
	return 0.0 if life <= 0 else age_in_days(c) / 365.0 / (life / 2.0) * 100.0


func _apply_complications(c: Dictionary) -> String:
	var lim := race_limits(String(c["race"]))
	for k in DB.STATS:
		c[k] = maxi(int(lim["min"].get(k, 3)), int(c[k]) - 5)
	_age_days(c, 5475)
	c["max_hp"] = maxi(1, int(int(c["max_hp"]) / 1.2))
	c["hp"] = c["max_hp"]
	c["complications"] = int(c.get("complications", 0)) + 1
	var off := false
	for slot in DB.SLOTS:
		var id := String(c.get(slot, ""))
		if id == "" or not DB.ITEMS.has(id):
			continue
		var req: Dictionary = DB.ITEMS[id].get("req", {})
		for st in req:
			if int(c[st]) < int(req[st]):
				unwear(c, slot)
				c.get("cursed", {}).erase(slot)
				off = true
				break
	var txt := "[color=#b05000]There are complications... %s[/color]" % age_text(5475)
	if off:
		txt += " One or more items were unequipped due to lack of stats..."
	return txt


## How the character died: "rock" (pulled into rock), "stone" (stoned) or "".
func death_cause(c: Dictionary) -> String:
	if bool(c.get("in_rock", false)):
		return "rock"
	if bool(c.get("stoned", false)):
		return "stone"
	return ""


## fn142D first half (Rules.RaiseRefusal): stone needs Restore Flesh, rock needs
## Resurrect, and the morgue cannot help anyone in rock. "" = it may be tried.
func raise_refusal(c: Dictionary, kind: String) -> String:
	match death_cause(c):
		"stone":
			if kind in ["dead", "resurrect"]:
				return "Character is stoned!  This Spell will not work!"
		"rock":
			if kind == "morgue":
				return "We are unable to help a rocked character.  You'll need to find somebody who can cast 'resurrect'.  Sorry!"
			if kind != "resurrect":
				return "Character is Rock!  This spell will not work!"
	return ""


## The resurrection itself (Raising.Resolve). kind: "dead" (Raise Dead), "flesh", "resurrect", "morgue".
## Returns the text; c["alive"] tells whether it worked.
func resolve_raise(c: Dictionary, kind: String, chance: int) -> String:
	var lines := []
	var cause := death_cause(c)
	# Rock: the chance is set to 0, and a failed attempt always gives complications.
	if cause == "rock":
		chance = 0
	if rng.randi_range(0, 99) > chance:
		lines.append("Raise Failed!")
		if cause != "rock" and rng.randi_range(0, 99) >= complication_chance(c):
			_age_days(c, 54)
			lines.append(age_text(54))
			return join_msgs(lines)
		lines.append(_apply_complications(c))
	else:
		lines.append("Success!")
	# Stone costs one point of CON, however it went (MAINMOD2.BAS:352-355).
	if cause == "stone":
		c["con"] = int(c["con"]) - 1
		lines.append("\"%s\" had Constitution decreased by 1." % c["name"])
	if kind == "morgue" and rng.randf() * 100.0 < maxi(0, 50 - int(c["con"]) * 2):
		c["con"] = int(c["con"]) - 1
		lines.append("MORGUE: \"%s\" lost a point of Constitution during the raise." % c["name"])
	var days: int = {"stone": 84, "rock": 124}.get(cause, 54)
	_age_days(c, days)
	lines.append(age_text(days))
	c["alive"] = true
	c["ail"] = {}
	c.erase("in_rock")
	c.erase("stoned")
	c.erase("raise")
	c["hp"] = int(c["max_hp"]) if kind in ["resurrect", "morgue"] else 1
	return join_msgs(lines)


## A resurrection waiting for the dead one to say yes (PendingRaise / sub0A7C).
func pending_raise(c: Dictionary) -> Dictionary:
	return c.get("raise", {})


## "X has initiated a raise on your character." (PendingRaise.Offer).
func raise_offer_text(c: Dictionary) -> String:
	var r := pending_raise(c)
	var ch := 0 if death_cause(c) == "rock" else int(r.get("chance", 0))
	return "\"%s\" has initiated a raise on your character.\nChance of success is %d%%.\nDo you accept?" % [
		String(r.get("by", "?")), ch]


## Answer to the offer. Yes: roll like the original. No: the resurrection is gone.
func answer_raise(c: Dictionary, accept: bool) -> String:
	var r := pending_raise(c)
	c.erase("raise")
	if not accept or r.is_empty():
		save_roster()
		return ""
	var txt := resolve_raise(c, String(r.get("kind", "morgue")), int(r.get("chance", 0)))
	save_roster()
	return txt


## morgueRaiseCost: 2912.32 × (max hits / 1.5).
func raise_cost(c: Dictionary) -> int:
	return round_even(2912.32 * (int(c["max_hp"]) / 1.5))


## CON decides the chance of being raised (the manual); the morgue's people are skilled.
## Your own body in the morgue: 35 × (CON / 4.5) + 40, 10-98 %. Spells: + step × 10; the morgue for
## someone else counts as step 1 (+10). Rock always gives 10 for spells.
func raise_chance(c: Dictionary, tier: int = 0) -> int:
	if tier > 0 and death_cause(c) == "rock":
		return 10
	var extra := 40.0 if tier == 0 else maxi(1, tier) * 10.0
	return clampi(round_even(35.0 * (int(c["con"]) / 4.5) + extra), 10, 98)


## The morgue tries to raise. Returns a message.
## The morgue's price for the dead: the guild pays for a beginner (highest guild level ≤ 5) who
## cannot afford it (MAINMOD2.BAS:3073-3086, OpenDejenol CityWindow "guildPays").
func morgue_fee(c: Dictionary) -> int:
	var cost := raise_cost(c)
	if highest_guild_level(c) <= 5 and purse_of(c) < cost:
		return 0
	return cost


## Your own body: rolled at once (+40). Someone else's body (FRMMORG.BAS:65-88): +10, and
## the resurrection waits until the dead one says yes the next time they are run.
func morgue_raise(c: Dictionary, payer: Dictionary) -> String:
	var why := raise_refusal(c, "morgue")
	if why != "":
		return why
	var own := String(c["name"]) == String(payer.get("name", ""))
	if not own and not pending_raise(c).is_empty():
		return "Raise already cast on Character!"
	var cost := morgue_fee(c) if own else raise_cost(c)
	if not pay(payer, cost):
		return "Not enough gold!"
	if not own:
		c["raise"] = {"chance": raise_chance(c, -1), "by": String(payer["name"]), "kind": "morgue"}
		save_roster()
		return "Character taken care of!"
	var txt := resolve_raise(c, "morgue", raise_chance(c))
	save_roster()
	return txt


func purse_of(c: Dictionary) -> int:
	return int(c.get("gold", 0)) + int(c.get("bank_gold", 0))


## Pay in town like the original (Character.Pay): first gold on you, the rest from the bank.
func pay(c: Dictionary, cost: int) -> bool:
	if cost <= 0:
		return true
	if purse_of(c) < cost:
		return false
	var hand := mini(cost, int(c.get("gold", 0)))
	c["gold"] = int(c.get("gold", 0)) - hand
	c["bank_gold"] = int(c.get("bank_gold", 0)) - (cost - hand)
	return true


## The rescuers' price (FRMMORG.BAS): 372,567.52 × Log(level + 1) × level.
func rescue_cost(lv: int) -> int:
	return int(372567.52 * log(maxi(1, lv) + 1.0) * maxi(1, lv))


## "Hire Rescuers": coordinates as the original shows them (x,y,level).
## FRMMORG.BAS:104-176 (Rescue.cs): you search for one named character by a guess at
## the coordinates; they must be within 8 squares each way and exactly the right level.
func hire_rescuers(nm: String, x: int, y: int, lv: int, payer: Dictionary) -> String:
	if not roster.has(nm):
		return "We require proper coordinates (X,Y,Level) before we can dispatch rescuers!"
	if x < 1 or y < 1 or lv < 1 or lv > DB.MAX_DEPTH:
		return "Invalid Coordinates!"
	var cost := rescue_cost(lv)
	if not pay(payer, cost):
		return "Not enough gold!"
	if not (rng.randf() * 100.0 > lv * 4):
		save_roster()
		return "Rescuers never returned...  Don't you feel guilty now?"
	var L := Levels.get_level(lv, DB.MAPS, level_seed(lv), DB.MAX_DEPTH)
	var gx := x - 1
	var gy := y - 1
	if bool(L.get("mordor", false)):
		gy = int(L["h"]) - y
	var c: Dictionary = roster[nm]
	var loc: Array = c["loc"]
	var near := int(loc[0]) == lv and absi(int(loc[1]) - gx) < 8 and absi(int(loc[2]) - gy) < 8
	var txt := ""
	if not near:
		txt = "%s was not found at or around the specified location." % nm
	elif c["alive"]:
		if int(c["hp"]) <= int(c["max_hp"]) * 0.2:
			c["loc"] = [0, 1, 1, 1]
			txt = "%s was found alive, and in pretty bad shape, so we healed them and brought them back!" % nm
		else:
			txt = "%s was found, but was alive and well!" % nm
	elif death_cause(c) == "rock":
		txt = "The only thing they saw were feet sticking out of rock."
	else:
		var sx := int(loc[1]) + 1
		var sy := (int(L["h"]) - int(loc[2])) if bool(L.get("mordor", false)) else int(loc[2]) + 1
		c["loc"] = [0, 1, 1, 1]
		txt = "%s was found at %d,%d,%d and brought to the morgue!" % [nm, sx, sy, lv]
	save_roster()
	return txt


# --- Chests and traps (as in Mordor) -----------------------------------------
## The original's containers and traps, in the same order as in MORDOR.EXE.
## The manual only knows two kinds: Box (average find) and Chest (the best treasure).
## The original's data has three chances; the two lowest are both a Box.
const CONTAINERS := ["Box", "Box", "Chest"]
const CONTAINER_DA := ["kasse", "kasse", "kiste"]
## Thieving skill per guild from the manual's table "Guild Abilities" (A - Thieving Ability).
const THIEVING := {"g_nomad": 5.0, "g_ninja": 7.0, "g_villain": 6.0, "g_thief": 9.0,
	"g_scavenger": 7.5, "thief": 9.0}
const TRAPS := ["Not Trapped", "Poison Gas", "Disease Spores", "Exploding Trap", "Fire Trap",
	"Slime", "Fate", "Teleporter", "Blackout", "Fear", "Withering"]
const TRAPS_DA := ["Ingen fælde", "Giftgas", "Sygdomssporer", "Eksploderende fælde",
	"Ildfælde", "Slim", "Skæbne", "Teleporter", "Blackout", "Frygt", "Visnen"]
## A chest nobody opens stays until the room is refilled (the original's empty rooms
## are filled after one respawn time, and the new encounter replaces the room's chest).
const CHEST_KEEP_TURNS := RESPAWN_TURNS


func chest_key(d: int, p: Vector2i) -> String:
	return "%d:%d,%d" % [d, p.x, p.y]


func chest_at(d: int, p: Vector2i) -> Dictionary:
	var k := chest_key(d, p)
	if not chests.has(k):
		return {}
	var ch: Dictionary = chests[k]
	if turn - int(ch.get("time", turn)) > CHEST_KEEP_TURNS:
		chests.erase(k)
		return {}
	return ch


## Remove all chests that have been lying too long (so they also disappear from the map).
func prune_chests() -> void:
	for k in chests.keys():
		if turn - int((chests[k] as Dictionary).get("time", turn)) > CHEST_KEEP_TURNS:
			chests.erase(k)


func remove_chest(d: int, p: Vector2i) -> void:
	chests.erase(chest_key(d, p))


## After a victory: look up in the monsters' own chances whether they left a container.
## Each monster has a chance for Container, Box and Chest; the best one that succeeds wins.
## The gold is in the container, as in the original.
## The monsters' group split: [[monster, count], ...] in group order.
func _groups_of(mons: Array) -> Array:
	var order := []
	var by := {}
	for m in mons:
		var g := int(m.get("grp", 0))
		if not by.has(g):
			by[g] = [m, 0]
			order.append(g)
		by[g][1] = int(by[g][1]) + 1
	var out := []
	for g in order:
		out.append(by[g])
	return out


## GroupGold (MONSMOD.BAS via OpenDejenol).
func _group_gold(m: Dictionary, count: int) -> float:
	var g := float(maxi(0, int(m.get("goldf", 0))))
	var a := (g * pow(10.0, g - 0.5)) / 4.0
	a = (a / 4.0 + rng.randf() * (a / 2.0) + rng.randf() * (a / 2.0)) \
		* log((int(m.get("found", 1)) + 1) / log(2.0))
	if a < 500.0:
		a = int(rng.randf() * 500) + 2
	var n := log(count + 1.0)
	return a * (n * (n / 2.0))


## The whole encounter's gold; chest class 0/1 halves it, 3 gives one and a half times, locked gives one and a half times.
func encounter_gold(mons: Array, cls: int, locked: bool) -> int:
	var gold := 0.0
	var total := 0
	for pair in _groups_of(mons):
		gold += _group_gold(pair[0], int(pair[1]))
		total += int(pair[1])
	gold *= total / 2.0
	if locked:
		gold *= 1.5
	gold *= {0: 0.5, 1: 0.5, 2: 1.0, 3: 1.5}.get(cls, 1.0)
	return maxi(0, int(gold))


## Chest after an encounter (ChestClass, ChestTrap and lock from the original). The front group guards it.
func roll_container(mons: Array, lair_mid: int = 0) -> Dictionary:
	if mons.is_empty():
		return {}
	var lead: Dictionary = _groups_of(mons)[0][0]
	var boxes: Array = lead.get("boxes", [0, 0, 0, 0])
	var roll := rng.randf() * 99.0
	# The lair's own monster: +25 on the chest class when it can have class 3 at all (Rules.ChestClass).
	var bonus := 25 if lair_mid > 0 and int(lead.get("mid", -1)) == lair_mid and boxes.size() > 2 and int(boxes[2]) > 0 else 0
	var cls := 0
	for k in [1, 2]:
		if k < boxes.size() and roll < int(boxes[k]) + bonus:
			cls = k + 1
	if cls == 0:
		return {}
	# No lock on anti-magic and extinguish squares (MONSMOD.BAS:1697-1702).
	var locked := cls > 1 and not anti_magic and rng.randi_range(1, 100) <= int(lead.get("lock", 0))
	# Trap: 25/75/90 % by class, then a random number 0-11 that the monster may use.
	var trap := 0
	var flags := int(lead.get("traps", 0))
	var chance: int = {1: 25, 2: 75, 3: 90}.get(cls, 0)
	if flags != 0 and rng.randi_range(1, 100) < chance:
		for guard in 200:
			var t := rng.randi_range(0, 11)
			if flags & (1 << t):
				trap = t if t < TRAPS.size() else 0
				break
	return {
		"kind": 1 if cls == 2 else 2, "cls": cls, "trap": trap, "traps": flags, "guess": -1, "inspected": [],
		"locked": locked, "gold": encounter_gold(mons, cls, locked),
		"level": int(lead.get("mlevel", 1)), "glvl": int(lead.get("glvl", 1)), "mdex": int(lead.get("dex", 10)),
		"drops": lead.get("drops", []), "droplvl": int(lead.get("droplvl", 1)), "itemch": int(lead.get("itemch", 0)),
		"box3": int(boxes[3]) if boxes.size() > 3 else 0,
		"depth": depth, "time": turn, "from": String(lead.get("name", "")),
	}


func place_chest(d: int, p: Vector2i, ch: Dictionary) -> void:
	ch["time"] = turn
	chests[chest_key(d, p)] = ch


func chest_name(ch: Dictionary) -> String:
	var k := int(ch["kind"])
	return CONTAINER_DA[k].capitalize() if Lang.lang() == "da" else CONTAINERS[k]


func trap_name(t: int) -> String:
	if t < 0:
		return "?"
	return TRAPS_DA[t] if Lang.lang() == "da" else TRAPS[t]


## Thieving (fn122A, skill 0): Wis/4 + Dex/2 + guild term, against the guard's level and the depth; 5-98 %.
func thieving_chance(c: Dictionary, guard_glvl: int, at_depth: int = -1) -> float:
	var dl := depth if at_depth < 0 else at_depth
	var best := 0.0
	var lv := _levels_of(c)
	for g in DB.GUILD_ORDER:
		if not lv.has(g):
			continue
		var ab: Array = DB.GUILDS[g].get("abil", [])
		var m := float(ab[0]) if ab.size() > 0 else float(THIEVING.get(g, 0.0))
		var l := maxf(1.0, float(lv[g]))
		var st := stat(c, "wis") / 4.0 + stat(c, "dex") / 2.0
		var against := (log(float(maxi(2, guard_glvl))) * 4.0) * (log(dl + 1.0) * 1.25) * 1.25
		var r := (st + (4.5 + exp(log(l + 1.0) / log(15.0))) * (m / 10.0 * 14.0)) - against * 1.5
		if dl > 0:
			r = clampf(r, 5.0, 98.0)
		best = maxf(best, r)
	return best


## The guild that gives the best thieving; its level is used when reading the trap.
func thieving_guild_level(c: Dictionary) -> int:
	var best := -1.0
	var out := 1
	var lv := _levels_of(c)
	for g in lv:
		var ab: Array = DB.GUILDS.get(g, {}).get("abil", [])
		var v := (float(ab[0]) if ab.size() > 0 else 0.0) * int(lv[g])
		if v > best:
			best = v
			out = int(lv[g])
	return out


## What the character thinks the chest holds (monShowChest): name, certainty (1-4 diamonds) and
## +/*/- for the chance to disarm. The guess is rolled again every time the chest is shown.
func guess_for(c: Dictionary, ch: Dictionary) -> Array:
	var conf := float(stat(c, "wis"))
	conf -= log(float(maxi(1, int(ch.get("glvl", 1))))) * log(float(maxi(1, int(ch.get("mdex", 10))))) * 2.5
	var disarm := maxf(5.0, thieving_chance(c, int(ch.get("glvl", 1))))
	conf = clampf(conf, 2.0, 98.0)
	var gt := log(float(maxi(1, thieving_guild_level(c))))
	conf = floorf(conf + disarm / 1.2) + gt * gt
	disarm = minf(disarm, 98.0)
	var shown := int(ch["trap"])
	if conf < rng.randi_range(1, 100):
		shown = rng.randi_range(0, TRAPS.size() - 1)
	conf = clampf(conf, 1.0, 100.0)
	var diamonds := maxi(1, int(conf / 10.0 / 2.3))
	var sign := "+"
	var count := 1
	if disarm > 44 and disarm < 56:
		sign = "*"
	elif disarm < 45:
		sign = "-"
		count = int(5 - disarm / 15.0 - 0.5)
	else:
		count = int((disarm - 50) / 15.0)
	count = clampi(count, 1, 3)
	return [shown, diamonds, sign.repeat(count)]


func trap_display(c: Dictionary, ch: Dictionary) -> String:
	if bool(ch["locked"]):
		return Lang.t("Magisk låst")
	var key := String(c["name"])
	if not ch.has("guesses"):
		ch["guesses"] = {}
	if not ch["guesses"].has(key):
		ch["guesses"][key] = guess_for(c, ch)
	var gg: Array = ch["guesses"][key]
	return "%s   %s  %s" % [trap_name(int(gg[0])), "•".repeat(int(gg[1])), gg[2]]


## Number of combat rounds it takes to open: CInt(10 - Log(chance - 10) × 2), at least 2.
func opening_rounds(c: Dictionary, guard_glvl: int) -> int:
	var d := thieving_chance(c, guard_glvl)
	if d - 10.0 <= 0.0:
		return 10
	return maxi(2, round_even(10.0 - log(d - 10.0) * 2.0))


## Erfaring for at desarmere (monOpenChest).
func chest_exp(disarm: float, guard_glvl: int) -> int:
	var first_lvl := int(party[0]["level"]) if not party.is_empty() else 1
	var xp := disarm * (guard_glvl / 2.0) / (1.0 + first_lvl / 333.0)
	var pf := 1.0 - (maxi(1, party.size()) - 1) * 0.04
	return roundi(pf * roundi(xp))


## Open: one roll against thieving; disarmed, otherwise the trap goes off. Returns {"text","opened","teleport"}.
func open_attempt(c: Dictionary, ch: Dictionary) -> Dictionary:
	var out := {"text": "", "opened": false, "teleport": false}
	if bool(ch["locked"]):
		out["text"] = Lang.t("Kisten er magisk låst – den kan kun åbnes med Åbningsformular.")
		return out
	Sound.play("OPEN")
	var actual := int(ch["trap"])
	if actual > 0:
		var chance := thieving_chance(c, int(ch.get("glvl", 1)))
		if rng.randi_range(1, 100) <= chance:
			out["text"] = "[color=#006000]%s[/color]" % Lang.t("Fælden er desarmeret")
			var pin := give_xp(c, chest_exp(chance, int(ch.get("glvl", 1))))
			if pin != "":
				out["text"] += " " + pin
			ch["trap"] = 0
			ch["guesses"] = {}
		else:
			var res := spring_trap(c, ch)
			out["text"] = String(res["text"])
			if bool(res["teleport"]):
				out["teleport"] = true
				return out
	else:
		out["text"] = "[color=#006000]%s[/color]" % trap_name(0)
	out["opened"] = true
	return out


## Race resistance in percent (11 values: fire, cold, electricity, mind, disease, poison, magic, stone, paralysis, drain, acid).
func resist_of(c: Dictionary, idx: int) -> int:
	var r: Array = DB.RACES.get(String(c["race"]), {}).get("resist", [])
	var base := int(r[idx]) if idx < r.size() else 0
	# Equipment with resistance sets it to 90, not on top (mc031A, Effects.ResistancePercent).
	for slot in DB.SLOTS:
		var id := String(c.get(slot, ""))
		if id != "" and DB.ITEMS.has(id) and item_helps(c, id) and int(DB.ITEMS[id].get("resfl", 0)) & (1 << idx):
			base = 90
			break
	# The resist spells set the resistance to 95 if it is not higher (mc0226), until town.
	return maxi(base, int(c.get("ail", {}).get("res%d" % idx, 0)))


## Poison gas and disease spores (resist index 5 for poison, 4 for disease).
## The original hits when the roll is BELOW half the resistance, so high resistance gives
## a GREATER risk and 0 % is never hit (a bug, see OpenDejenol FIDELITY.md, "monOpenChest:
## poison gas and disease spores read backwards"). With Display.fix_traps (off by default) the
## same roll as poison and disease in combat is used: you are hit when 1-100 is above the resistance.
func trap_ailment_hits(v: Dictionary, idx: int) -> bool:
	if Display.fix_traps:
		return rng.randi_range(1, 100) > resist_of(v, idx)
	return rng.randf() * 100.0 < resist_of(v, idx) / 2.0


## The traps as in the original (ChestTraps.Spring via OpenDejenol). The first four hit the whole
## party, the rest only the one who opened.
func spring_trap(c: Dictionary, ch: Dictionary) -> Dictionary:
	var t := int(ch["trap"])
	var dl := maxi(1, depth)
	var out := {"text": "", "teleport": false}
	var lines := ["[color=#b00000]%s[/color]" % trap_name(t)]
	match t:
		1, 2:
			Sound.play("POISON" if t == 1 else "DISEASE")
			for v in alive_members():
				if trap_ailment_hits(v, 5 if t == 1 else 4):
					v["ail"]["poison" if t == 1 else "disease"] = dl
		3, 4:
			Sound.play("EXPLOS" if t == 3 else "FIRE")
			Sound.play("OUCH")
			var mult := 4.0 if t == 3 else 6.0
			for v in alive_members():
				var dmg := float(int(rng.randf() * (dl * mult * log(dl + 2.0))) + 1)
				if t == 4:
					dmg -= dmg * (resist_of(v, 0) / 2.0 * 0.01)
				lines.append(_trap_hurt(v, round_even(dmg)))
		5:
			Sound.play("SLIMETR")
			if rng.randi_range(1, 100) < 50 + dl * 2:
				# Hits a random one of the pack's 39 slots, worn equipment included, but not
				# the guilds' quest items. A light pack often gets away.
				var slot := rng.randi_range(1, PACK_SLOTS)
				var held := held_slots(c)
				if slot <= held.size():
					var h: Array = held[slot - 1]
					var hid := String(c[h[1]]) if h[0] == "worn" else String(c["bag"][int(h[1])])
					if DB.ITEMS.has(hid) and destructible(hid):
						lines.append("SLIME: %s Destroyed!" % DB.ITEMS[hid]["name"])
						destroy_held(c, h)
		6:
			Sound.play("MAGIC2")
			c["hp"] = int(rng.randf() * int(c["max_hp"])) + 1
			c["mp"] = int(rng.randf() * max_mp_total(c)) + 1
		7:
			Sound.play("TELEPORT")
			out["teleport"] = true
		8:
			Sound.play("BLACKOUT")
			clear_spell_effects(c)
		9:
			Sound.play("FEAR")
			# Only a companion bound for life stays; the fallen stay behind (MONSMOD.BAS:3618).
			var comps: Array = c.get("companions", [])
			var fled := 0
			for cp in comps.duplicate():
				if int(cp["hp"]) > 0 and int(cp.get("binding", 0)) < BIND_FOR_LIFE:
					comps.erase(cp)
					fled += 1
			if fled > 0:
				lines.append("Your companions were scared away!")
		10:
			Sound.play("WITHER")
			_age_days(c, 28)
			lines.append(age_text(28))
	ch["trap"] = 0
	ch["guesses"] = {}
	for v in party:
		if int(v["hp"]) < 1 and v["alive"]:
			v["hp"] = 0
	out["text"] = join_msgs(lines)
	return out


## The order of the store/items as in MDATA3 (used by RollDrop).
var _item_order: Array = []


func _items_in_order() -> Array:
	if _item_order.is_empty() or not DB.ITEMS.has(String(_item_order[0])):
		_item_order = []
		for id in DB.ITEMS:
			var it: Dictionary = DB.ITEMS[id]
			if it.get("mordor", false) and not it.get("variant", false):
				_item_order.append(id)
		_item_order.sort_custom(func(a, b): return int(DB.ITEMS[a].get("rid", 0)) < int(DB.ITEMS[b].get("rid", 0)))
	return _item_order


## RollDrop (MODULE4.BAS via OpenDejenol): a band of levels from the monster's drop level,
## a type from the monster's list, and then an item of that type weighted by rarity.
func roll_drop(ch: Dictionary) -> String:
	var all := _items_in_order()
	if all.is_empty():
		return random_loot(depth)
	var drops: Array = ch.get("drops", [])
	var cls := int(ch.get("cls", 2))
	var dl := maxi(1, int(ch.get("droplvl", 1)))
	for restart in 60:
		var top := dl
		var low := round_even(dl / 2.0)
		# BoxChance(3): the chance that the band is narrowed to the top.
		if rng.randi_range(0, 99) < int(ch.get("box3", 0)):
			low = top - 1
		if cls == 1:
			top -= 1
			low -= 1
		elif cls == 3:
			low += 1
		top = mini(top, dl)
		low = maxi(low, 1)
		top = maxi(top, 1)
		low = mini(low, top)
		var restart_band := false
		for pick in 200:
			var entry := -1
			if not drops.is_empty():
				entry = int(drops[rng.randi_range(0, mini(10, drops.size()) - 1)])
			if entry == -1:
				entry = rng.randi_range(0, 34)
			if entry < -1:
				var want := "m%d" % (absi(entry) - 2)
				if DB.ITEMS.has(want):
					return random_alignment(want)
				continue
			var first := -1
			for k in all.size():
				var it: Dictionary = DB.ITEMS[all[k]]
				if int(it.get("itype", -1)) == entry and int(it.get("level", 0)) >= low:
					first = k
					break
			if first >= 0 and int(DB.ITEMS[all[first]].get("level", 0)) == top and low > 1:
				low -= 1
				continue
			if first < 0 or int(DB.ITEMS[all[first]].get("level", 0)) > top:
				restart_band = true
				break
			var last := first
			for k in range(first, all.size()):
				var it2: Dictionary = DB.ITEMS[all[k]]
				if int(it2.get("level", 0)) > top or int(it2.get("itype", -1)) != entry:
					last = k - 1
					break
				last = k
			var total := 0.0
			for k in range(first, last + 1):
				total += float(DB.ITEMS[all[k]].get("rarity", 0))
			if total <= 0.0:
				continue
			var draw := rng.randf() * 100.0
			var acc := 0.0
			for k in range(first, last + 1):
				acc += float(DB.ITEMS[all[k]].get("rarity", 0)) / total * 100.0
				if draw <= acc:
					return random_alignment(String(all[k]))
		if not restart_band:
			break
	return ""


## Can the receiver see what the item is? (mdrcharGetIDSkill against IdentifyDifficulty)
func reads_item(c: Dictionary, id: String) -> bool:
	var it: Dictionary = DB.ITEMS[id]
	var skill := 0.0
	var top := highest_guild_level(c)
	if top > 0:
		skill = (stat(c, "int") + stat(c, "wis")) / 2.0 * log((top + 5) / 10.0 + 1.0)
	var diff := 25.0 + (log(float(it.get("mult", 1.0)) + 1.0) + 0.3) * log(float(it.get("use", 0)) + 1.0) \
		* int(it.get("level", 0))
	return round_even(diff) <= round_even(skill) and int(it.get("level", 0)) <= 5


## Empty the container: the gold is shared equally; items by DropsItem / RollDrop.
func loot_chest(ch: Dictionary, opener: Dictionary = {}) -> Array:
	var found := []
	var g := int(ch["gold"])
	var alive := alive_members()
	# monGetGold: everyone in the party gets CLng(total / count), the dead too (GoldShare).
	if g > 0 and not party.is_empty():
		var share := round_even(float(g) / party.size())
		for c in party:
			c["gold"] = int(c["gold"]) + share
		found.append(Lang.t("%s guld") % fmt(g))
	var cls := int(ch.get("cls", 2))
	var ich := int(ch.get("itemch", 0))
	var box_name: String = ["CONTAINER", "BOX", "CHEST"][clampi(cls, 1, 3) - 1]
	# TreasureFrom (MONSMOD.BAS:3760-3850): DropsItem for the first item, then DropsAnother
	# (ItemChance/10 %) again and again until it fails.
	for guard in 40:
		var another := false
		if guard == 0:
			var roll := float(rng.randi_range(1, 100)) + ({1: 15, 3: -25}.get(cls, 0) as int)
			if bool(ch.get("unlocked", false)):
				roll += log(depth + 10.0) * 5.0
			if roll > 90.0 and ich != 100:
				roll = 90.0
			another = roll <= ich
		else:
			another = rng.randi_range(1, 100) <= ich / 10
		if not another:
			break
		var item := roll_drop(ch) if DB.mordor_loaded else random_loot(depth)
		if item == "":
			break
		# A random one in the party with room (CInt(Rnd × UBound), up to ten tries).
		var taker: Dictionary = {}
		if not alive.is_empty():
			for tries in 10:
				var cand: Dictionary = alive[round_even(rng.randf() * (alive.size() - 1))]
				if not pack_full(cand):
					taker = cand
					break
		if taker.is_empty():
			found.append("An item was found, but nobody had room to carry it.")
			break
		# RollCharges: charges ± up to half; ID by what the receiver can read themselves.
		var chg := full_charges(item)
		if chg > 1:
			chg += (1 if rng.randi_range(0, 1) == 0 else -1) * int(rng.randf() * chg / 2.0)
		var lvl := readable_level(taker, item)
		add_charges(taker, item, maxi(0, chg), lvl)
		taker["bag"].append(item)
		lib_file_find(taker, item, lvl, String(ch.get("from", "")))
		Sound.play("FOUND")
		var slot_no: int = 2 + taker["bag"].size() - 1
		for sl in DB.SLOTS:
			if String(taker.get(sl, "")) != "":
				slot_no += 1
		var got := "%s: Slot #%d, %s" % [box_name, slot_no, label_for_level(item, lvl)]
		found.append("[color=#000080]%s[/color]" % (got if alive.size() == 1 else "\"%s\" - %s" % [taker["name"], got]))
		# Curse 2 (Ball and Chain and others) puts itself on (MONSMOD.BAS:3850, Loot.AttachesItself).
		if int(DB.ITEMS[item].get("cursed_type", 0)) == 2:
			var put := equip_item(taker, item, taker["bag"].size() - 1)
			if put != "":
				found.append(put)
	return found


## Poison and disease (AilmentStep, FRMDUNM.BAS via OpenDejenol): first a healing roll,
## otherwise it costs hits: poison 2, disease 1.
func tick_ailments(monsters_present: bool = false) -> Array:
	var msgs := []
	for c in alive_members():
		var ail: Dictionary = c.get("ail", {})
		if is_paralyzed(c) and paralysis_passes(c, monsters_present):
			ail.erase("para")
			Sound.play("BETTER")
			msgs.append(Lang.t("%s kan bevæge sig igen.") % c["name"])
		var dmg := 0
		var plevel := 0
		if ail.has("poison"):
			plevel = maxi(1, int(ail["poison"]) if typeof(ail["poison"]) != TYPE_BOOL else maxi(1, depth))
			var roll := rng.randi_range(0, 199) + (stat(c, "con") - 10) * 2 - plevel * 2
			if roll > 185:
				ail.erase("poison")
				plevel = 0
				msgs.append(Lang.t("Giften i %s fortager sig.") % c["name"])
			else:
				dmg += 2
		if ail.has("disease"):
			var roll2 := rng.randi_range(0, 199) + (stat(c, "con") - 10) * 2 - plevel * 2
			if roll2 > 195:
				ail.erase("disease")
				msgs.append(Lang.t("%s kommer sig over sygdommen.") % c["name"])
			else:
				dmg += 1
		if dmg > 0:
			c["hp"] = int(c["hp"]) - dmg
			if int(c["hp"]) <= 0:
				c["hp"] = 0
				c["alive"] = false
				c["killed_by"] = "poison" if ail.has("poison") else "disease"
				msgs.append(Lang.t("[color=#c00000]%s bukker under for %s.[/color]") % [
					c["name"], Lang.t("giften") if ail.has("poison") else Lang.t("sygdommen")])
	return msgs


func _trap_hurt(v: Dictionary, dmg: int) -> String:
	v["hp"] = int(v["hp"]) - dmg
	var txt := Lang.t("%s tager %d skade.") % [v["name"], dmg]
	if int(v["hp"]) <= 0:
		v["hp"] = 0
		v["alive"] = false
		v["killed_by"] = "a trap"
		txt += Lang.t(" [color=#c00000]%s dør![/color]") % v["name"]
	return txt


func cure_ailments() -> void:
	for c in party:
		c["ail"] = {}


func status_text(c: Dictionary) -> String:
	if not c["alive"]:
		return Lang.t("Død")
	var ail: Dictionary = c.get("ail", {})
	if int(ail.get("para", 0)) != 0:
		return Lang.t("Lammet")
	if ail.has("poison"):
		return Lang.t("Forgiftet")
	if ail.has("disease"):
		return Lang.t("Syg")
	if has_state(c, "levitate"):
		return Lang.t("Svæver")
	return "OK"


# --- Friendly monsters ------------------------------------------------------------
const ALIGN_INDEX := {"good": 0, "neutral": 1, "evil": 2}


## Monsters with the same alignment as the party's leader can be friendly. They only
## become aggressive when you attack them (or if they lose their patience).
## Whether waiting monsters attack this second (EngageChance, MULTIMOD.BAS via OpenDejenol):
## base chance by alignment, minus 7.5 × Log(CHA). Good monsters never attack good ones.
func engage_chance(mon_align: int, c: Dictionary) -> float:
	var me := String(c.get("align", "neutral"))
	var b := 0
	match mon_align:
		0:
			b = 15 if me == "neutral" else (100 if me == "evil" else 0)
		1:
			b = 15 if me == "neutral" else 25
		_:
			b = 25 if me == "evil" else 35
	return b - 7.5 * log(float(maxi(1, int(c.get("cha", 10)))))


## Offer to join the party (MONSMOD.BAS 1948-1967): only with one group, neutral or
## same alignment, no higher guild level than the character; 1-3000 against CHA×10 − (level−1)×10.
func join_offer_count(mons: Array, c: Dictionary) -> int:
	var groups := _groups_of(mons)
	if groups.size() != 1:
		return 0
	var m: Dictionary = groups[0][0]
	var me := int(ALIGN_INDEX.get(String(c.get("align", "neutral")), 1))
	if int(m.get("align", 1)) != 1 and int(m.get("align", 1)) != me:
		return 0
	if int(m.get("glvl", 1)) > int(c["level"]):
		return 0
	var bar := maxi(0, int(c.get("cha", 10)) * 10 - (int(m.get("found", 1)) - 1) * 10)
	if rng.randi_range(1, 3000) > bar:
		return 0
	return int(rng.randf() * mini(int(groups[0][1]), 4)) + 1


func group_friendly(mons: Array) -> bool:
	if mons.is_empty():
		return false
	var lead: Dictionary = {}
	for c in alive_members():
		lead = c
		break
	if lead.is_empty():
		return false
	var a := int(ALIGN_INDEX.get(String(lead.get("align", "neutral")), 1))
	for m in mons:
		if int(m.get("align", 2)) != a:
			return false
	var chance := 50 + (int(lead.get("cha", 10)) - 10) * 3
	return rng.randi_range(1, 100) <= clampi(chance, 10, 90)


# --- Hotkeys (the original's "Buffers") --------------------------------------
func most_hurt() -> int:
	var best := -1
	var frac := 2.0
	for i in party.size():
		var c: Dictionary = party[i]
		if c["alive"]:
			var f := float(c["hp"]) / maxf(1.0, float(c["max_hp"]))
			if f < frac:
				frac = f
				best = i
	return best


func first_dead() -> int:
	for i in party.size():
		if not party[i]["alive"]:
			return i
	return -1


## Everything the party can cast or use (the Cast/Use menu): each person's spells (the
## strongest first), then potions and items with a spell.
func all_actions() -> Array:
	var out := []
	for i in party.size():
		var c: Dictionary = party[i]
		if not c["alive"]:
			continue
		var list := spells_for(c)
		list.reverse()
		for sid in list:
			if String(DB.SPELLS[sid].get("type", "")) == "unlock":
				continue
			out.append({"m": i, "kind": "spell", "id": sid,
				"label": Lang.t("%s: %s (%d mana)") % [c["name"], DB.SPELLS[sid]["name"], spell_cost(c, DB.SPELLS[sid])]})
	var seen := []
	for id in bag:
		if is_drinkable(id) and not seen.has(id):
			seen.append(id)
			out.append({"m": active, "kind": "potion", "id": id,
				"label": "%s (x%d)" % [DB.ITEMS[id]["name"], bag_count(id)]})
	for i in party.size():
		var c2: Dictionary = party[i]
		if not c2["alive"]:
			continue
		var done := []
		for id in c2["bag"]:
			var sid := String(id)
			if done.has(sid) or not DB.ITEMS.has(sid) or item_spell(sid) == "" or must_equip_to_use(sid):
				continue
			done.append(sid)
			out.append({"m": i, "kind": "item", "id": sid, "slot": "",
				"label": "%s: %s" % [c2["name"], item_label(sid)]})
	return out


# --- Buffers: ten shortcuts per character -----------------------------------------------
# The original: Chars(c).M59B0(0..9). Each buffer points to a spell or an item, and you
# bind by dragging a spell or item onto the buffer (FRMCHAR1.BAS:218-231).
# Shift+1-9/0 fires the selected character's buffer (MAINMOD2.BAS:4138-4158). Here they are stored as
# c["buffers"]: ten dictionaries, {} for empty or {"kind": "spell"/"item", "id": ...}.
# An item is stored by its id (not the bag slot, because the bag here has no fixed slots).
const BUFFER_COUNT := 10


func buffers_of(c: Dictionary) -> Array:
	# The first time (old saved characters): the shortcuts the character had before.
	if not c.has("buffers") and c.has("bag"):
		c["buffers"] = _default_buffers(c)
	var b: Array = c.get("buffers", [])
	while b.size() < BUFFER_COUNT:
		b.append({})
	if b.size() > BUFFER_COUNT:
		b = b.slice(0, BUFFER_COUNT)
	c["buffers"] = b
	return b


## Put a spell or item on buffer n (0-9). If it is already on another buffer,
## it is moved (so the same thing is not in two places).
func set_buffer(c: Dictionary, n: int, kind: String, id: String) -> void:
	if n < 0 or n >= BUFFER_COUNT:
		return
	var b := buffers_of(c)
	for i in b.size():
		var e: Dictionary = b[i]
		if String(e.get("kind", "")) == kind and String(e.get("id", "")) == id:
			b[i] = {}
	b[n] = {"kind": kind, "id": id}


func clear_buffer(c: Dictionary, n: int) -> void:
	if n >= 0 and n < BUFFER_COUNT:
		buffers_of(c)[n] = {}


## Which buffer (0-9) has this spell/item, or -1.
func buffer_index(c: Dictionary, kind: String, id: String) -> int:
	var b := buffers_of(c)
	for i in b.size():
		var e: Dictionary = b[i]
		if String(e.get("kind", "")) == kind and String(e.get("id", "")) == id:
			return i
	return -1


## The name of what buffer n points to ("" if empty), and whether it can be used right now.
func buffer_text(c: Dictionary, n: int) -> String:
	var e: Dictionary = buffers_of(c)[n]
	var kind := String(e.get("kind", ""))
	var id := String(e.get("id", ""))
	if kind == "spell" and DB.SPELLS.has(id):
		var sp: Dictionary = DB.SPELLS[id]
		return Lang.t("%s (%d mana)") % [sp["name"], spell_cost(c, sp)]
	if kind == "item" and DB.ITEMS.has(id):
		var cnt := (c["bag"] as Array).count(id)
		if is_drinkable(id) and cnt > 0:
			return "%s (x%d)" % [DB.ITEMS[id]["name"], cnt]
		return item_label(id)
	return ""


## Buffer n for party member m as an action that can be used (as in the Cast/Use menu),
## or {} if the buffer is empty, or the item/spell is no longer there.
func buffer_entry(m: int, n: int) -> Dictionary:
	if m < 0 or m >= party.size() or n < 0 or n >= BUFFER_COUNT:
		return {}
	var c: Dictionary = party[m]
	var e: Dictionary = buffers_of(c)[n]
	var kind := String(e.get("kind", ""))
	var id := String(e.get("id", ""))
	if kind == "spell":
		if not DB.SPELLS.has(id) or not spells_for(c).has(id):
			return {}
		return {"m": m, "kind": "spell", "id": id, "label": buffer_text(c, n)}
	if kind == "item" and DB.ITEMS.has(id):
		if (c["bag"] as Array).has(id):
			if is_drinkable(id):
				return {"m": m, "kind": "potion", "id": id, "label": buffer_text(c, n)}
			return {"m": m, "kind": "item", "id": id, "slot": "", "label": buffer_text(c, n)}
		for slot in DB.SLOTS:
			if String(c.get(slot, "")) == id:
				return {"m": m, "kind": "item", "id": id, "slot": String(slot), "label": buffer_text(c, n)}
	return {}


## The ten buffers for party member m (default: the selected character). Empty ones are {}.
func hotkeys(m: int = -1) -> Array:
	if m < 0:
		m = active
	var out := []
	for n in BUFFER_COUNT:
		out.append(buffer_entry(m, n))
	return out


## Old characters (from before their own buffers) get the shortcuts they had before: their own
## spells, the strongest first, and then items with a spell from the bag.
func _default_buffers(c: Dictionary) -> Array:
	var out := []
	var list := spells_for(c)
	list.reverse()
	for sid in list:
		if out.size() >= BUFFER_COUNT:
			break
		if String(DB.SPELLS[sid].get("type", "")) == "unlock":
			continue
		out.append({"kind": "spell", "id": String(sid)})
	var done := []
	for id in c.get("bag", []):
		var iid := String(id)
		if out.size() >= BUFFER_COUNT:
			break
		if done.has(iid) or not DB.ITEMS.has(iid):
			continue
		if is_drinkable(iid) or (item_spell(iid) != "" and not must_equip_to_use(iid)):
			done.append(iid)
			out.append({"kind": "item", "id": iid})
	while out.size() < BUFFER_COUNT:
		out.append({})
	return out


## Outside combat healing spells can be used directly.
## Set by Sanctuary: the party has moved and the screen must change.
var pending_warp := false


## Change to town or the dungeon after a Sanctuary spell.
func finish_warp(text: String) -> void:
	pending_warp = false
	save_game()
	if depth <= 0:
		depth = 0
		goto("town", {"msg": text, "from_dungeon": true})
	else:
		# enter_room: if the party lands in a room with monsters, it meets them right away (as after
		# a teleport square), not only after the next step.
		goto("dungeon", {"keep_log": true, "enter_room": true, "msg": text})


func cast_outside(e: Dictionary) -> String:
	var c: Dictionary = party[int(e["m"])]
	if String(e["kind"]) == "potion":
		var t := most_hurt()
		if t < 0:
			return ""
		var it: Dictionary = DB.ITEMS[String(e["id"])]
		bag.remove_at(bag.find(String(e["id"])))
		var who: Dictionary = party[t]
		if it["type"] == "potion":
			var amt := roll_arr(it["heal"])
			who["hp"] = mini(int(who["max_hp"]), int(who["hp"]) + amt)
			return Lang.t("%s drikker %s og får %d liv.") % [who["name"], it["name"], amt]
		var mp := roll_arr(it["mana"])
		who["mp"] = mini(max_mp_total(who), int(who["mp"]) + mp)
		return Lang.t("%s drikker %s og får %d mana.") % [who["name"], it["name"], mp]
	var sp: Dictionary = DB.SPELLS[String(e["id"])]
	var kind := String(sp["type"])
	if anti_magic:
		return Lang.t("Antimagisk område! Her kan der ikke kastes besværgelser.")
	if not kind in ["heal_one", "heal_all", "revive", "cure_poison", "cure_disease", "levitate",
			"levitate_all", "protect", "set_sanctuary", "sanctuary", "cure_par", "cure", "resist",
			"passwall", "detect_rock", "depth", "direction", "invisible", "see_invisible", "invisible_all",
			"fate", "bind", "bind_life", "unlock"]:
		return Lang.t("%s kan kun bruges i kamp.") % sp["name"]
	if int(c["mp"]) < spell_cost(c, sp):
		return Lang.t("%s har ikke nok mana.") % c["name"]
	var power := maxi(0, mod(int(c[caster_stat(c)])))
	match kind:
		"unlock":
			# Charm of Opening only works on a magically locked chest standing here (same as
			# the chest's button). Without such a chest no magic is used.
			var ch := chest_at(depth, pos) if depth > 0 else {}
			if ch.is_empty() or not bool(ch.get("locked", false)):
				return Lang.t("%s bruges på en magisk låst kiste. Her er ingen.") % sp["name"]
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			ch["locked"] = false
			ch["unlocked"] = true
			Sound.play("MAGIC")
			return Lang.t("%s kaster %s – låsen springer op.") % [c["name"], sp["name"]]
		"heal_one":
			var t := most_hurt()
			var who: Dictionary = party[t]
			var amt := spell_amount(c, String(e["id"]))
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			who["hp"] = mini(int(who["max_hp"]), int(who["hp"]) + amt)
			return Lang.t("%s kaster %s på %s (+%d liv).") % [c["name"], sp["name"], who["name"], amt]
		"heal_all":
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			for who in alive_members():
				who["hp"] = mini(int(who["max_hp"]), int(who["hp"]) + spell_amount(c, String(e["id"])))
			return Lang.t("%s kaster %s over gruppen.") % [c["name"], sp["name"]]
		"cure_poison", "cure_disease":
			var key := "poison" if kind == "cure_poison" else "disease"
			for who in alive_members():
				if who["ail"].has(key):
					c["mp"] = int(c["mp"]) - spell_cost(c, sp)
					who["ail"].erase(key)
					return Lang.t("%s kaster %s på %s.") % [c["name"], sp["name"], who["name"]]
			return Lang.t("Ingen i gruppen har brug for det.")
		"levitate", "levitate_all", "protect":
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			var flag := "protect" if kind == "protect" else "levitate"
			var who_list := alive_members() if kind == "levitate_all" else [c]
			for who in who_list:
				who["ail"][flag] = true
				if flag == "protect":
					who["ail"]["protect"] = spell_level(c, String(e["id"])) / 2 + 1
			return Lang.t("%s kaster %s%s.") % [c["name"], sp["name"],
				Lang.t(" – gruppen svæver") if kind == "levitate_all" else ""]
		"invisible", "see_invisible", "invisible_all":
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			var flag2 := "seeinv" if kind == "see_invisible" else "invis"
			for who in (alive_members() if kind == "invisible_all" else [c]):
				who["ail"][flag2] = true
			return Lang.t("%s kaster %s.") % [c["name"], sp["name"]]
		"fate":
			# fateReroll: hits and spell points are rerolled, 1 to max.
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			rng.randi_range(0, 2)
			c["hp"] = int(rng.randf() * int(c["max_hp"])) + 1
			c["mp"] = int(rng.randf() * max_mp_total(c)) + 1
			return "Fate turns: %s now has %d hits and %d spell points." % [c["name"], c["hp"], c["mp"]]
		"bind", "bind_life":
			var ci := -1
			var cc: Array = c.get("companions", [])
			for i in cc.size():
				if int(cc[i]["hp"]) > 0 and int(cc[i].get("binding", 0)) < BIND_FOR_LIFE:
					if ci < 0 or int(cc[i].get("binding", 0)) < int(cc[ci].get("binding", 0)):
						ci = i
			if ci < 0:
				return "There are no bound companions!"
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			var comp: Dictionary = cc[ci]
			if kind == "bind_life":
				comp["binding"] = BIND_FOR_LIFE
				return "\"%s\" is now bound to you for life!" % comp_name(comp)
			var lvl := round_even(int(sp["level"]) + log((10.0 + spell_level(c, String(e["id"]))) / 5.0))
			if int(comp.get("binding", 0)) >= lvl:
				return "\"%s\" had no effect!" % sp["name"]
			comp["binding"] = lvl
			return "\"%s\" raised the Bind Level of %s to %d." % [sp["name"], comp_name(comp), lvl]
		"cure_par":
			# Only the caster themselves (MAINMOD2.BAS:925-927).
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			if is_paralyzed(c):
				c["ail"].erase("para")
				return Lang.t("%s kaster %s og kan bevæge sig igen.") % [c["name"], sp["name"]]
			return Lang.t("%s kaster %s.") % [c["name"], sp["name"]]
		"cure":
			var t2 := most_hurt()
			for i in party.size():
				var a2: Dictionary = party[i].get("ail", {})
				if party[i]["alive"] and (a2.has("poison") or a2.has("disease") or a2.has("para")):
					t2 = i
					break
			if t2 < 0:
				return Lang.t("Ingen i gruppen har brug for det.")
			var who2: Dictionary = party[t2]
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			for k in ["poison", "disease", "para"]:
				who2["ail"].erase(k)
			var amt2 := spell_amount(c, String(e["id"]))
			who2["hp"] = mini(int(who2["max_hp"]), int(who2["hp"]) + amt2)
			return Lang.t("%s kaster %s på %s (+%d liv).") % [c["name"], sp["name"], who2["name"], amt2]
		"resist":
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			var k3 := "res%d" % (int(sp.get("eff", 50)) - 50)
			c["ail"][k3] = maxi(95, int(c["ail"].get(k3, 0)))
			return Lang.t("%s kaster %s.") % [c["name"], sp["name"]]
		"depth":
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			lost_of(lost_leader())["l"] = false
			share_lost()
			return "You are on level %d." % depth
		"direction":
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			lost_of(lost_leader())["f"] = false
			share_lost()
			return "You are facing %s." % ["North", "East", "South", "West"][facing]
		"detect_rock":
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			var L := Levels.get_level(depth, DB.MAPS, level_seed(depth), DB.MAX_DEPTH)
			var q: Vector2i = pos + DIRS[facing]
			q = Vector2i(posmod(q.x, int(L["w"])), posmod(q.y, int(L["h"])))
			return "The square ahead is Rock." if not Levels.is_floor(L, q) else "The ahead square is not Rock."
		"passwall":
			# Ethereal Portal: one square ahead through the wall. If it is rock, the whole party dies.
			var L2 := Levels.get_level(depth, DB.MAPS, level_seed(depth), DB.MAX_DEPTH)
			var q2: Vector2i = pos + DIRS[facing]
			q2 = Vector2i(posmod(q2.x, int(L2["w"])), posmod(q2.y, int(L2["h"])))
			Sound.play("TELEPORT")
			if not Levels.is_floor(L2, q2):
				pos = q2
				kill_party("walking into solid rock")
				return "[color=#c00000]You walked into solid rock![/color]"
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			pos = q2
			pending_warp = true
			return Lang.t("%s kaster %s og går gennem væggen.") % [c["name"], sp["name"]]
		"set_sanctuary":
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			c["sanctuary"] = [depth, pos.x, pos.y]
			return Lang.t("%s kaster %s. Her er nu %ss helligdom.") % [c["name"], sp["name"], c["name"]]
		"sanctuary":
			var s = c.get("sanctuary", [])
			if typeof(s) != TYPE_ARRAY or s.size() < 3:
				return Lang.t("%s kaster %s, men intet sker (Sæt helligdom er ikke kastet).") % [
					c["name"], sp["name"]]
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			# The manual: the spell is very draining and ages the caster about a year.
			_age_days(c, 364)
			depth = int(s[0])
			pos = Vector2i(int(s[1]), int(s[2]))
			pending_warp = true
			return Lang.t("%s kaster %s, og gruppen føres tilbage til sin helligdom. %s er blevet et år ældre.") % [
				c["name"], sp["name"], c["name"]]
		"revive":
			var bodies := carried_bodies()
			var ccomp := carried_companion(c)
			if bodies.is_empty() and not ccomp.is_empty():
				# A carried companion: 85 + the creature's CON, at most 98; if it fails, it is gone.
				c["mp"] = int(c["mp"]) - spell_cost(c, sp)
				ccomp.erase("carried")
				if rng.randi_range(0, 99) > mini(98, 85 + int(ccomp.get("con", 10))):
					c["companions"].erase(ccomp)
					return Lang.t("%s kaster %s. Genoplivningen mislykkedes!") % [c["name"], sp["name"]]
				ccomp.erase("fell")
				ccomp["hp"] = ccomp["max_hp"] if int(sp.get("eff", 20)) == 22 else 1
				return Lang.t("%s kaster %s. Genoplivningen lykkedes!") % [c["name"], sp["name"]]
			if bodies.is_empty():
				return Lang.t("I bærer ikke på nogen døde. Saml liget op først (P).")
			c["mp"] = int(c["mp"]) - spell_cost(c, sp)
			var low := String(sp["name"]).to_lower()
			var tier := 3 if low.contains("resurrect") else (2 if low.contains("flesh") else 1)
			return Lang.t("%s kaster %s. %s") % [c["name"], sp["name"], raise_body(String(bodies[0]), tier)]
	return ""


# --- Creation as in the original -------------------------------------------------
## Everyone starts in the Nomads' guild.
func start_guild() -> String:
	return "g_nomad" if DB.GUILDS.has("g_nomad") else String(DB.GUILD_ORDER[0])


## The race's limits and number of extra points. The stats start at minimum + 5.
func race_limits(race: String) -> Dictionary:
	var r: Dictionary = DB.RACES[race]
	var lo := {}
	var hi := {}
	for k in DB.STATS:
		if r.has("min"):
			lo[k] = int(r["min"].get(k, 3))
			hi[k] = int(r["max"].get(k, 18))
		else:
			lo[k] = 5 + int(r["mods"].get(k, 0))
			hi[k] = 18 + int(r["mods"].get(k, 0))
	return {"min": lo, "max": hi, "points": int(r.get("points", 5)), "align": int(r.get("align", 7))}


## The pool at creation (CharacterCreation.Roll): 30 + the race's bonus minus what is already
## put into the base values. A stat whose max is below min + 5 gives the rest back to the pool.
func creation_pool(lim: Dictionary, base: Dictionary) -> int:
	var spent := 0
	for k in DB.STATS:
		spent += int(base[k]) - int(lim["min"][k])
	return 5 * DB.STATS.size() + int(lim["points"]) - spent


func race_allows_align(race: String, align: String) -> bool:
	return (race_limits(race)["align"] & int(ALIGN_BITS[align])) != 0



func death_text(c: Dictionary) -> String:
	var by := String(c.get("killed_by", ""))
	return "You were killed by %s." % by if by != "" else "You are Dead."


# --- Stats, equipment and records ------------------------------------------------
const FIGHTING := {"g_nomad": 7.0, "g_warrior": 12.0, "g_paladin": 10.0, "g_ninja": 10.0,
	"g_villain": 8.0, "g_seeker": 9.0, "g_thief": 6.0, "g_scavenger": 7.0, "g_mage": 5.0,
	"g_sorcerer": 5.0, "g_wizard": 5.0, "g_healer": 5.0, "warrior": 10.0, "thief": 6.0,
	"cleric": 6.0, "mage": 4.0}


## Best skill among the character's guilds: [value, guild name] (highest, not added together).
func ability(c: Dictionary, table: Dictionary) -> Array:
	var best := 0
	var from := ""
	var levels: Dictionary = c.get("guild_levels", {c["guild"]: c["level"]})
	for g in levels:
		var lv := int(c["level"]) if g == c["guild"] else int(levels[g])
		var v := roundi(float(table.get(g, 0.0)) * (lv + 4) / 10.0)
		if v > best and DB.GUILDS.has(g):
			best = v
			from = String(DB.GUILDS[g]["name"])
	return [best, from]


func magic_skill(c: Dictionary) -> int:
	var n := spells_for(c).size()
	return n + (int(c["level"]) / 2 if n > 0 else 0)


## How well you know what you wear (0..3), per slot in c["eqidl"], like the charges in
## c["eqch"]. Putting an item on or taking it off teaches you nothing about it: the original's sub0F74 does not touch
## the slot's Known (OpenDejenol DungeonWindow.EquipSelected). If the number is missing (older saved games),
## the item counts as fully identified, as before.
func worn_id_level(c: Dictionary, slot: String) -> int:
	var id := String(c.get(slot, ""))
	if id == "" or not DB.ITEMS.has(id) or not DB.ITEMS[id].get("mordor", false):
		return 3
	return clampi(int(c.get("eqidl", {}).get(slot, 3)), 0, 3)


## The name the character knows the item by: the real name from "Mostly identified".
func known_name(id: String, lvl: int) -> String:
	return String(DB.ITEMS[id]["name"]) if lvl >= 2 else label_for_level(id, lvl)


## Put what is in the slot back in the bag with its own charges and the identification
## it had when it was put on. Does not check curses; the caller does that.
func unwear(c: Dictionary, slot: String) -> void:
	var id := String(c.get(slot, ""))
	if id == "":
		return
	if DB.ITEMS.has(id):
		add_charges(c, id, int(c.get("eqch", {}).get(slot, full_charges(id))), worn_id_level(c, slot))
		c["bag"].append(id)
	c[slot] = ""
	c.get("eqch", {}).erase(slot)
	c.get("eqidl", {}).erase(slot)


## Put on an item from the character's bag. Returns a message. k is the slot in the bag when a
## specific copy is chosen; otherwise the first of its kind is taken.
func equip_item(c: Dictionary, id: String, k: int = -1) -> String:
	var pack: Array = c["bag"]
	var slot := item_slot(id)
	var i: int = k if k >= 0 and k < pack.size() and String(pack[k]) == id else pack.find(id)
	if i < 0 or slot == "":
		return Lang.t("Den kan ikke tages på.")
	if slot == "misc":
		slot = "misc1"
		for ms in ["misc1", "misc2", "misc3", "misc4"]:
			if String(c.get(ms, "")) == "":
				slot = ms
				break
	if c.get("cursed", {}).get(slot, false):
		return "Cannot unequip! Item is cursed!"
	var why := wear_refusal(c, id, slot)
	if why != "":
		return why
	# This exact copy's charges and identification come along into the slot.
	var took := remove_item_at(c, i)
	unwear(c, slot)
	c[slot] = id
	if not c.has("eqch"):
		c["eqch"] = {}
	c["eqch"][slot] = int(took[0])
	if not c.has("eqidl"):
		c["eqidl"] = {}
	c["eqidl"][slot] = int(took[1])
	c["mp"] = mini(int(c["mp"]), max_mp_total(c))
	var nm := known_name(id, int(took[1]))
	if is_cursed(id) or align_opposite(c, id):
		if not c.has("cursed"):
			c["cursed"] = {}
		c["cursed"][slot] = true
		Sound.play("YEECH")
		return Lang.t("%s er forbandet og sidder fast!") % nm
	return Lang.t("%s tager %s på.") % [c["name"], nm]


func unequip_slot(c: Dictionary, slot: String) -> String:
	if String(c.get(slot, "")) == "":
		return ""
	if c.get("cursed", {}).get(slot, false):
		return "Cannot unequip! Item is cursed!"
	var nm := known_name(String(c[slot]), worn_id_level(c, slot))
	unwear(c, slot)
	c["mp"] = mini(int(c["mp"]), max_mp_total(c))
	return Lang.t("%s tager %s af.") % [c["name"], nm]


## Numbers with a dot for thousands, for example 2.135.431.
func fmt(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = "." + t.right(3) + out
		t = t.left(t.length() - 3)
	return ("-" if n < 0 else "") + t + out


# --- Monsters in table order, mix-ups and Confinement (OpenDejenol) -----------

var _mtable: Array = []


func monster_table() -> Array:
	if _mtable.size() != DB.MONSTER_LIST.size() or (not _mtable.is_empty() and not is_same(_mtable[0], DB.MONSTER_LIST[0])):
		_mtable = DB.MONSTER_LIST.duplicate()
		_mtable.sort_custom(func(a, b): return int(a.get("ref", 0)) < int(b.get("ref", 0)))
	return _mtable


## What the party thinks the monster is (KnownAsIndex, MONSMOD.BAS:1888-1946). The leader's ID skill
## against Log(guild level) × (level + 1); the miss gives another monster of the same subtype.
func known_as(m: Dictionary, reader: Dictionary) -> String:
	var real := String(m["name"])
	if int(m.get("sub", -1)) < 0 or reader.is_empty():
		return real
	var gl := maxi(1, int(m.get("glvl", 1)))
	var fl := maxi(1, int(m.get("found", 1)))
	var bar := clampf(50.0 + (id_skill(reader) - log(float(gl)) * (fl + 1)) * 10.0, 5.0, 95.0)
	var roll := int(rng.randf() * 100) + 1
	var kin := []
	var me := 0
	for t in monster_table():
		if int(t.get("sub", -2)) == int(m["sub"]):
			if String(t["name"]) == real:
				me = kin.size()
			kin.append(t)
	if not (roll > bar and kin.size() > 1):
		return real
	var spread := round_even(rng.randf() * (log(float(fl)) + 2.5))
	for tried in 100:
		var up := int(rng.randf() * 100) + 1 < bar
		var step := int(rng.randf() * (spread + 1.5))
		var k := me + step if up else me - step
		if k >= 0 and k < kin.size() and int(kin[k].get("mtype", -1)) == int(m.get("mtype", -1)):
			return String(kin[k]["name"])
	return real


## The chance per four seconds of seeing what it really is (RenameChance): 10-90 %.
func rename_chance(c: Dictionary) -> int:
	var sk := id_skill(c) * (0.75 if in_fog else 1.0)
	return clampi(int(sk + 20.0), 10, 90)


## In fog: the chance of seeing what the group is at all (RecogniseChance): 5-80 %.
func recognise_chance(c: Dictionary) -> int:
	var sk := id_skill(c) * (1.0 if in_fog else 1.25)
	return clampi(int(sk + 20.0), 5, 80)


func monster_group_name(m: Dictionary) -> String:
	var t := int(m.get("mtype", 0))
	if t < 0 or t >= MONSTER_GROUP_NAMES.size():
		return "Monster"
	return MONSTER_GROUP_NAMES_DA[t] if Lang.lang() == "da" else MONSTER_GROUP_NAMES[t]


## fn33A6: what a creature is basically worth. Matches all seven prices from the original
## (Kobold 49,216, Clean-Up 272,431 etc.) with two on the shelf.
func creature_value(m: Dictionary) -> float:
	var v := 500.0 * int(m.get("matk", 0)) + 500.0 * int(m.get("mdef", 0)) + 250.0 * int(m.get("hp_avg", 1))
	var st := int(m.get("strraw", m.get("str", 10))) + int(m.get("dex", 10))
	v = _cur(v * log(float(maxi(1, st))))
	var gl := int(m.get("glvl0", m.get("glvl", 1)))
	v = _cur(v * log(gl + 1.0))
	var af := int(m.get("aflags", 0))
	for pr in [[3, 3250], [4, 3250], [5, 2050], [6, 2050], [8, 1500], [10, 1500], [11, 500]]:
		if af & (1 << int(pr[0])):
			v += int(pr[1]) * gl + 1
	var sf := int(m.get("sflags", 0))
	if sf > 0:
		for pr in [[0, 5250], [1, 3250], [2, 4250], [3, 3250], [4, 5250], [5, 5250], [6, 4250]]:
			if sf & (1 << int(pr[0])):
				v += int(pr[1]) * gl + 1
	var res: Array = m.get("resraw", m.get("resist", []))
	for r in mini(11, res.size()):
		if int(res[r]) > 0:
			v += 500.0 * int(res[r])
	if int(m.get("hp_avg", 0)) == 1:
		v = 1.0
	return v


func _cur(x: float) -> float:
	return round_even(x * 10000.0) / 10000.0


const ALIGN_LETTER := ["g", "n", "e"]


func pen_key(m: Dictionary, a: String) -> String:
	return "%d:%s" % [int(m.get("ref", 0)), a]


func pen_count(m: Dictionary, a: String) -> int:
	ensure_pens()
	return int(pens.get(pen_key(m, a), 0))


## sub054E: a new world starts with ten creatures, two of each, at their own alignment: the first two
## Humanoids, Animals, Insects and Thieves, the first Clean-Up and the first Undead.
func ensure_pens() -> void:
	if not pens.is_empty() or not DB.mordor_loaded:
		return
	var table := monster_table()
	var first := {}
	var cr := class_ranges(table)
	for t in cr.size():
		if int(cr[t][0]) >= 0:
			first[t] = int(cr[t][0])
	var picked := []
	for k in [0, 7, 8, 14]:
		if first.has(k):
			picked.append(int(first[k]))
			picked.append(int(first[k]) + 1)
	for k in [1, 9]:
		if first.has(k):
			picked.append(int(first[k]))
	for i in picked:
		if i >= 0 and i < table.size():
			var m: Dictionary = table[i]
			pens[pen_key(m, ALIGN_LETTER[clampi(int(m.get("align", 1)), 0, 2)])] = 2
	if pens.is_empty():
		pens["none"] = 0


## modItemCost (FRMCITYC.BAS:620-641): 1.5 × the value / (Log(stock) + 1.15). None in stock: 0.
func pen_buy_price(m: Dictionary, a: String) -> int:
	var v := maxf(10.0, creature_value(m))
	var n := pen_count(m, a)
	if n <= 0:
		return 0
	return round_even(1.5 * v / (log(float(mini(n - 1, 9) + 1)) + 1.15))


## fn33FA: 0.9 × the value / (stock + 1.15) / (ID step + 1).
func pen_sell_price(m: Dictionary, a: String, idl: int = 0) -> int:
	var n := pen_count(m, a)
	if n == 0:
		for x in ALIGN_LETTER:
			if pen_count(m, x) > 0:
				n = 1
				break
	n = mini(n, 9)
	return maxi(0, round_even(0.9 * creature_value(m) / (n + 1.15) / (idl + 1)))


## Realign (FRMCITYC.BAS:242-274): 0.72 × the value, double from G to E.
func pen_realign_price(m: Dictionary, from: String, to: String) -> int:
	var far := absi(ALIGN_LETTER.find(from) - ALIGN_LETTER.find(to)) > 1
	return round_even(0.72 * creature_value(m) * (2.0 if far else 1.0))


func pen_take(m: Dictionary, a: String) -> void:
	if int(m.get("found0", m.get("found", 1))) > 0:
		pens[pen_key(m, a)] = maxi(0, pen_count(m, a) - 1)


func pen_put(m: Dictionary, a: String) -> void:
	if int(m.get("found0", m.get("found", 1))) > 0:
		pens[pen_key(m, a)] = mini(9, pen_count(m, a) + 1)


## mdrReplenishCStore: others buy and sell creatures while you rest (like the store).
func replenish_pens(days: int) -> void:
	ensure_pens()
	var table := monster_table()
	if table.is_empty():
		return
	var by_kind := {}
	var kinds := 0
	for m in table:
		var t := int(m.get("mtype", 0))
		if not by_kind.has(t):
			by_kind[t] = []
		by_kind[t].append(m)
		kinds = maxi(kinds, t + 1)
	var deepest := 1
	for c in roster.values():
		deepest = maxi(deepest, int(c.get("deepest", 1)))
	deepest = clampi(deepest, 1, 14)
	var chance := clampf(float(days), 1.0, 50.0)
	var l0288 := 0
	for guard in 500:
		if rng.randf() * 100.0 > chance:
			break
		var adding := rng.randf() * 100.0 < 60.0
		var roll := int(floorf(rng.randf() * 100.0)) + 1
		var fl := 0
		for f in range(1, deepest + 1):
			if roll < 100.0 - (f / float(deepest + 1)) * 100.0:
				fl = f
			else:
				break
		fl = clampi(fl, 1, deepest)
		for tries in 100:
			var kind := round_even(rng.randf() * kinds)
			if not by_kind.has(kind):
				continue
			var run := []
			var total := 0
			for m in by_kind[kind]:
				if int(m.get("found0", m.get("found", 1))) <= fl:
					run.append(m)
					total += int(m.get("mchance", 0))
			if run.is_empty() or total <= 0:
				continue
			var pick := rng.randf() * 100.0
			var acc := 0.0
			var chosen: Dictionary = {}
			for m in run:
				acc += int(m.get("mchance", 0)) / float(total) * 100.0
				if pick <= acc:
					chosen = m
					break
			if chosen.is_empty() or int(chosen.get("found0", 1)) <= 0:
				continue
			if adding:
				if pen_count(chosen, ALIGN_LETTER[l0288 % 3]) < 9:
					var own: String = ALIGN_LETTER[clampi(int(chosen.get("align", 1)), 0, 2)]
					pens[pen_key(chosen, own)] = pen_count(chosen, own) + 1
				break
			l0288 = 0
			if pen_count(chosen, "g") <= 0:
				continue
			var have := []
			for x in ALIGN_LETTER:
				if pen_count(chosen, x) > 0:
					have.append(x)
			var x2: String = have[rng.randi_range(0, have.size() - 1)]
			l0288 = ALIGN_LETTER.find(x2)
			pen_take(chosen, x2)
			break


# --- Movement spells (MAINMOD2.BAS via OpenDejenol) ---------------------

## mdrcharTeleport: right/forward relative to where you are looking; the edges wrap around.
## Returns [x, y, level].
func teleport_target(right: int, fwd: int, down: int, w: int, h: int) -> Array:
	var x := pos.x
	var y := pos.y
	match facing:
		0:
			x += right
			y -= fwd
		1:
			x += fwd
			y += right
		2:
			x -= right
			y += fwd
		_:
			x -= fwd
			y -= right
	x = posmod(x, w)
	y = posmod(y, h)
	return [x, y, maxi(0, depth + clampi(down, -3, 3))]


## The whole party dies (rock, or fell from the sky above town).
func kill_party(cause: String) -> void:
	for c in alive_members():
		if cause.contains("rock"):
			c["in_rock"] = true
		c["hp"] = 0
		c["alive"] = false
		c["killed_by"] = cause


## Teleport (right, forward, down, at most 3) and Displacement (right, forward). Rock kills the whole
## party; above town you fall down and die. Returns the text.
func cast_teleport(e: Dictionary, right: int, fwd: int, down: int) -> String:
	var c: Dictionary = party[int(e["m"])]
	var sp: Dictionary = DB.SPELLS[String(e["id"])]
	if int(c["mp"]) < spell_cost(c, sp):
		return Lang.t("%s har ikke nok mana.") % c["name"]
	if String(sp["type"]) != "teleport":
		down = 0
	var L := Levels.get_level(depth, DB.MAPS, level_seed(depth), DB.MAX_DEPTH)
	var to := teleport_target(right, fwd, down, int(L["w"]), int(L["h"]))
	Sound.play("TELEPORT")
	if int(to[2]) <= 0:
		kill_party("falling from the sky")
		return "[color=#c00000]You teleported into the sky above the city and fell to your death![/color]"
	if int(to[2]) > DB.MAX_DEPTH:
		kill_party("teleporting into solid rock")
		return "[color=#c00000]You teleported into solid rock![/color]"
	var L2 := Levels.get_level(int(to[2]), DB.MAPS, level_seed(int(to[2])), DB.MAX_DEPTH)
	var p2 := Vector2i(int(to[0]), int(to[1]))
	if not Levels.is_floor(L2, p2):
		depth = int(to[2])
		pos = p2
		kill_party("teleporting into solid rock")
		return "[color=#c00000]You teleported into solid rock![/color]"
	c["mp"] = int(c["mp"]) - spell_cost(c, sp)
	depth = int(to[2])
	pos = p2
	pending_warp = true
	return Lang.t("%s kaster %s.") % [c["name"], sp["name"]]


# --- Companions: binding, mood and identification (CompanionMood / CompanionTurn) ---------

const BIND_MAX := 12
const BIND_STEP := 4
const BIND_FOR_LIFE := 100
const FREE_WILL := -10


func comp_name(comp: Dictionary) -> String:
	if int(comp.get("idl", 0)) > 0:
		return monster_group_name(comp)
	return String(comp["name"])


## fn1272: how well you know a tamed creature: 0 fully, 3 almost nothing.
func creature_id_level(c: Dictionary, m: Dictionary) -> int:
	if c.is_empty():
		return 0
	var diff := round_even((30 + int(m.get("found", 1))) * log((int(m.get("glvl", 1)) + 5) / 10.0 + 1.0))
	var gap := round_even(id_skill(c) - diff)
	if gap >= 0:
		return 0
	if gap <= -15:
		return 3
	return 2 if gap <= -5 else 1


## Make a monster a companion with binding and ID level.
func make_companion(m: Dictionary, binding: int, idl: int) -> Dictionary:
	var comp := m.duplicate(true)
	comp.erase("color")
	comp.erase("shown")
	comp.erase("fogged")
	comp.erase("was_comp")
	comp["alive"] = true
	comp["binding"] = binding
	comp["idl"] = idl
	# The library: a new companion can be studied (FileCompanion).
	lib_file_companion(active_char(), comp)
	return comp


func bind_cost(comp: Dictionary) -> int:
	var cur := int(comp.get("binding", 0))
	var a := absi(cur)
	var f := BIND_MAX - a if a + BIND_STEP > BIND_MAX else a + BIND_STEP
	return round_even(float(comp.get("glvl", 1)) * 1237.0 * f * cur / 4.0)


func bind_describe(comp: Dictionary) -> String:
	var b := int(comp.get("binding", 0))
	if b >= BIND_FOR_LIFE:
		return "Bound for Life"
	var ch := leave_chance(comp)
	var strength := "Very Weakly"
	if ch == 0:
		strength = "Completely"
	elif ch <= 3:
		strength = "Excellently"
	elif ch <= 10:
		strength = "Fairly"
	elif ch <= 15:
		strength = "Marginally"
	elif ch <= 20:
		strength = "Weakly"
	return strength + (" content" if b < 0 else " bound")


func _comp_leader() -> Dictionary:
	return party[0] if not party.is_empty() else {}


## Binding.ChanceToLeave (MONSMOD.BAS:2058).
func leave_chance(comp: Dictionary, owner: Dictionary = {}) -> float:
	var b := int(comp.get("binding", 0))
	if b >= BIND_FOR_LIFE:
		return 0.0
	var who := owner if not owner.is_empty() else _comp_leader()
	var top := highest_guild_level(who) if not who.is_empty() else 1
	var cha := int(who.get("cha", 10))
	var bound := float(round_even(absi(b) * 4.5))
	var mon := log(int(comp.get("glvl", 1)) + 1.0) * 6.0
	var x := mon * 4.0 - (bound * 2.0 + log(top / 10.0 + 1.0) * 4.0)
	x -= cha / 2.0
	x = x / 200.0 * 100.0
	x += float(int(comp["max_hp"]) - int(comp["hp"])) / maxi(1, int(comp["max_hp"])) * 15.0
	x /= 2.0
	return clampf(x, 0.0, 90.0)


## The original has room for four groups of monsters on a square; a companion that turns needs one.
const MAX_FOE_GROUPS := 4


## The creature's own alignment (0 good, 1 neutral, 2 evil), not the companion's, which can be
## changed in Confinement.
func _creature_align(comp: Dictionary) -> int:
	var ref := int(comp.get("ref", -1))
	if ref >= 0:
		for d in DB.MONSTER_LIST:
			if int(d.get("ref", -1)) == ref:
				return clampi(int(d.get("align", 1)), 0, 2)
	return clampi(int(comp.get("align", 1)), 0, 2)


## monCheckCompAttack (fn0B6C, MONSMOD.BAS:524-600 via OpenDejenol CompanionTurn.Check): does a
## companion that is let go turn on the party? forced = the player attacks it, so it always does.
## fight = the monsters on the square. Returns {"foe", "refused", "msg"}: foe is the companion as a
## hostile monster (empty = it did not turn), refused = it will not join these monsters and stays.
## The caller takes the companion off its owner.
func companion_check(who: Dictionary, comp: Dictionary, fight: Array, forced: bool) -> Dictionary:
	var out := {"foe": {}, "refused": false, "msg": ""}
	if int(comp["hp"]) <= 0 or (int(comp.get("binding", 0)) <= 0 and not forced):
		return out
	var mine := int(ALIGN_INDEX.get(String(who.get("align", "neutral")), 1))
	var theirs := _creature_align(comp)
	var turns := forced or absi(theirs - mine) > 1
	if theirs == 2 and rng.randf() * 100.0 < 75.0:
		turns = true
	if theirs == 1 and rng.randf() * 100.0 < 15.0:
		turns = true
	var groups := {}
	for fm in fight:
		if not fm["alive"]:
			continue
		if groups.is_empty() and absi(clampi(int(fm.get("align", 1)), 0, 2) - theirs) > 1:
			out["refused"] = true
			out["msg"] = "Your companion refuses to join the current monsters!"
			return out
		groups[int(fm.get("grp", 0))] = true
	if not turns:
		return out
	if groups.size() >= MAX_FOE_GROUPS:
		if forced:
			out["refused"] = true
			out["msg"] = "There are too many monsters here already!"
		return out
	var foe := comp.duplicate(true)
	foe["alive"] = true
	foe["shown"] = comp_name(comp)
	foe["engaged"] = true
	foe["was_comp"] = true   # you know what it is: not identified anew when the fight starts
	out["foe"] = foe
	out["msg"] = "[color=#b00000]%s[/color]" % (("You've attacked %s!" if forced else "%s has turned on you!") % comp_name(comp))
	return out


## sub0C00: every tick the binding may slip, and the companion may leave, or turn on you.
## fight = the monsters on the square (empty without combat). Returns {"msgs", "turned"}.
func companion_drift(fight: Array, owner: Dictionary = {}) -> Dictionary:
	var out := {"msgs": [], "turned": []}
	var who := owner if not owner.is_empty() else _comp_leader()
	if who.is_empty():
		return out
	var comps: Array = who.get("companions", [])
	var i := 0
	while i < comps.size():
		var comp: Dictionary = comps[i]
		if not comp.has("binding"):
			comp["binding"] = FREE_WILL if bool(comp.get("free", false)) else mini(10, 5 + int(comp.get("found", 1)))
		var b := int(comp.get("binding", 0))
		if int(comp["hp"]) <= 0 or b >= BIND_FOR_LIFE:
			i += 1
			continue
		var drift := 0.0
		if b < 0:
			drift = maxf(0.5, float(int(comp["max_hp"]) - int(comp["hp"])) / maxi(1, int(comp["max_hp"])) * 15.0)
		else:
			drift = maxf(1.0, int(comp.get("glvl", 1)) / log(3.0) * 2.0
				- highest_guild_level(who) / log(12.0) * absf(b / 2.0))
		if rng.randf() * 200.0 < drift:
			b += -1 if b > 0 else 1
			comp["binding"] = b
			out["msgs"].append(("%s has broken a level of binding!" if b >= 0 else "%s is becoming restless!") % comp_name(comp))
		var leaving := rng.randf() * 200.0 < leave_chance(comp, who) or b == 0
		if not leaving:
			i += 1
			continue
		# fn0B6C: does it turn on the party instead of just leaving?
		var res := companion_check(who, comp, fight + out["turned"], false)
		if String(res["msg"]) != "":
			out["msgs"].append(res["msg"])
		if res["refused"]:
			i += 1
			continue
		if not res["foe"].is_empty():
			comps.remove_at(i)
			res["foe"]["grp"] = MAX_FOE_GROUPS + out["turned"].size()   # its own group; add_foes gives it a place
			out["turned"].append(res["foe"])
			continue
		out["msgs"].append("%s Left!" % comp_name(comp))
		comps.remove_at(i)
	return out


# --- Soul Search and Retrieve Soul ------------------------------------------------

## Who can be found: everyone in the roster other than the caster.
func soul_names(caster: Dictionary, fetch: bool) -> Array:
	var out := []
	for nm in roster:
		if nm == String(caster["name"]):
			continue
		var o: Dictionary = roster[nm]
		if fetch:
			# Only a body in the rock on this level.
			if o["alive"] or not bool(o.get("in_rock", false)) or int(o["loc"][0]) != depth or in_party(nm) or is_carried(nm):
				continue
		out.append(nm)
	return out


func soul_search(e: Dictionary, nm: String) -> String:
	var c: Dictionary = party[int(e["m"])]
	var sp: Dictionary = DB.SPELLS[String(e["id"])]
	if int(c["mp"]) < spell_cost(c, sp):
		return Lang.t("%s har ikke nok mana.") % c["name"]
	c["mp"] = int(c["mp"]) - spell_cost(c, sp)
	var tl: Array = roster[nm]["loc"]
	var td := int(tl[0])
	var tx := int(tl[1])
	var ty := int(tl[2])
	if in_party(nm):
		td = depth
		tx = pos.x
		ty = pos.y
	if String(sp["type"]) == "retrieve_soul":
		if td != depth:
			return "\"%s\" is not within reach from here!" % nm
		roster[nm]["loc"] = [depth, pos.x, pos.y, facing]
		roster[nm].erase("in_rock")
		save_roster()
		return "Fetch of \"%s\" was successful!" % nm
	if absi(td - depth) > 3:
		return "\"%s\" is too far away to locate." % nm
	if td == 0:
		return "\"%s\" is in the city." % nm
	var dx := tx - pos.x
	var dy := ty - pos.y
	var rf: Array = [[dx, -dy], [dy, dx], [-dx, dy], [-dy, -dx]][facing]
	var gap := ",  and down " if facing == 0 else ", and down "
	return "\"%s\" is right %d, forward %d%s%d." % [nm, rf[0], rf[1], gap, td - depth]


# --- Charges, using items and Combine Items (ItemUse / Combining via OpenDejenol) -----------
# Each item in the bag has its own charges: c["chg"][id] is a list, one per copy in
# the bag (in order), and c["eqch"][slot] for what you wear.

var item_level_override := 0
var _item_casting := false


func full_charges(id: String) -> int:
	return int(DB.ITEMS[id].get("charges", 0)) if DB.ITEMS.has(id) else 0


const CHG_KEY := {"bag": "chg", "bank_items": "bchg"}
## The identification per copy (0 Barely … 3 Completely), like the charges.
const IDL_KEY := {"bag": "idl", "bank_items": "bidl"}


func _inst_list(c: Dictionary, id: String, where: String, ident: bool) -> Array:
	var ck: String = IDL_KEY[where] if ident else CHG_KEY[where]
	if not c.has(ck):
		c[ck] = {}
	var n := 0
	for x in c.get(where, []):
		if String(x) == id:
			n += 1
	var lst: Array = c[ck].get(id, [])
	while lst.size() > n:
		lst.pop_back()
	while lst.size() < n:
		lst.append(id_level(id) if ident else full_charges(id))
	if n == 0:
		c[ck].erase(id)
	else:
		c[ck][id] = lst
	return lst


func _chg_list(c: Dictionary, id: String, where: String = "bag") -> Array:
	return _inst_list(c, id, where, false)


func _occ(arr: Array, k: int) -> int:
	var id := String(arr[k])
	var occ := 0
	for j in k:
		if String(arr[j]) == id:
			occ += 1
	return occ


## Move the copy in slot k from one container to another, with its own charges and
## identification (the bag, the bank, or another character's bag).
func move_item(src: Dictionary, src_key: String, k: int, dst: Dictionary, dst_key: String) -> void:
	var arr: Array = src[src_key]
	if k < 0 or k >= arr.size():
		return
	var id := String(arr[k])
	var occ := _occ(arr, k)
	var vals := []
	for ident in [false, true]:
		var lst := _inst_list(src, id, src_key, ident)
		var v = lst[occ] if occ < lst.size() else (id_level(id) if ident else full_charges(id))
		if occ < lst.size():
			lst.remove_at(occ)
		vals.append(int(v))
	arr.remove_at(k)
	_inst_list(src, id, src_key, false)
	_inst_list(src, id, src_key, true)
	# Put the item in first and then set its values in the last place. (Before, the list was made while
	# there were 0 of the item, and then it was not saved: ID and charges were lost, for example in the bank.)
	dst[dst_key].append(id)
	var dl := _inst_list(dst, id, dst_key, false)
	dl[dl.size() - 1] = vals[0]
	var di := _inst_list(dst, id, dst_key, true)
	di[di.size() - 1] = vals[1]


## The charges in the bag's slot k.
func charges_at(c: Dictionary, k: int, where: String = "bag") -> int:
	var pack: Array = c.get(where, [])
	if k < 0 or k >= pack.size():
		return 0
	var id := String(pack[k])
	var lst := _inst_list(c, id, where, false)
	var occ := _occ(pack, k)
	return int(lst[occ]) if occ < lst.size() else full_charges(id)


func set_charges_at(c: Dictionary, k: int, n: int, where: String = "bag") -> void:
	var pack: Array = c.get(where, [])
	if k < 0 or k >= pack.size():
		return
	var lst := _inst_list(c, String(pack[k]), where, false)
	var occ := _occ(pack, k)
	if occ < lst.size():
		lst[occ] = n


## The identification of the copy in slot k.
func id_level_at(c: Dictionary, k: int, where: String = "bag") -> int:
	var pack: Array = c.get(where, [])
	if k < 0 or k >= pack.size():
		return 3
	var id := String(pack[k])
	if not DB.ITEMS.has(id) or not DB.ITEMS[id].get("mordor", false):
		return 3
	var lst := _inst_list(c, id, where, true)
	var occ := _occ(pack, k)
	return clampi(int(lst[occ]) if occ < lst.size() else id_level(id), 0, 3)


func set_id_level_at(c: Dictionary, k: int, lvl: int, where: String = "bag") -> void:
	var pack: Array = c.get(where, [])
	if k < 0 or k >= pack.size():
		return
	var lst := _inst_list(c, String(pack[k]), where, true)
	var occ := _occ(pack, k)
	if occ < lst.size():
		lst[occ] = clampi(lvl, 0, 3)
	# The library remembers the best you have known the item.
	learn_item(String(pack[k]), lvl)
	lib_file_item(c, String(pack[k]), lvl)


## The name in slot k, by how well this exact copy is identified.
func item_label_at(c: Dictionary, k: int, where: String = "bag") -> String:
	var id := String(c[where][k])
	return label_for_level(id, id_level_at(c, k, where)) + charge_suffix(c, k, where)


func label_for_level(item_id: String, lvl: int) -> String:
	if lvl >= 3:
		return item_desc(item_id)
	var it: Dictionary = DB.ITEMS[item_id]
	if lvl == 2:
		return String(it["name"])
	var t := int(it.get("itype", -1))
	if t < 0 or t >= ITEM_TYPE_NAMES.size():
		return Lang.t("Ukendt %s") % String(it.get("kind", "ting")).to_lower()
	var da := Lang.lang() == "da"
	if lvl == 1:
		return ITEM_TYPE_NAMES_DA[t] if da else ITEM_TYPE_NAMES[t]
	return ITEM_DESC_NAMES_DA[ITEM_TYPE_DESC[t]] if da else ITEM_DESC_NAMES[ITEM_TYPE_DESC[t]]


var _last_taken_idl := 3


## A copy leaves the bag (the first): its charges. The identification is saved in _last_taken_idl.
func take_charges(c: Dictionary, id: String) -> int:
	var lst := _inst_list(c, id, "bag", false)
	var il := _inst_list(c, id, "bag", true)
	_last_taken_idl = int(il.pop_front()) if not il.is_empty() else id_level(id)
	return int(lst.pop_front()) if not lst.is_empty() else full_charges(id)


## Called right BEFORE a copy is put in the bag. idl < 0 = what you already know about the item.
func add_charges(c: Dictionary, id: String, n: int, idl: int = -1) -> void:
	var lst := _inst_list(c, id, "bag", false)
	lst.append(n)
	c[CHG_KEY["bag"]][id] = lst
	var il := _inst_list(c, id, "bag", true)
	il.append(id_level(id) if idl < 0 else idl)
	c[IDL_KEY["bag"]][id] = il


func charge_suffix(c: Dictionary, k: int, where: String = "bag") -> String:
	var id := String(c[where][k])
	if full_charges(id) <= 0 or id_level_at(c, k, where) < 3:
		return ""
	return " [%d]" % charges_at(c, k, where)


## Guild items (crests) are recharged when you come to town.
func recharge_guild_items(c: Dictionary) -> void:
	for id in c.get("chg", {}).keys():
		if DB.ITEMS.has(id) and int(DB.ITEMS[id].get("special", 0)) >= 500:
			var lst: Array = c["chg"][id]
			for j in lst.size():
				lst[j] = maxi(int(lst[j]), full_charges(id))
	for slot in c.get("eqch", {}).keys():
		var eid := String(c.get(slot, ""))
		if eid != "" and DB.ITEMS.has(eid) and int(DB.ITEMS[eid].get("special", 0)) >= 500:
			c["eqch"][slot] = maxi(int(c["eqch"][slot]), full_charges(eid))


var _spell_by_rec := {}


## The item's spell: SpellIndex points to record SpellIndex + 1 in MDATA2.
func item_spell(id: String) -> String:
	var idx := int(DB.ITEMS[id].get("spellidx", 0))
	if idx <= 0:
		return ""
	if _spell_by_rec.is_empty():
		for sid in DB.SPELLS:
			_spell_by_rec[int(DB.SPELLS[sid].get("rec", -1))] = sid
	return String(_spell_by_rec.get(idx + 1, ""))


func item_cast_level(c: Dictionary, id: String) -> int:
	var l := int(DB.ITEMS[id].get("spelllvl", 0))
	return l if l > 0 else spell_level_of_level(int(c["level"]))


## Items from 1-22, 29 and 32-34 must be worn to work.
func must_equip_to_use(id: String) -> bool:
	var t := int(DB.ITEMS[id].get("itype", -1))
	return (t >= 1 and t <= 22) or t in [29, 32, 33, 34]


func consumed_when_empty(id: String) -> bool:
	var t := int(DB.ITEMS[id].get("itype", -1))
	return (t >= 23 and t <= 28) or t in [30, 31]


## The slot in the bag for the copy that is meant: k if the item is still there, otherwise the
## first copy (the bag may have shifted since the order was given). -1 = does not exist.
func bag_index(c: Dictionary, id: String, k: int = -1) -> int:
	var pack: Array = c.get("bag", [])
	if k >= 0 and k < pack.size() and String(pack[k]) == id:
		return k
	return pack.find(id)


## Can the item be used? "" = yes. slot is the equipment slot if it is worn; k is the slot in
## the bag for that exact copy (otherwise the first).
func item_use_problem(c: Dictionary, id: String, slot: String, k: int = -1) -> String:
	var it: Dictionary = DB.ITEMS[id]
	if int(it.get("special", 0)) < 0:
		return "%s, the Item doesn't appear to do much of anything." % c["name"]
	if full_charges(id) <= 0:
		return "\"%s\", the Item doesn't appear to do much of anything." % c["name"]
	var ch := int(c.get("eqch", {}).get(slot, 0)) if slot != "" else charges_at(c, bag_index(c, id, k))
	if ch <= 0:
		return "\"%s\", the Item is out of charges!" % c["name"]
	# fn11B6 without hands (ItemUse.cs:113): you can drink a drink with full hands.
	var why := equip_problem(c, id, "", slot)
	if why != "":
		return why
	if item_spell(id) != "":
		var a := item_align(id)
		if a != "u" and a != String(c.get("align", "neutral")).left(1):
			return "Nothing Happens."
		if must_equip_to_use(id) and slot == "":
			return "Item must be Equipped to use!"
	return ""


## A charge is used on the exact copy that was used (k = the slot in the bag; otherwise the
## first). Before, the charge always came from the first copy of the same kind.
func spend_charge(c: Dictionary, id: String, slot: String, k: int = -1) -> String:
	if slot != "":
		c["eqch"][slot] = maxi(0, int(c["eqch"].get(slot, full_charges(id))) - 1)
		return ""
	var i := bag_index(c, id, k)
	if i < 0:
		return ""
	var left := charges_at(c, i) - 1
	set_charges_at(c, i, left)
	if left <= 0 and consumed_when_empty(id):
		remove_item_at(c, i)
		return " " + Lang.msg("The %s is used up." % DB.ITEMS[id]["name"])
	return ""


## Cast the item's spell without using spell points, at the item's level. f does the actual
## cast and returns the text. A charge is used when the spell was actually cast.
func item_cast(e: Dictionary, f: Callable) -> String:
	var c: Dictionary = party[int(e["m"])]
	var sid := String(e["id"])
	var sp: Dictionary = DB.SPELLS[sid]
	item_level_override = int(e.get("lvl", 0))
	_item_casting = true
	var cost := spell_cost(c, sp)
	var saved := int(c["mp"])
	c["mp"] = saved + cost
	var t := String(f.call())
	var spent := int(c["mp"]) < saved + cost
	if String(sp.get("type", "")) != "fate":
		c["mp"] = saved
	item_level_override = 0
	_item_casting = false
	if spent and e.has("item"):
		t += spend_charge(c, String(e["item"]), String(e.get("slot", "")), int(e.get("k", -1)))
	return t


## Several messages on one line: each sentence is translated separately before they are put together
## (otherwise the Danish translation cannot recognise them).
func join_msgs(lines: Array) -> String:
	var out := []
	for l in lines:
		if String(l) != "":
			out.append(Lang.msg(String(l)))
	return " ".join(out)


## Special items without a spell: 1 stats, 11 +50 SP, 12 +200 SP, 13/14 younger.
func use_special(c: Dictionary, id: String, slot: String, k: int = -1) -> String:
	var it: Dictionary = DB.ITEMS[id]
	var sp := int(it.get("special", 0))
	if sp <= 0 or sp >= 500:
		return "\"%s\", the Item doesn't appear to do much of anything." % c["name"]
	var reversed := false
	var a := item_align(id)
	if a != "u":
		var mine := String(c.get("align", "neutral")).left(1)
		if a != mine:
			if absi(["g", "n", "e"].find(a) - ["g", "n", "e"].find(mine)) == 1:
				# The charge is already used (sub1149 runs first, ItemUse.ApplySpecial).
				spend_charge(c, id, slot, k)
				return "Nothing Happens."
			reversed = true
	Sound.play("MAGIC")
	var lines := []
	var stats := sp == 1 or sp == 13 or sp == 14
	match sp:
		11:
			if not reversed:
				c["mp"] = int(c["mp"]) + 50
		12:
			if not reversed:
				c["mp"] = int(c["mp"]) + 200
		13, 14:
			if not reversed:
				var years := 1 if sp == 13 else 10
				var days := age_in_days(c) - years * 365
				if days < 16 * 365:
					lines.append("You cannot get any younger.")
				else:
					c["age"] = int(c.get("age", 18)) - years
					lines.append("You are now %s younger." % ("one year" if sp == 13 else "ten years"))
	if stats:
		var lim := race_limits(String(c["race"]))
		var mods: Dictionary = it.get("mods", {})
		for st in mods:
			var m := int(mods[st])
			var ceiling := int(lim["max"].get(st, 18)) + 5
			if reversed and m > 0:
				m = -m
			c[st] = mini(ceiling, int(c[st]) + m)
			c[st] = maxi(int(lim["min"].get(st, 3)), int(c[st]))
			lines.append("\"%s\" had %s %s %s by %d." % [c["name"], "his" if String(c.get("gender", "m")) == "m" else "her",
				Lang.t(DB.STAT_NAMES[st]), "increased" if m > 0 else "decreased", absi(m)])
		if int(it.get("itype", -1)) == 25:
			_age_days(c, 28)
			lines.append(age_text(28))
	lines.append(spend_charge(c, id, slot, k).strip_edges())
	return join_msgs(lines).strip_edges()


## Combine Items (FRMCTYS.BAS:647-678): all copies of the same item are poured together into the first.
func combine_items(c: Dictionary, id: String) -> String:
	for k in c["bag"].size():
		if String(c["bag"][k]) == id and id_level_at(c, k) < 3:
			return "Item #%d Not Completely Identified!" % (k + 1)
	var t := int(DB.ITEMS[id].get("itype", -1))
	if not t in [23, 24, 25, 26, 27, 28, 30, 31]:
		return "Item Class cannot be Combined!"
	var pack: Array = c["bag"]
	var slots := []
	for k in pack.size():
		if String(pack[k]) == id:
			slots.append(k)
	if slots.size() < 2:
		return ""
	var lst := _chg_list(c, id)
	var total := 0
	for v in lst:
		total += int(v)
	var lines := []
	for j in range(1, slots.size()):
		lines.append("STORE: Item #%d combined to Item #%d." % [int(slots[j]) + 1, int(slots[0]) + 1])
	for j in range(slots.size() - 1, 0, -1):
		pack.remove_at(int(slots[j]))
	c["chg"][id] = [total]
	c["idl"][id] = [3]
	return "\n".join(lines)


# --- The group's attack in the original's order (MonsterAttack.GroupAttacks) -------------------

func _ae_damage(ml: int, tlvl: int, div: float) -> int:
	var l := ml + 1
	var r := int(floorf(((log(float(l)) + l / 15.0) / log(1.08) - tlvl / div) + 1.0))
	return _vb_int((floorf((rng.randf() * r + 1.0) / 2.0) + r / 2.0) * 0.7)


## SpecialHits.Raw: breath uses a quarter of the range, acid and electricity half.
func special_raw(breath: bool, attacker_lvl: int, target_lvl: int) -> int:
	var a := attacker_lvl + 1.0
	var r := int(floorf((log(a) + a / 15.0) / log(1.08) - target_lvl / 10.0 + 1.0))
	var share := r / 4.0 if breath else r / 2.0
	return _vb_int((floorf((rng.randf() * r + 1.0) / 2.0) + share) * 0.7)


func special_after_res(dmg: int, res: int) -> int:
	return dmg if res <= 0 else _vb_int(dmg - dmg * (res / 2.0 * 0.01))


func _ae_chance(tlvl: int, ml: int) -> int:
	var chance := 50
	if tlvl > ml + ml / 4.0:
		chance = 90
	if tlvl < ml - ml / 4.0:
		chance = 10
	return chance


func _comp_res(comp: Dictionary, idx: int) -> int:
	var r: Array = comp.get("resist", [])
	return int(r[idx]) if idx < r.size() else 0


## Breath also hits all living companions (and their resistance is subtracted for those who come after).
func monster_breath_companions(m: Dictionary, c: Dictionary, dmg: int, fire: bool) -> Array:
	var out := []
	var comps: Array = c.get("companions", [])
	for comp in comps.duplicate():
		if int(comp["hp"]) <= 0:
			continue
		var r := _comp_res(comp, 0 if fire else 1)
		if r > 0:
			dmg = _vb_int(dmg - dmg * ((r / 2.0) * 0.01))
		comp["hp"] = int(comp["hp"]) - dmg
		if int(comp["hp"]) <= 0:
			comp["hp"] = 0
			out.append("%s dies." % comp_name(comp))
	out.append_array(companions_fall(c))
	return out


## Acid (bit 5): Int(Rnd × 5); 0 is the character, 1-4 a companion slot (the first can never be hit).
func monster_acid(m: Dictionary, c: Dictionary) -> Array:
	var out := []
	var ml := int(m.get("glvl", 1))
	var lvl := int(c["level"])
	var t := rng.randi_range(0, 4)
	if rng.randi_range(0, 99) >= _ae_chance(lvl, ml):
		return out
	var dmg := _ae_damage(ml, lvl, 10.0)
	var comps: Array = c.get("companions", [])
	if t == 0:
		if resist_of(c, 10) > 0:
			dmg = _vb_int(dmg - dmg * ((resist_of(c, 10) / 2.0) * 0.01))
		if dmg > 0:
			Sound.play("SPIT")
			out.append("%s was Spit on for %d!%s" % [c["name"], dmg, _hurt_char(c, dmg, "the acidic attack of a " + String(m["name"]))])
	elif t < comps.size():
		var comp: Dictionary = comps[t]
		if _comp_res(comp, 10) > 0:
			dmg = _vb_int(dmg - dmg * ((_comp_res(comp, 10) / 2.0) * 0.01))
		comp["hp"] = int(comp["hp"]) - dmg
		if int(comp["hp"]) <= 0:
			comp["hp"] = 0
			out.append("%s dies." % comp_name(comp))
			out.append_array(companions_fall(c))
	return out


## Electricity (bit 6): every target that was hit, from the back (the companions, then the character).
func monster_electro(m: Dictionary, c: Dictionary, dealt: Array, hit_comps: Array) -> Array:
	var out := []
	var ml := int(m.get("glvl", 1))
	for k in range(hit_comps.size() - 1, -1, -1):
		var comp: Dictionary = hit_comps[k]
		if int(comp["hp"]) <= 0:
			continue
		var cl := int(comp.get("glvl", 1))
		if rng.randi_range(0, 99) >= _ae_chance(cl, ml):
			continue
		var d2 := _ae_damage(ml, cl, 10.0)
		if _comp_res(comp, 2) > 0:
			d2 = _vb_int(d2 - d2 * ((_comp_res(comp, 2) / 2.0) * 0.01))
		comp["hp"] = int(comp["hp"]) - maxi(0, d2)
		if int(comp["hp"]) <= 0:
			comp["hp"] = 0
			out.append("%s dies." % comp_name(comp))
			out.append_array(companions_fall(c))
	if int(dealt[0]) > 0 and c["alive"]:
		var lvl := int(c["level"])
		if rng.randi_range(0, 99) < _ae_chance(lvl, ml):
			var dmg := _ae_damage(ml, lvl, 10.0)
			if resist_of(c, 2) > 0:
				dmg = _vb_int(dmg - dmg * ((resist_of(c, 2) / 2.0) * 0.01))
			Sound.play("SHOCK")
			out.append("%s was Electrocuted for %d!%s" % [c["name"], dmg, _hurt_char(c, maxi(0, dmg), "electrocution by a " + String(m["name"]))])
	return out


## ChooseSpell: a random one of the monster's schools (SpellFlags), a spell of the school with
## level from 2/3 of the monster's level to level + 1. 10 % nothing, and non-casters half the time.
func choose_monster_spell(m: Dictionary) -> String:
	var sf := int(m.get("sflags", 0))
	if sf <= 0:
		return ""
	var school := -1
	for tries in 1001:
		var pick := rng.randi_range(0, 17)
		if sf & (1 << pick):
			school = pick
			break
	if school < 0:
		return ""
	var found := int(m.get("found0", m.get("found", 1)))
	var top := found + 1
	var low := maxi(1, _vb_int(found - found / 3.0))
	var pool := []
	for sid in DB.SPELLS:
		var sp: Dictionary = DB.SPELLS[sid]
		if int(sp.get("mclass", -1)) == school and int(sp["level"]) >= low and int(sp["level"]) <= top:
			pool.append(sid)
	if pool.is_empty():
		return ""
	pool.sort_custom(func(a, b): return int(DB.SPELLS[a].get("rec", 0)) < int(DB.SPELLS[b].get("rec", 0)))
	if rng.randi_range(0, 99) < 10:
		return ""
	if int(m.get("mtype", -1)) != 15 and rng.randf() * 100.0 < 50.0:
		return ""
	var chosen: String = pool[rng.randi_range(0, pool.size() - 1)]
	var sp2: Dictionary = DB.SPELLS[chosen]
	if not (int(sp2.get("dmg2", sp2.get("base", 0))) > 0 and int(sp2.get("special", int(sp2.get("power", 1)) - 1)) > 0):
		return ""
	return chosen


## Rules.SpellDamage: (Damage2, SpecialEffect + 1, level, resistance in %).
func spell_damage(base_dmg: float, power: float, sl: int, res: int) -> int:
	sl = maxi(1, sl)
	var mod1 := base_dmg + (base_dmg * log(sl + 1.0) / log(5.0)) + int((sl / 10.0) * (power - 1.0))
	var mod2 := int(rng.randf() * (mod1 - ((sl - 1) / float(sl * sl))) / 2.0) + 1
	var dmg := int(mod1 - mod2)
	return maxi(0, round_even(dmg * (1.0 - clampi(res, 0, 100) / 100.0)))


## monGetSpellHits for a companion that casts (MONSMOD.BAS:2464-2582, SpellHitsOn / CompanionSpellOnParty):
## level = the companion's guild level / 6. target is a monster, a character or a companion.
## facing is the monster the owner is fighting (for spells for one kind of creature, 75-99).
func companion_spell_hits(sid: String, comp: Dictionary, target: Dictionary, kind: String, facing: Dictionary) -> int:
	var sp: Dictionary = DB.SPELLS[sid]
	var lvl := clampi(int(floorf(int(comp.get("glvl", 1)) / 6.0)), 1, 255)
	var ri := int(sp.get("resist", -1))
	var res := 0
	if ri > -1:
		match kind:
			"char":
				res = resist_of(target, ri)
			_:
				res = _comp_res(target, ri)
	var d2 := float(sp.get("dmg2", sp.get("base", 0)))
	var se := float(sp.get("special", int(sp.get("power", 1)) - 1))
	var dmg := spell_damage(d2, se + 1.0, lvl, res)
	if kind == "monster":
		# The original checks the companion's own immunity to magic (MONSMOD.BAS:2556). With
		# "Fix: Companion Spells" it is that of the monster being hit.
		if monster_has(target if Display.fix_comp_spell else comp, 2):
			dmg = 0
	elif kind == "comp" and monster_has(target, 2):
		dmg = 0
	var eff := int(sp.get("effect", 0))
	if eff >= 75 and eff <= 99:
		var against: Dictionary = target if kind == "monster" else facing
		if against.is_empty() or monster_class_group(against) != eff - 75:
			dmg = 0
	return dmg


## MonsterSpellHits: level = guild level / 4; Power = Damage2 × (1 + Log(lvl + 1)/Log 5)
## + Int(lvl/10 × SpecialEffect). Resistance by the spell's ResistIndex.
func monster_spell_hits(target: Dictionary, sid: String, m: Dictionary, is_comp: bool) -> int:
	var sp: Dictionary = DB.SPELLS[sid]
	var lvl := clampi(int(floorf(int(m.get("glvl", 1)) / 4.0)), 1, 255)
	var d2 := float(sp.get("dmg2", sp.get("base", 0)))
	var se := float(sp.get("special", int(sp.get("power", 1)) - 1))
	var power := d2 + d2 * (log(lvl + 1.0) / log(5.0))
	power += floorf(lvl / 10.0 * se)
	var cut := int(floorf(rng.randf() * (power - (lvl - 1) / pow(lvl, 2.0)) / 2.0)) + 1
	var dmg := int(floorf(power - cut))
	var ri := int(sp.get("resist", -1))
	if ri > -1:
		var res := _comp_res(target, ri) if is_comp else resist_of(target, ri)
		dmg = _vb_int(dmg * (1.0 - res / 100.0))
	if dmg < 1:
		dmg = 0
	if is_comp and (int(target.get("pflags", 0)) & 4):
		dmg = 0
	# All or nothing (Effect 100); damage spells store Effect as "effect".
	if int(sp.get("effect", sp.get("eff", 0))) == 100 and int(target["hp"]) - dmg > 0:
		dmg = 0
	return dmg


## The group in the original's class group (for spells aimed at one kind of creature, 75-99).
const MONSTER_CLASS_GROUP := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 0, 0, 0, 14]


func monster_class_group(m: Dictionary) -> int:
	var t := int(m.get("mtype", 0))
	return MONSTER_CLASS_GROUP[t] if t >= 0 and t < MONSTER_CLASS_GROUP.size() else t


## The monsters' fixed properties (gv08DC$): 0 sees invisible, 1 invisible, 2 immune to all magic,
## 3 cannot be charmed, 4 needs a good weapon, 5 cannot be hit by weapons at all.
func monster_has(m: Dictionary, bit: int) -> bool:
	return (int(m.get("pflags", 0)) & (1 << bit)) != 0


## AttackChance: when you walk away from the monsters, each group may strike: 50 + (the monster's Dex − your Dex) × 5.
func attack_chance_moving(m: Dictionary, c: Dictionary) -> int:
	return maxi(5, 50 + (int(m.get("dex", 10)) - stat(c, "dex")) * 5)


## Water and quicksand on the ailment clock (FRMDUNM.BAS:500-531): hits = the dungeon level, unless
## you levitate; quicksand may take a random one of the 40 slots.
## "Help! My hits are …" (HelpCry): below 10 hits or at most a tenth of max, and only
## when there are more of you in the party. The sound is HELP.WAV, unless "No HELP Sound" is turned on.
## The quote is not closed; the original does not close it either.
func help_cry(c: Dictionary) -> String:
	if party.size() < 2 or not c.get("alive", false):
		return ""
	var hp := int(c["hp"])
	if hp >= 10 and hp > int(c["max_hp"]) * 0.1:
		return ""
	if Sound.help_on:
		Sound.play("HELP")
	return "%s - \"Help! My hits are %d/%d!" % [String(c["name"]).strip_edges(), hp, int(c["max_hp"])]


func water_tick(c: Dictionary, flags: int) -> String:
	var water := (flags & Levels.WATER) != 0
	var sand := (flags & Levels.QUICKSAND) != 0
	if not water and not sand or has_state(c, "levitate"):
		return ""
	var lv := maxi(1, depth)
	var said := ""
	if water:
		said = "You are Drowning!"
		Sound.play("DROWN")
	if sand:
		said = "You are Sinking!"
		if rng.randi_range(0, 99) < lv / 25.0 * 100.0:
			# A slot in the pack, not one of the items you have: the same roll as the slime trap and a
			# thieving monster (FRMDUNM.BAS:500-531, OpenDejenol DungeonWindow.WaterAndQuicksand).
			# Worn equipment is not spared; only the guilds' quest items.
			var slot := rng.randi_range(1, PACK_SLOTS)
			var held := held_slots(c)
			if slot <= held.size():
				var h: Array = held[slot - 1]
				var hid := String(c[h[1]]) if String(h[0]) == "worn" else String(c["bag"][int(h[1])])
				if DB.ITEMS.has(hid) and destructible(hid):
					said += " QUICKSAND: %s Destroyed!" % DB.ITEMS[hid]["name"]
					Sound.play("SLIMETR")
					destroy_held(c, h)
	c["hp"] = int(c["hp"]) - lv
	if int(c["hp"]) <= 0:
		c["hp"] = 0
		c["alive"] = false
		c["killed_by"] = "drowning" if water else "quicksand"
	return "%s: %s" % [c["name"], said]


## Pit (MAZEMOD.BAS:1750-1757): levitation only helps when 5 + level/4 < Rnd × 100.
func pit_damage(c: Dictionary) -> int:
	var lv := maxi(1, depth)
	if has_state(c, "levitate") and 5 + lv / 4.0 < rng.randf() * 100.0:
		return 0
	return round_even(floorf(rng.randf() * (((lv + 1) / 2.0) * 15.5)) * log(race_size(c) + 2.0) + 1.0)


## Floats over the chute (Chute.Floats): levitate and the same roll as for a pit.
func chute_floats(c: Dictionary) -> bool:
	return has_state(c, "levitate") and 5 + maxi(1, depth) / 4.0 < rng.randf() * 100.0


## The bottom of a chute (MAZEMOD.BAS:127); levitating takes no damage.
func chute_damage(c: Dictionary, lv: int) -> int:
	if has_state(c, "levitate"):
		return 0
	return round_even(floorf(rng.randf() * (lv * 10.5)) * log(race_size(c) + 2.0) + 5.0)


func monster_by_ref(ref: int) -> Dictionary:
	for m in monster_table():
		if int(m.get("ref", -9)) == ref:
			return m
	return {}


# --- Encounters as in the original (EncounterGenerator.Generate, MONSMOD.BAS:1425-1980) ---------------

const MONSTER_CLASSES := 18


## First and last table index for each monster class (sub06D7); the table is sorted by class.
func class_ranges(all: Array) -> Array:
	var n := all.size()
	var r := []
	for c in MONSTER_CLASSES:
		var lo := -1
		var hi := -1
		for i in range(1, n):
			if lo == -1 and int(all[i].get("mtype", -1)) == c:
				lo = i
			if lo > -1 and int(all[i].get("mtype", -1)) != c:
				hi = i - 1
				break
		if lo > -1 and hi == -1:
			hi = n - 1
		r.append([lo, hi])
	return r


## Rules.EncounterSpread: how many levels up the monsters may come from.
func encounter_spread(lvl: int, stud: bool) -> int:
	var roll := rng.randi_range(1, 100)
	var spread := round_even((1 if roll < 50 else 0) + lvl / 5.0)
	if stud and rng.randf() * 75.0 < 50.0:
		spread = 1
	return mini(spread, lvl)


## Which class on the list a roll r (0 to 101) hits, when the classes weigh v[k] out of w.
## The original adds the class it just passed: v(0) counts twice, and each
## later class is tried against the weight of the class before (MONSMOD.BAS:1542-1552). fixed is the setting
## "Fix: Monster Class Odds": each class gets its own weight. -1 = the roll went past them all.
func class_pick(v: Array, w: float, r: float, fixed: bool) -> int:
	var acc := float(v[0])
	for k in v.size():
		if r <= acc / w * 100.0:
			return k
		if fixed:
			acc += float(v[k + 1]) if k + 1 < v.size() else 0.0
		else:
			acc += float(v[k])
	return -1


## The room's monsters: [[id, count], ...] and whether they attack right away.
func generate_groups(lvl: int, area_id: int, mask: int, lair_mid: int, stud: bool) -> Dictionary:
	var out := {"groups": [], "engaged": true}
	var all := monster_table()
	var n := all.size()
	if n == 0:
		return out
	var rng_cls := class_ranges(all)
	var me: Dictionary = party[0] if not party.is_empty() else {}
	var me_align := int(ALIGN_INDEX.get(String(me.get("align", "neutral")), 1))
	var floor0 := lvl + (1 if stud else 0)
	if mask == 0:
		return out
	var lead := -1
	var spread := 0
	for restart in 60:
		lead = -1
		if lair_mid > 0 and rng.randf() * 100.0 <= 75.0:
			for i in n:
				if int(all[i].get("mid", -1)) == lair_mid:
					lead = i
					break
			if lead >= 0:
				break
		var newbie := lvl == 1 and area_id < 18
		var cls := -1
		var lst := []
		if int(rng.randf() * 100) + 1 < 2 and not newbie:
			cls = int(rng.randf() * MONSTER_CLASSES)
		else:
			for c in MONSTER_CLASSES:
				if (mask >> c) & 1 and int(rng_cls[c][0]) != -1:
					lst.append(c)
			if lst.is_empty():
				cls = int(rng.randf() * MONSTER_CLASSES)
		spread = encounter_spread(lvl, stud)
		if cls == -1:
			var w := 0.0
			var v := []
			for c in lst:
				var sub := 0.0
				for mi in range(int(rng_cls[c][0]), int(rng_cls[c][1]) + 1):
					var f := int(all[mi].get("found0", 1))
					if f >= floor0 - spread and f <= floor0:
						sub += int(all[mi].get("mchance", 0))
				v.append(sub)
				w += sub
			if w == 0.0:
				cls = int(lst[clampi(round_even(rng.randf() * (MONSTER_CLASSES - 2)), 0, lst.size() - 1)])
			else:
				var hit := class_pick(v, w, rng.randf() * 101.0, Display.fix_class_odds)
				cls = int(lst[hit]) if hit >= 0 else int(lst[lst.size() - 1])
		if cls < 0 or int(rng_cls[cls][0]) < 0:
			continue
		# Pick a monster in the class, weighted by Chance, from level floor0 - spread to floor0.
		var picked := -1
		while spread <= 3:
			var cand := []
			var cw := 0.0
			for mi in range(int(rng_cls[cls][0]), int(rng_cls[cls][1]) + 1):
				var f := int(all[mi].get("found0", 1))
				if f >= floor0 - spread and f <= floor0 and int(all[mi].get("mchance", 0)) > 0:
					cand.append(mi)
					cw += int(all[mi].get("mchance", 0))
			if cw <= 0.0:
				spread += 1
				continue
			var r2 := rng.randf() * 100.0
			var acc2 := 0.0
			for mi in cand:
				acc2 += int(all[mi].get("mchance", 0)) / cw * 100.0
				if r2 <= acc2:
					picked = mi
					break
			if picked < 0:
				picked = cand[cand.size() - 1]
			break
		if picked < 0:
			continue
		if int(all[picked].get("glvl0", 1)) > 2 and picked != 4 and lvl == 1 and area_id < 18:
			continue
		lead = picked
		break
	if lead < 0:
		return out
	var lm: Dictionary = all[lead]
	var groups := int(lm.get("groups0", 1))
	if int(rng.randf() * 100) < groups / 8.0 * 100.0:
		groups -= int(rng.randf() * (int(lm.get("groups0", 1)) / 2.0 + 1.0))
	groups = clampi(groups, 1, 4)
	var engaged := true
	if int(lm.get("align", 1)) == 0 and me_align == 0:
		engaged = false
	elif int(lm.get("align", 1)) == 1:
		engaged = int(rng.randf() * 100) >= 40
	out["engaged"] = engaged
	var cur := lead
	var ctype := int(lm.get("ctype", -1))
	var cmode := int(lm.get("cmode", 0))
	var csub := int(lm.get("csub", 0))
	var fl := int(lm.get("found0", 1))
	var below := 0
	var above := 0
	for g in groups:
		var pick := cur
		if g > 0:
			pick = -1
			match cmode:
				0:
					below = 3
					above = -1
				1:
					below = 3
					above = 0
				2:
					below = 0
					above = 0
				3:
					pick = cur
				4, 6:
					pick = 4
				5:
					pick = 5
				_:
					if cmode > 7:
						pick = cmode - 7
			if pick < 0 and ctype >= 0 and ctype < MONSTER_CLASSES and int(rng_cls[ctype][0]) >= 0:
				if fl + above < 1:
					above = 0
				var cand2 := []
				var w2 := 0.0
				for mi in range(int(rng_cls[ctype][0]), int(rng_cls[ctype][1]) + 1):
					var cm: Dictionary = all[mi]
					var f2 := int(cm.get("found0", 1))
					if f2 < fl - below or f2 > fl + above or int(cm.get("ingroup", 1)) == 1 or mi == cur:
						continue
					if csub > 0 and int(cm.get("sub", -1)) != csub:
						continue
					cand2.append(mi)
					w2 += int(cm.get("mchance", 0))
				if w2 > 0.0:
					var r3 := rng.randf() * 99.0
					var acc3 := 0.0
					for mi in cand2:
						acc3 += int(all[mi].get("mchance", 0)) / w2 * 100.0
						if r3 <= acc3:
							pick = mi
							break
					if pick < 0:
						pick = cand2[cand2.size() - 1]
			if pick < 0 or pick >= n:
				pick = cur
			cur = pick
			ctype = int(all[cur].get("ctype", -1))
			cmode = int(all[cur].get("cmode", 0))
			csub = int(all[cur].get("csub", 0))
			fl = int(all[cur].get("found0", 1))
		# FillGroup: InGroup − CInt(Rnd × InGroup/2), at least 1.
		var ig := int(all[pick].get("ingroup", 1))
		var cnt := maxi(1, ig - round_even(rng.randf() * (ig / 2.0)))
		out["groups"].append(["r:%d" % pick, cnt])
	return out


## Replace the item in slot k with another (for example a realigned one), with the same charges and ID.
func replace_item(c: Dictionary, k: int, new_id: String) -> void:
	var pack: Array = c["bag"]
	var ch := charges_at(c, k)
	var il := id_level_at(c, k)
	var old := String(pack[k])
	var occ := _occ(pack, k)
	for ident in [false, true]:
		var lst := _inst_list(c, old, "bag", ident)
		if occ < lst.size():
			lst.remove_at(occ)
	pack[k] = new_id
	var nocc := _occ(pack, k)
	for ident in [false, true]:
		var ck: String = IDL_KEY["bag"] if ident else CHG_KEY["bag"]
		var lst2: Array = c[ck].get(new_id, [])
		lst2.insert(mini(nocc, lst2.size()), il if ident else ch)
		c[ck][new_id] = lst2
	if old != new_id:
		_inst_list(c, old, "bag", false)
		_inst_list(c, old, "bag", true)


## Remove the item in slot k (with its own charges and ID). Returns [charges, ID level].
func remove_item_at(c: Dictionary, k: int, where: String = "bag") -> Array:
	var pack: Array = c[where]
	if k < 0 or k >= pack.size():
		return [0, 3]
	var id := String(pack[k])
	var ch := charges_at(c, k, where)
	var il := id_level_at(c, k, where)
	var occ := _occ(pack, k)
	for ident in [false, true]:
		var lst := _inst_list(c, id, where, ident)
		if occ < lst.size():
			lst.remove_at(occ)
	pack.remove_at(k)
	_inst_list(c, id, where, false)
	_inst_list(c, id, where, true)
	return [ch, il]


# --- At fare vild (Lost, MODULE3.BAS via OpenDejenol) ----------------------------------------

func lost_leader() -> Dictionary:
	return party[0] if not party.is_empty() else {}


func lost_of(c: Dictionary) -> Dictionary:
	if not c.has("lost"):
		c["lost"] = {"l": false, "p": false, "f": false}
	return c["lost"]


## any_flag: the direction counts too (the automap wants all three clear).
func is_lost(c: Dictionary, any_flag: bool = false) -> bool:
	if c.is_empty():
		return false
	var l := lost_of(c)
	return bool(l["l"]) or bool(l["p"]) or (any_flag and bool(l["f"]))


## sub0848: the leader's three flags are passed on to the whole party.
func share_lost() -> void:
	var lead := lost_leader()
	if lead.is_empty():
		return
	var l := lost_of(lead)
	for c in party:
		c["lost"] = l.duplicate()


func become_lost(c: Dictionary) -> void:
	c["lost"] = {"l": true, "p": true, "f": true}


## Rotator (MODULE3.BAS:1727): you lose the square and the direction, unless perception manages
## Rnd × 70 + level × 2.
func lose_direction() -> String:
	var lead := lost_leader()
	if lead.is_empty():
		return ""
	if perception_chance(lead) >= rng.randf() * 70.0 + depth * 2:
		return ""
	var l := lost_of(lead)
	l["p"] = true
	l["f"] = true
	share_lost()
	return "The party leader lost their sense of direction!" if party.size() > 1 else "You've lost your sense of direction!"


## Each step: three chances to figure it out, Log(perception)² / 15, 20 and 25 against Rnd × 100.
## Known ground decides it right away.
func work_out_where(known_ground: bool) -> Array:
	var said := []
	var lead := lost_leader()
	if lead.is_empty():
		return said
	var l := lost_of(lead)
	if is_lost(lead):
		var pc := float(perception_chance(lead))
		var wgt := 0.0 if pc <= 0 else log(pc) * log(pc)
		if bool(l["l"]) and wgt / 15.0 > rng.randf() * 100.0:
			l["l"] = false
			said.append("You've figured out what level you're on...")
		if bool(l["f"]) and wgt / 20.0 > rng.randf() * 100.0:
			l["f"] = false
			said.append("You've figured out what direction you're facing...")
		if wgt / 25.0 > rng.randf() * 100.0:
			l["l"] = false
			l["p"] = false
			l["f"] = false
			said.append("You've figured out where you are!")
	if known_ground:
		if is_lost(lead):
			said.append("You've figured out where you are!")
		l["l"] = false
		l["p"] = false
		l["f"] = false
	share_lost()
	return said


# --- Fallen companions (CompanionCarry / Morgue via OpenDejenol) ---------------------------------

## mdrcharGetCarry: if you are not carrying a body, you take the fallen companion with the most max hits,
## if it is no more than one size larger than yourself. The other dead are lost.
func companions_fall(c: Dictionary) -> Array:
	var said := []
	var comps: Array = c.get("companions", [])
	if String(c.get("carrying", "")) == "":
		var best: Dictionary = {}
		for comp in comps:
			if int(comp["hp"]) > 0:
				continue
			comp["hp"] = 0
			if best.is_empty() or int(comp["max_hp"]) > int(best["max_hp"]):
				best = comp
		if not best.is_empty() and not bool(best.get("carried", false)):
			if int(best.get("msize", 2)) - race_size(c) <= 1:
				for comp in comps:
					comp.erase("carried")
				best["carried"] = true
				said.append("%s, you are now carrying %s." % [c["name"], comp_name(best)])
			else:
				said.append("%s, %s was too big to carry." % [c["name"], comp_name(best)])
				comps.erase(best)
	for comp in comps.duplicate():
		if int(comp["hp"]) <= 0 and not (String(c.get("carrying", "")) == "" and bool(comp.get("carried", false))):
			comps.erase(comp)
	return said


func carried_companion(c: Dictionary) -> Dictionary:
	for comp in c.get("companions", []):
		if int(comp["hp"]) <= 0 and bool(comp.get("carried", false)):
			return comp
	return {}


## The morgue (FRMMORG.BAS:89-108, 262): MaxHits × 1244.34 × the level the creature is found on.
func companion_raise_cost(comp: Dictionary) -> int:
	return round_even(int(comp["max_hp"]) * 1244.34 * int(comp.get("found", 1)))


## The chance is 75 + the creature's CON, at most 98; if it fails, the companion is gone.
func raise_companion(c: Dictionary, payer: Dictionary) -> String:
	var comp := carried_companion(c)
	if comp.is_empty():
		return ""
	var cost := companion_raise_cost(comp)
	if not pay(payer, cost):
		return "Not enough gold!"
	var chance := mini(98, 75 + int(comp.get("con", 10)))
	comp.erase("carried")
	if rng.randi_range(0, 99) > chance:
		Sound.play("POISON")
		c["companions"].erase(comp)
		return "The raise failed. The companion is gone."
	Sound.play("RAISE")
	comp["hp"] = comp["max_hp"]
	comp.erase("fell")
	return "The raise was successful!"


# --- The guild hall (FRMCTYG.BAS / GuildHall via OpenDejenol) -------------------------------------

## The twelve GuildMasters the original puts into a new world (MODULE2.BAS sub0565), in the guilds' order.
const GUILDMASTERS := [["Crashland", 64], ["Garth SliceMonger", 56], ["Eli", 62], ["Shogun", 48],
	["Maxx", 67], ["Martin", 77], ["Nimblefingers", 56], ["Kane the Wise Axe", 54],
	["Sparrowhawk", 52], ["Requnix", 61], ["Merlin", 48], ["Hands on Henry", 65]]


## Who is GuildMaster now: the world's record, otherwise the one put in by the original.
var guildmasters: Dictionary = {}


func guildmaster_of(g: String) -> Dictionary:
	if guildmasters.has(g):
		return guildmasters[g]
	var bit := int(DB.GUILDS[g].get("bit", -1))
	if bit < 0 or bit >= GUILDMASTERS.size():
		return {}
	return {"name": GUILDMASTERS[bit][0], "level": GUILDMASTERS[bit][1]}


## sub294F (FRMCTYG.BAS:832): three forms, and the level only when it is someone else.
func guildmaster_text(g: String, viewer: Dictionary = {}) -> String:
	var h := guildmaster_of(g)
	if not viewer.is_empty() and String(h.get("name", "")) == String(viewer.get("name", "")):
		return " You are the GuildMaster"
	if String(h.get("name", "")) == "":
		return " There is no GuildMaster"
	return " %s (Level %d)" % [h["name"], int(h["level"])]


## The guild's crest: the item with id 299 + the guild's number (Guildmasters.CrestFor).
func crest_for(g: String) -> String:
	var bit := int(DB.GUILDS[g].get("bit", -1))
	if bit < 0:
		return ""
	for id in DB.ITEMS:
		var it: Dictionary = DB.ITEMS[id]
		if it.get("mordor", false) and int(it.get("rid", -1)) == 299 + bit:
			return id
	return ""


## FRMCTYG.BAS:434 right after Make Level: a higher level than the GuildMaster's gives the title, and
## the crest comes with it (modAwardCrest). Returns [[title, text], ...] for message boxes.
func claim_mastership(c: Dictionary) -> Array:
	var out := []
	var g := String(c["guild"])
	var lv := int(c["level"])
	var h := guildmaster_of(g)
	if String(h.get("name", "")) != "" and int(h.get("level", 0)) >= lv:
		return out
	var changed := String(h.get("name", "")) != String(c["name"])
	guildmasters[g] = {"name": String(c["name"]), "level": lv}
	if changed:
		out.append(["GuildMaster", "Congratulations!\nYou are now the new Guildmaster!"])
		guild_log_add(g, "%s has become the new Guildmaster!" % c["name"])
	var crest := crest_for(g)
	if crest == "":
		return out
	var has := false
	for s in DB.SLOTS:
		if String(c.get(s, "")) == crest:
			has = true
	if c.get("bag", []).has(crest) or c.get("bank_items", []).has(crest):
		has = true
	if has:
		return out
	var nm := String(DB.ITEMS[crest]["name"])
	guild_log_add(g, "%s was awarded the %s." % [c["name"], nm])
	if pack_full(c):
		out.append(["Sorry!", "You were awarded the '%s', but you had no room on your character for it!" % nm])
		return out
	add_charges(c, crest, full_charges(crest), 3)
	c["bag"].append(crest)
	known_items[crest] = maxi(3, id_level(crest))
	out.append(["Congratulations!", "Congratulations!  For achieving the title of Guildmaster, you have been awarded the "
		+ "'%s'!\n\nMay the Crest help you with survival, exploration and bring you luck." % nm])
	return out


## sub2D18: a deleted character loses their titles, and the guild gets its original master back.
func vacate_mastership(nm: String) -> void:
	for g in guildmasters.keys():
		if String(guildmasters[g].get("name", "")) == nm:
			guildmasters.erase(g)


func guild_allows_race(g: String, race: String) -> bool:
	var mask := int(DB.GUILDS[g].get("racemask", 511))
	var idx := int(DB.RACES.get(race, {}).get("idx", 0))
	return (mask & (1 << idx)) != 0


## All six requirements (also those at 1-3, which the original shows).
func guild_requirements(g: String) -> Dictionary:
	var gd: Dictionary = DB.GUILDS[g]
	var out := {}
	var r6: Dictionary = gd.get("req6", {})
	var mn: Dictionary = gd.get("min", {})
	for k in DB.STATS:
		out[k] = int(r6.get(k, mn.get(k, 0)))
	return out


## sub2962: the greeting below the guild list. Members are welcomed; otherwise race, alignment and
## stats in that order. Returns [text, refused].
func guild_greeting(c: Dictionary, g: String) -> Array:
	if c.get("guild_levels", {}).has(g):
		return [Lang.msg("Welcome, Sister." if String(c.get("gender", "m")) == "f" else "Welcome, Brother."), false]
	var said := ""
	var refused := false
	if not guild_allows_race(g, String(c["race"])):
		said = "We don't accept %ss!\n" % DB.RACES[c["race"]]["name"]
		refused = true
	if not guild_allows_align(g, String(c.get("align", "neutral"))):
		said += "You're %s!  Go away!\n" % String(c.get("align", "neutral")).capitalize()
		refused = true
	var req := guild_requirements(g)
	for k in DB.STATS:
		if int(c[k]) < int(req[k]):
			said += "Your natural stats are too low to join!"
			refused = true
			break
	return [Lang.msg(said.strip_edges() if refused else "Welcome, Visitor."), refused]


## Exp. Info (FRMCTYG.BAS:45-81).
func guild_info_text(c: Dictionary) -> String:
	var t := "We require you to have %s experience to make the next level.\n" % fmt(xp_needed(c))
	t += "You currently have %s experience.\n" % fmt(int(c["xp"]))
	t += "We also require %s gold.\n" % fmt(level_fee(c))
	t += "You currently have %s gold." % fmt(int(c["gold"]))
	var q := quest_text(c)
	if q != "":
		t += "\n\nYou have also been assigned a Quest to complete.\n" + q
	return Lang.msg(t)


## The guild's log: who has joined and reached which levels.
var guild_logs: Dictionary = {}


func guild_log_add(g: String, line: String) -> void:
	if not guild_logs.has(g):
		guild_logs[g] = []
	guild_logs[g].append("Day %d: %s" % [day, line])
	while guild_logs[g].size() > 60:
		guild_logs[g].pop_front()


# --- The Library (Librarian via OpenDejenol, MODULE11.BAS / sub06FE / sub0730) -----------------
# Shared by all characters. Monsters by table place ("m:ref"), items by the base item ("i:id").
# Each record: k = how much is known (1-4; items only 3 or 4, 0 = saved but not shown),
# who = the first to write it in, seen = number seen/found, deaths = killed adventurers,
# loc = last place ("x,y,level", level for items, "?" when lost), last = date,
# from = the monster an item was last found with.

const LIB_SIZES := ["Very Small", "Small", "Normal", "Big", "Very Big", "Huge"]
const LIB_PROPS := ["See Invisible", "Invisible", "Resistant to All Magic", "Charm Resistant",
	"Weapon Resistance", "Complete Weapon Resistance"]
const LIB_ATTACKS := ["Poison", "Disease", "Paralyze", "Breathe Fire", "Breathe Cold", "Acid", "Electrocute",
	"Drain", "Stone", "Age", "Critical Hit", "Backstab", "Destroy Item", "Steal"]


## Today's date as a day number (the original stores the real date).
func lib_today() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


func _lib_rec(key: String) -> Dictionary:
	if not library.has(key) or typeof(library[key]) != TYPE_DICTIONARY:
		library[key] = {"k": 0, "who": "", "seen": 0, "deaths": 0, "loc": "", "last": 0, "from": ""}
	return library[key]


## An item is read in: fully known gives 4, almost 3, otherwise it is saved without being shown (sub0730).
func lib_file_item(c: Dictionary, item_id: String, idl: int) -> void:
	if not DB.ITEMS.has(item_id) or not DB.ITEMS[item_id].get("mordor", false):
		return
	var grade := 4 if idl >= 3 else (3 if idl == 2 else 0)
	var r := _lib_rec("i:" + base_of(item_id))
	if int(r["k"]) == 0:
		r["who"] = String(c.get("name", ""))
	r["k"] = maxi(int(r["k"]), grade)


## An item found in a chest: the monster it came from, the date and the level (or "?").
func lib_file_find(c: Dictionary, item_id: String, idl: int, from_name: String) -> void:
	if not DB.ITEMS.has(item_id) or not DB.ITEMS[item_id].get("mordor", false):
		return
	lib_file_item(c, item_id, idl)
	var r := _lib_rec("i:" + base_of(item_id))
	r["from"] = from_name
	r["last"] = lib_today()
	r["loc"] = "?" if is_lost(lost_leader()) else str(depth)
	r["seen"] = int(r["seen"]) + 1


## fn1272 with the original's extra half for a sighting in the dungeon: 4 fully known ... 1 almost nothing.
func lib_grade(reader: Dictionary, m: Dictionary, sighting: bool) -> int:
	if reader.is_empty():
		return 1
	var diff := round_even((30 + int(m.get("found", 1))) * log((int(m.get("glvl", 1)) + 5) / 10.0 + 1.0))
	if sighting:
		diff = round_even(diff * 1.5)
	var gap := round_even(id_skill(reader) - diff)
	var idl := 0 if gap >= 0 else (3 if gap <= -15 else (2 if gap <= -5 else 1))
	return 4 - idl


## A monster in the dungeon (sub06FE): seen (count > 0) and/or has killed an adventurer.
## Invisible monsters are only written in by someone who can see invisible.
func lib_file_monster(m: Dictionary, reader: Dictionary, count: int, killed: bool) -> void:
	if not m.has("ref") or not DB.mordor_loaded:
		return
	if monster_invisible(m) and not sees_invisible(reader):
		return
	var r := _lib_rec("m:%d" % int(m["ref"]))
	if int(r["k"]) == 0:
		r["who"] = String(reader.get("name", ""))
	r["k"] = maxi(int(r["k"]), lib_grade(reader, m, true))
	# The same coordinates as the dungeon's own line, the Seer and the rescuers: y counts north from 1.
	var ly := pos.y + 1
	if depth >= 1 and depth <= DB.MAPS.size():
		ly = int(DB.MAPS[depth - 1]["h"]) - pos.y
	r["loc"] = "?" if is_lost(lost_leader()) else "%d,%d,%d" % [pos.x + 1, ly, depth]
	r["last"] = lib_today()
	if killed:
		r["deaths"] = int(r["deaths"]) + 1
	r["seen"] = int(r["seen"]) + maxi(0, count)


## A companion is studied (Info) or identified in Confinement: the ID level becomes a grade.
func lib_file_companion(c: Dictionary, comp: Dictionary) -> void:
	if not comp.has("ref") or not DB.mordor_loaded:
		return
	var idl := int(comp.get("idl", 0))
	var grade := 4 if idl <= 0 else (3 if idl == 1 else (2 if idl == 2 else 1))
	var r := _lib_rec("m:%d" % int(comp["ref"]))
	if int(r["k"]) == 0:
		r["who"] = String(c.get("name", ""))
	r["k"] = maxi(int(r["k"]), grade)


func lib_monster(ref: int) -> Dictionary:
	return library.get("m:%d" % ref, {})


func lib_item(item_id: String) -> Dictionary:
	return library.get("i:" + base_of(item_id), {})


func _lib_ago(last: int) -> String:
	var n := absi(lib_today() - last)
	if n == 0:
		return _lt("just Today.", "i dag.")
	if n == 1:
		return _lt("just 1 day ago.", "for blot 1 dag siden.")
	return _lt("%d days ago.", "for %d dage siden.") % n


## English or Danish text by the chosen language (the library's pages are built from many pieces).
func _lt(en: String, da: String) -> String:
	return da if Lang.lang() == "da" else en


## The monster's size as text (Danish in plural, as it is used in the library).
func lib_size(m: Dictionary) -> String:
	var i := clampi(int(m.get("msize", 2)), 0, 5)
	return LIB_SIZES_DA[i] if Lang.lang() == "da" else LIB_SIZES[i]


const LIB_SIZES_DA := ["meget små", "små", "normale", "store", "meget store", "kæmpestore"]
const LIB_PROPS_DA := ["Se usynligt", "Usynlighed", "Modstand mod al magi", "Modstand mod charme",
	"Våbenmodstand", "Fuld våbenmodstand"]
const LIB_ATTACKS_DA := ["Gift", "Sygdom", "Lammelse", "Ildånde", "Kuldeånde", "Syre", "Elektrisk stød",
	"Dræning", "Forstening", "Ældning", "Kritisk hug", "Rygstik", "Ødelæg ting", "Tyveri"]
const LIB_GROUPS_DA := {"Humanoid": "menneskelignende", "Slim": "slim", "Dæmon": "dæmon", "Djævel": "djævel",
	"Elementar": "elementar", "Krybdyr": "krybdyr", "Drage": "drage", "Dyr": "dyr", "Insekt": "insekt",
	"Udød": "udød", "Vandvæsen": "vandvæsen", "Kæmpe": "kæmpe", "Fabeldyr": "fabeldyr",
	"Lykantrop": "varulv", "Indigini": "indigini", "Monster": "monster"}
const LIB_STATS_DA := {"str": "Styrke", "int": "Intelligens", "wis": "Visdom", "con": "Udholdenhed",
	"cha": "Karisma", "dex": "Smidighed"}


## The library's page about a monster, in four grades (MODULE11.BAS:97-231).
func lib_monster_text(m: Dictionary) -> String:
	# The table's own record (a companion or a monster in combat may have lost fields).
	for t in monster_table():
		if int(t.get("ref", -2)) == int(m.get("ref", -1)):
			m = t
			break
	var da := Lang.lang() == "da"
	var r := lib_monster(int(m.get("ref", -1)))
	var k := int(r.get("k", 0))
	var nm := String(m["name"])
	var plural := monster_plural(nm)
	var size := lib_size(m)
	var cls := monster_group_name(m)
	if da:
		cls = String(LIB_GROUPS_DA.get(cls, cls))
	var t := "MONSTER: %s\n\n" % nm
	if k <= 1:
		t += _lt("All that is known about %s is that they are %s in Size.",
			"Alt, hvad man ved om %s, er at de er %s af størrelse.") % [plural, size]
	elif k == 2:
		t += _lt("All that is known about %s is that they are %s sized %ss.",
			"Alt, hvad man ved om %s, er at de er %s væsner af typen %s.") % [plural, size, cls]
	else:
		var al_i := clampi(int(m.get("align", 1)), 0, 2)
		var al: String = (["gode", "neutrale", "onde"] if da else ["Good", "Neutral", "Evil"])[al_i]
		t += _lt("%s are %s sized %ss who are generally %s in nature.\n",
			"%s er %s væsner af typen %s, som generelt er %s af natur.\n") % [plural, size, cls, al]
		t += _lt("With an average A/D of %d/%d, and average hits of %d and ",
			"De har en gennemsnitlig Ang/For på %d/%d, et gennemsnitligt liv på %d og ") % [
			int(m.get("matk", 0)), int(m.get("mdef", 0)), int(m.get("hp_avg", 0))]
		var st := []
		for pair in [["str", "Strength"], ["int", "Intelligence"], ["wis", "Wisdom"], ["con", "Constitution"], ["cha", "Charisma"], ["dex", "Dexterity"]]:
			if int(m.get(pair[0], 0)) > 0:
				st.append("%d %s" % [int(m[pair[0]]), LIB_STATS_DA[pair[0]] if da else pair[1]])
		t += ", ".join(st) + ", "
	if k == 3:
		t += _lt("it is not yet known if or what special abilities this creature has.",
			"det vides endnu ikke, om dette væsen har særlige evner, eller hvilke.")
	elif k >= 4:
		var told := []
		var attacks := 0
		for i in LIB_PROPS.size():
			if int(m.get("pflags", 0)) & (1 << i):
				told.append(LIB_PROPS_DA[i] if da else LIB_PROPS[i])
		for i in LIB_ATTACKS.size():
			if int(m.get("aflags", 0)) & (1 << i):
				attacks += 1
				told.append(LIB_ATTACKS_DA[i] if da else LIB_ATTACKS[i])
		for i in Sheets.SPELL_CLASSES.size():
			if int(m.get("sflags", 0)) & (1 << i):
				told.append(_lt("\"%s\" Spells", "%s-besværgelser") % Sheets.school_name(i))
		t += _lt("it is also known that these creatures", "det vides også, at disse væsner")
		if told.is_empty():
			t += _lt(" have no special attacks or abilities.", " ikke har særlige angreb eller evner.")
		else:
			if attacks == 0:
				t += _lt(" abilities include: ", " har disse evner: ")
			else:
				t += _lt(" abilities and attacks include: ", " har disse evner og angreb: ")
			t += ", ".join(told) + "."
		var res := []
		var rs: Array = m.get("resist", [])
		for i in mini(rs.size(), Sheets.RESIST_NAMES.size()):
			if int(rs[i]) > 0:
				res.append("%d%% %s" % [int(rs[i]), Sheets.resist_name(i)])
		if da:
			t += "\n%s %s" % [plural, "har ingen modstand." if res.is_empty() else "har modstand: " + ", ".join(res) + "."]
		else:
			t += "\n%s are %s" % [plural, "not resistant to anything." if res.is_empty() else ", ".join(res) + " resistant."]
	if da:
		t += "\n\n" + ["Man ved meget lidt om dette væsen.",
			"Man ved meget lidt om dette væsen.",
			"Der er en hel del mere at lære om dette væsen.",
			"Man ved næsten alt om dette væsen.",
			"Man ved alt om dette væsen."][clampi(k, 0, 4)]
	else:
		t += "\n\n" + ["It is estimated that very little is known about this creature.",
			"It is estimated that very little is known about this creature.",
			"It is estimated that there is a good amount more to learn about this creature.",
			"It is estimated that almost everything is known about this creature.",
			"It is estimated that all is known about this creature."][clampi(k, 0, 4)]
	var d := int(r.get("deaths", 0))
	if d == 0:
		t += "\n\n" + _lt("There are no known deaths associated with this monster.",
			"Der kendes ingen dødsfald forårsaget af dette monster.")
	elif da:
		t += "\n\nIfølge optegnelserne har dette væsen dræbt eventyrere %d %s" % [d, "gang." if d == 1 else "gange."]
	else:
		t += "\n\nRecords have it that Explorers have been killed by this creature %d %s" % [d, "time." if d == 1 else "times."]
	if int(r.get("seen", 0)) > 0:
		t += _lt("\nA total of %d of these creatures have been seen.", "\nI alt er %d af disse væsner blevet set.") % int(r["seen"])
	var who := String(r.get("who", ""))
	if who == "":
		t += "\n" + _lt("It is not known who first recorded this Creature.", "Det vides ikke, hvem der først beskrev dette væsen.")
	else:
		t += "\n" + _lt("\"%s\" was the first to record this Creature.", "\"%s\" var den første, der beskrev dette væsen.") % who
	var loc := String(r.get("loc", ""))
	if int(r.get("last", 0)) > 0:
		if loc == "" or loc == "?":
			t += "\n" + _lt("This creature was last seen by a lost character, ", "Dette væsen blev sidst set af en forsvundet karakter ")
		else:
			t += "\n" + _lt("This creature was last seen at %s, ", "Dette væsen blev sidst set ved %s ") % loc
		t += _lib_ago(int(r["last"]))
	return t


## The library's page about an item, in two grades (MODULE11.BAS:232-400).
func lib_item_text(item_id: String) -> String:
	var it: Dictionary = DB.ITEMS[item_id]
	var da := Lang.lang() == "da"
	var r := lib_item(item_id)
	var all := int(r.get("k", 0)) >= 4
	var t := _lt("ITEM: %s\n\n", "TING: %s\n\n") % String(it["name"])
	var kind := String(it.get("kind", it.get("type", "")))
	if da and not it.has("kind"):
		kind = String({"weapon": "våben", "armor": "rustning", "potion": "eliksir", "mana": "eliksir", "misc": "diverse"}.get(kind, kind))
	t += _lt("This item is a member of the %s class.\n", "Denne ting hører til klassen %s.\n") % Lang.msg(kind)
	t += _lt("Offering an A/D of %d/%d", "Den giver Ang/For på %d/%d") % [int(it.get("raw_atk", 0)), int(it.get("raw_def", 0))]
	if all and String(it.get("type", "")) == "weapon" and float(it.get("mult", 1.0)) != 1.0:
		t += _lt(" and a damage modifier of %s", " og en skadesfaktor på %s") % str(snappedf(float(it.get("mult", 1.0)), 0.1))
	t += _lt(" to a properly aligned character, this item ", " til en karakter med det rette livssyn. Tingen ")
	if all and is_cursed(item_id):
		t += _lt("is CURSED, ", "er FORBANDET, ")
	var hands := int(it.get("hands", 0))
	if hands > 0:
		var sw := int(it.get("swings", 0))
		if sw == 1:
			t += _lt("offers 1 swing and ", "giver 1 slag og ")
		elif sw > 1:
			t += _lt("offers %d swings and ", "giver %d slag og ") % sw
		if da:
			t += "bruger %s" % ["ingen hænder", "én hånd", "to hænder", "tre hænder", "fire hænder"][clampi(hands, 0, 4)]
		else:
			t += "is a %s-handed Item" % ["Zero", "One", "Two", "Three", "Four"][clampi(hands, 0, 4)]
	else:
		t += _lt("requires no hands", "bruger ingen hænder")
	var sid := item_spell(item_id)
	if all and sid != "" and DB.SPELLS.has(sid):
		t += _lt(" and Casts \"%s\" up to %d times.", " og kaster \"%s\" op til %d gange.") % [DB.SPELLS[sid]["name"], full_charges(item_id)]
	else:
		t += "."
	t += "\n"
	if all:
		var told := []
		for i in 6:
			if int(it.get("iabil", 0)) & (1 << i):
				if da:
					told.append(["Svæv", "Usynlighed", "Beskyttelse", "Se usynligt", "Kritisk hug", "Rygstik"][i])
				else:
					told.append("%s Ability" % ["Levitate", "Invisible", "Protect", "See Invisible", "Critical Hit", "Backstab"][i])
		for i in Sheets.RESIST_NAMES.size():
			if int(it.get("resfl", 0)) & (1 << i):
				told.append(_lt("%s Resistance", "Modstand mod %s") % (Sheets.resist_name(i).to_lower() if da else Sheets.resist_name(i)))
		if told.is_empty():
			t += _lt("This item offers no special abilities or resistances.", "Tingen giver ingen særlige evner eller modstand.") + "\n"
		else:
			t += _lt("This item also offers the following when equipped: ", "Tingen giver også følgende, når den bæres: ") + ", ".join(told) + ".\n"
	var names := LIB_STATS_DA if da else {"str": "Strength", "int": "Intelligence", "wis": "Wisdom", "con": "Constitution", "cha": "Charisma", "dex": "Dexterity"}
	var need := []
	var req: Dictionary = it.get("req", {})
	var mods: Dictionary = it.get("mods", {})
	for k in DB.STATS:
		if int(req.get(k, 0)) != 0:
			need.append("%d %s" % [int(req[k]), names.get(k, k)])
	if need.is_empty():
		t += _lt("Requiring no stats to equip or use,", "Den kræver ingen bestemte evner for at blive båret eller brugt,")
	else:
		t += _lt("Requiring %s to equip or use,", "Den kræver %s for at blive båret eller brugt,") % ", ".join(need)
	var md := []
	for k in DB.STATS:
		if int(mods.get(k, 0)) != 0:
			md.append("%d %s" % [int(mods[k]), names.get(k, k)])
	var special := int(it.get("special", 0))
	var gl := item_guild_levels(item_id)
	var gnames := []
	for pair in gl:
		var gn := Lang.msg(String(pair[0]))
		gnames.append("%s (%s)" % [gn, str(pair[1])] if all else gn)
	if all:
		if special >= 1 and special <= 10:
			if not md.is_empty():
				t += _lt(" and adding %s permanently when used,", " giver %s for altid, når den bruges,") % ", ".join(md)
		elif special == 11:
			t += _lt(" and adding 50 Spell Points when used,", " giver 50 mana, når den bruges,")
		elif special == 12:
			t += _lt(" and adding 200 Spell Points when used,", " giver 200 mana, når den bruges,")
		elif special == 13:
			t += _lt(" and subtracting 1 year of age when used,", " gør dig 1 år yngre, når den bruges,")
		elif special == 14:
			t += _lt(" and subtracting 10 years of age when used,", " gør dig 10 år yngre, når den bruges,")
		elif not md.is_empty():
			t += _lt(" and modifying %s when equipped,", " ændrer %s, når den bæres,") % ", ".join(md)
		if guild_names(item_id) == Lang.t("alle"):
			t += _lt(" this is a non-Class Restricted Item that is usable by the following Guilds: ",
				" og den er ikke bundet til dit aktive laug. Den kan bruges, hvis du er medlem af et af disse laug: ")
		else:
			t += _lt(" this is a Class Restricted Item that is usable by the following Guilds: ",
				" og den er bundet til dit aktive laug. Den kan kun bruges, når dit aktive laug er et af disse: ")
	else:
		t += _lt(" this item is usable by the following Guilds: ", " og den kan bruges af disse laug: ")
	t += ", ".join(gnames) + ".\n\n"
	if all:
		t += _lt("It is estimated that all is known about this Item.", "Man ved alt om denne ting.")
	else:
		t += _lt("It is estimated that almost everything is known about this Item.", "Man ved næsten alt om denne ting.")
	t += "\n\n"
	if int(r.get("seen", 0)) > 0:
		var from := String(r.get("from", ""))
		t += _lt("Reports have it that %d of these items have been found, the last one from a %s on level %s, %s\n",
			"Ifølge rapporterne er %d af disse ting blevet fundet, den sidste fra %s på niveau %s, %s\n") % [
			int(r["seen"]), from if from != "" else _lt("unknown monster", "et ukendt monster"), String(r.get("loc", "?")), _lib_ago(int(r.get("last", 0)))]
	var who := String(r.get("who", ""))
	if who == "":
		t += _lt("It is not known who first recorded this Item.", "Det vides ikke, hvem der først beskrev denne ting.")
	else:
		t += _lt("\"%s\" was the first to record this Item.", "\"%s\" var den første, der beskrev denne ting.") % who
	return t
