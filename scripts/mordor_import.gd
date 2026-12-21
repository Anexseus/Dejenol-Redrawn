class_name MordorImport
extends RefCounted
## Reads items and monsters from the player's own copy of Mordor v1.1
## (MDATA3.MDR and MDATA5.MDR) and converts them to this game's rules.
## None of the original's content comes with the game: data is read locally and
## only saved in the user's own user:// folder.
##
## The file format (Visual Basic 3, fixed-length records):
##   Each record starts with a 2-byte length and the name, then number fields.
##   Items: 125 bytes per record. Monsters: 160 bytes per record.
const CACHE_VERSION := 35

const ITEM_RECORD := 125
const MONSTER_RECORD := 160
const CACHE_PATH := "user://mordor_data.json"
## The five data files the game reads, and a copy of them in the user folder. The copy is only used when
## the cache is stale (after an update), and the folder the data was read from is gone.
const DATA_FILES := ["MDATA1.MDR", "MDATA2.MDR", "MDATA3.MDR", "MDATA5.MDR", "MDATA11.MDR"]
const KEEP_DIR := "user://mordor_kopi"

# Mordor's guilds in the bitmask: 0 Nomad, 1 Warrior, 2 Paladin, 3 Ninja, 4 Villain,
# 5 Seeker, 6 Thief, 7 Scavenger, 8 Mage, 9 Sorcerer, 10 Wizard, 11 Healer
const GUILD_BITS := {
	"warrior": [0, 1, 2],
	"thief": [3, 4, 6, 7],
	"cleric": [2, 5, 11],
	"mage": [8, 9, 10],
}

# Item types in Mordor -> (slot, Danish name)
const ITEM_TYPES := {
	0: ["weapon", "Kamphænder"], 1: ["weapon", "Dolk"], 2: ["weapon", "Kors"],
	3: ["weapon", "Sværd"], 4: ["weapon", "Stav"], 5: ["weapon", "Stridskølle"],
	6: ["weapon", "Økse"], 7: ["weapon", "Hammer"],
	8: ["armor", "Læderrustning"], 9: ["armor", "Ringbrynje"], 10: ["armor", "Pladerustning"],
	11: ["shield", "Skjold"], 12: ["head", "Hue"], 13: ["head", "Hjelm"],
	14: ["extra", "Handsker"], 15: ["extra", "Panserhandsker"], 16: ["extra", "Kappe"],
	17: ["extra", "Armskinner"], 18: ["extra", "Skærf"], 19: ["extra", "Bælte"],
	20: ["extra", "Støvler"], 21: ["extra", "Ring"], 22: ["extra", "Amulet"],
	23: ["potion", "Eliksir"], 24: ["misc", "Skriftrulle"], 25: ["misc", "Bog"],
	26: ["misc", "Støv"], 27: ["misc", "Krystal"], 28: ["misc", "Stav (magisk)"],
	29: ["misc", "Sten"], 30: ["misc", "Kugle"], 31: ["misc", "Terning"],
	32: ["misc", "Genstand"], 33: ["misc", "Genstand"], 34: ["misc", "Gildemærke"],
}

# Monster types -> drawing style and colour
const MONSTER_TYPES := {
	0: ["humanoid", Color(0.5, 0.55, 0.35)],   # Humanoid
	1: ["blob", Color(0.35, 0.75, 0.3)],       # Slime
	2: ["humanoid", Color(0.7, 0.15, 0.12)],   # Demon
	3: ["flyer", Color(0.55, 0.2, 0.2)],       # Devil
	4: ["ghost", Color(0.6, 0.75, 0.95)],      # Elemental
	5: ["beast", Color(0.4, 0.55, 0.3)],       # Reptile
	6: ["flyer", Color(0.75, 0.3, 0.15)],      # Dragon
	7: ["beast", Color(0.5, 0.38, 0.25)],      # Animal
	8: ["spider", Color(0.3, 0.25, 0.2)],      # Insect
	9: ["ghost", Color(0.8, 0.8, 0.72)],       # Undead
	10: ["beast", Color(0.25, 0.45, 0.55)],    # Water creature
	11: ["humanoid", Color(0.6, 0.5, 0.4)],    # Giant
	12: ["beast", Color(0.65, 0.5, 0.7)],      # Mythical
	13: ["beast", Color(0.45, 0.35, 0.3)],     # Lycanthrope
	14: ["humanoid", Color(0.3, 0.28, 0.3)],   # Thief
	15: ["humanoid", Color(0.35, 0.3, 0.6)],   # Mage
	16: ["humanoid", Color(0.6, 0.55, 0.5)],   # Warrior
	17: ["blob", Color(0.3, 0.55, 0.2)],       # Plant
}
const BIG_TYPES := [6, 11, 12]


## Find the data files in a folder (or its DATA subfolder), regardless of upper/lower case.
static func find_file(folder: String, file_name: String) -> String:
	for sub in ["", "DATA", "data", "Data"]:
		var dir_path := folder.path_join(sub) if sub != "" else folder
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		for f in dir.get_files():
			if f.to_upper() == file_name.to_upper():
				return dir_path.path_join(f)
	return ""


static func _latin1(b: PackedByteArray, start: int, length: int) -> String:
	var s := ""
	for i in length:
		var c := b[start + i]
		if c >= 32:
			s += String.chr(c)
	return s.strip_edges()


static func parse_items(b: PackedByteArray) -> Array:
	var out := []
	var count := b.size() / ITEM_RECORD
	for i in range(2, count):
		var o := ITEM_RECORD * i
		var name_len := b.decode_u16(o)
		if name_len < 1 or name_len > 40:
			continue
		var p := o + 2 + name_len
		if p + 48 > o + ITEM_RECORD:
			continue
		var it := {
			"name": _latin1(b, o + 2, name_len),
			"id": b.decode_s16(p),
			"atk": b.decode_s16(p + 2),
			"def": b.decode_s16(p + 4),
			"price": b.decode_u32(p + 6),
			"level": b.decode_s16(p + 10),
			"rarity": b.decode_s16(p + 12),
			"guilds": b.decode_u16(p + 30),
			"mult": b.decode_float(p + 36),
			"hands": b.decode_s16(p + 44),
			"swings": b.decode_s16(p + 18),
			# Use level; the guild level in Info is this times a guild factor.
			"use": b.decode_s16(p + 34),
			# Allowed alignments: bit 0 U(naligned), 1 G, 2 N, 3 E.
			"aligns": b.decode_s16(p + 40),
			"charges": b.decode_s32(p + 26),
			# Use: SpecialType, the spell's Id and level (OpenDejenol MdrLoader).
			"special": b.decode_s16(p + 20),
			"spellid": b.decode_s16(p + 24),
			"spellidx": b.decode_s16(p + 22),
			"spelllvl": b.decode_s16(p + 82) if p + 84 <= o + ITEM_RECORD else 0,
			"rid": b.decode_s16(p),
			"type": b.decode_s16(p + 46),
			# Abilities (bit 0 Levitate, 1 Invisible, 2 Protect, 3 See Invisible, 4 Critical Hit,
			# 5 Backstab) and resistances (bit = resistance type), MdrLoader.
			"iabil": b.decode_u32(p + 14),
			"resfl": b.decode_u32(p + 48),
			"req": [],
			"mods": [],
		}
		# Requirements and changes to the stats (Str, Int, Wis, Con, Cha, Dex), as in the original's Info.
		if p + 78 <= o + ITEM_RECORD:
			for k in 6:
				it["req"].append(b.decode_s16(p + 52 + 2 * k))
				it["mods"].append(b.decode_s16(p + 66 + 2 * k))
			if p + 82 <= o + ITEM_RECORD:
				it["cursed"] = b.decode_s16(p + 80)
			# ClassRestricted (MdrLoader): only the current guild counts.
			if p + 86 <= o + ITEM_RECORD:
				it["classr"] = b.decode_s16(p + 84)
		if (int(it["price"]) == 0 and int(it["type"]) != 34) or it["name"] == "" or not ITEM_TYPES.has(int(it["type"])):
			continue
		out.append(it)
	return out


static func parse_monsters(b: PackedByteArray) -> Array:
	var out := []
	var count := b.size() / MONSTER_RECORD
	for i in range(3, count):
		var o := MONSTER_RECORD * i
		var name_len := b.decode_u16(o)
		if name_len < 1 or name_len > 30:
			continue
		var p := o + 2 + name_len
		if p + 92 > o + MONSTER_RECORD:
			continue
		var m := {
			"name": _latin1(b, o + 2, name_len),
			"atk": b.decode_s16(p),
			"def": b.decode_s16(p + 2),
			"id": b.decode_s16(p + 4),
			"hp": b.decode_s16(p + 6),
			"group": b.decode_s16(p + 8),
			"pic": b.decode_s16(p + 10),
			"level": b.decode_s16(p + 14),
			"dmg": b.decode_s16(p + 74),
			# The original's combat values: guild level (p+74), strength and damage modifier.
			"str": b.decode_s16(p + 76),
			"dammod": b.decode_float(p + 92),
			"resist": [],
			"type": b.decode_s16(p + 90),
			# Treasure: chance (%) for Container, Box and Chest, in the original's order,
			# a bitmask of the traps (0 = no trap, 1-10) the monster uses,
			# and the chance that the container is magically locked.
			"chance": [b.decode_s16(p + 54), b.decode_s16(p + 56), b.decode_s16(p + 58)],
			"traps": b.decode_s16(p + 70),
			"lock": b.decode_s16(p + 12),
			# Alignment: 0 = Good, 1 = Neutral, 2 = Evil.
			"align": b.decode_s16(p + 62),
			# At most this many monsters in one group (for example 12 Slaves, 1 Goblin Lord).
			"maxn": b.decode_s16(p + 64),
		}
		# For the price in Confinement: the sum of resistances and the number of special abilities.
		var res := 0
		for k in 12:
			res += maxi(0, b.decode_s16(p + 16 + 2 * k))
		m["res"] = res
		for k in 12:
			m["resist"].append(clampi(b.decode_s16(p + 16 + 2 * k), 0, 100))
		# Special abilities; poison (bit 0) and theft (bit 13) are priced separately.
		var bits := 0
		for off in [40, 44, 48]:
			var v := b.decode_u16(p + off)
			if off == 44:
				v &= ~(1 | 8192)
			while v > 0:
				bits += v & 1
				v >>= 1
		m["abil"] = bits
		m["pflags"] = b.decode_u32(p + 40)
		m["goldf"] = b.decode_u32(p + 66)
		m["dex"] = b.decode_s16(p + 86)
		m["con"] = b.decode_s16(p + 82)
		m["drops"] = []
		if p + 134 <= o + MONSTER_RECORD:
			for k in 11:
				m["drops"].append(b.decode_s16(p + 102 + 2 * k))
			m["droplvl"] = b.decode_s16(p + 130)
			m["itemch"] = b.decode_s16(p + 132)
		m["boxes"] = [b.decode_s16(p + 54), b.decode_s16(p + 56), b.decode_s16(p + 58), b.decode_s16(p + 60)]
		m["aflags"] = b.decode_u32(p + 44)
		# For Confinement, mix-ups and refilling (OpenDejenol MdrLoader).
		m["sflags"] = b.decode_s32(p + 48)
		m["mchance"] = b.decode_s16(p + 52)
		m["sub"] = b.decode_s16(p + 124) if p + 126 <= o + MONSTER_RECORD else -1
		# Who comes along in the other groups (CompanionType, SpawnMode, CompanionId, CompanionSubtype).
		m["ctype"] = b.decode_s16(p + 96)
		m["cmode"] = b.decode_s16(p + 98)
		m["cid"] = b.decode_s16(p + 100)
		m["csub"] = b.decode_s16(p + 126) if p + 128 <= o + MONSTER_RECORD else 0
		m["groups0"] = b.decode_s16(p + 8)
		m["ref"] = i - 3
		m["strraw"] = b.decode_s16(p + 76)
		m["resraw"] = []
		for k in 12:
			m["resraw"].append(b.decode_s16(p + 16 + 2 * k))
		m["msize"] = b.decode_s16(p + 128) if p + 130 <= o + MONSTER_RECORD else 1
		m["poison"] = b.decode_u16(p + 44) & 1
		if int(m["hp"]) <= 0 or int(m["level"]) < 1 or int(m["level"]) > 20 or m["name"] == "":
			continue
		out.append(m)
	return out


## Races (records 7-15) and guilds (records 16-27) in MDATA1.MDR, 260 bytes per record.
## Stats in Mordor's order: Strength, Intelligence, Wisdom, Constitution, Charisma, Dexterity.
const STAT_ORDER := ["str", "int", "wis", "con", "cha", "dex"]
const RACE_RECORD := 260


static func _record_name(b: PackedByteArray, o: int) -> String:
	var n := b.decode_u16(o)
	if n < 1 or n > 30 or o + 2 + n > b.size():
		return ""
	return _latin1(b, o + 2, n)


static func parse_races(b: PackedByteArray) -> Array:
	var out := []
	for i in range(7, 16):
		var o := RACE_RECORD * i
		var nm := _record_name(b, o)
		if nm == "":
			continue
		var p := o + 2 + b.decode_u16(o)
		var mins := {}
		var maxs := {}
		for k in 6:
			mins[STAT_ORDER[k]] = b.decode_s16(p + 2 * k)
			maxs[STAT_ORDER[k]] = b.decode_s16(p + 14 + 2 * k)
		# Stat points at creation, max age and allowed alignments (1=G, 2=N, 4=E).
		var resist := []
		for k in 11:
			resist.append(b.decode_s16(p + 28 + 2 * k))
		out.append({"name": nm, "idx": i - 7, "min": mins, "max": maxs, "resist": resist, "points": b.decode_s16(p + 58),
			"maxage": b.decode_s16(p + 60), "align": b.decode_s16(p + 52),
			"size": b.decode_s16(p + 56), "expf": b.decode_float(p + 62)})
	return out


static func parse_guilds(b: PackedByteArray) -> Array:
	var out := []
	for i in range(16, 28):
		var o := RACE_RECORD * i
		var nm := _record_name(b, o)
		if nm == "":
			continue
		var p := o + 2 + b.decode_u16(o)
		var req := {}
		for k in 6:
			req[STAT_ORDER[k]] = b.decode_s16(p + 12 + 2 * k)
		var classes := []
		var caps := []
		for k in 19:
			classes.append(b.decode_float(p + 66 + 4 * k))
			caps.append(int(b.decode_float(p + 142 + 4 * k)))
		var abil := []
		for k in 7:
			abil.append(b.decode_float(p + 30 + 4 * k))
		# The field order is from OpenDejenol's MdrLoader.LoadGuilds (the original's T5584).
		out.append({"name": nm, "bit": i - 16, "hp": b.decode_s16(p), "ml": b.decode_s16(p + 2),
			"mh": b.decode_s16(p + 4), "expf": b.decode_float(p + 6),
			"req": req, "classes": classes, "caps": caps, "abil": abil, "align": b.decode_s16(p + 26),
			"quest": b.decode_s16(p + 64), "gold": b.decode_s16(p + 222), "usef": b.decode_float(p + 224),
			"attpl": b.decode_float(p + 228), "defpl": b.decode_float(p + 232),
			"admax": b.decode_s16(p + 236), "adevery": b.decode_float(p + 238),
			"racemask": b.decode_u16(p + 218)})
	return out


## Spells in MDATA2.MDR, 75 bytes per record.
static func parse_spells(b: PackedByteArray) -> Array:
	var out := []
	var seen := {}
	var count := b.size() / 75
	for i in range(1, count):
		var o := 75 * i
		var nm := _record_name(b, o)
		if nm == "" or nm.length() < 3:
			continue
		var p := o + 2 + b.decode_u16(o)
		if p + 22 > o + 75:
			continue
		var sp := {
			"name": nm, "id": b.decode_s16(p), "class": b.decode_s16(p + 2),
			"level": b.decode_s16(p + 4), "mana": b.decode_s16(p + 6),
			"dice": b.decode_s16(p + 12), "area": b.decode_s16(p + 14),
			"base": b.decode_s16(p + 16), "extra": b.decode_s16(p + 18),
			"target": b.decode_s16(p + 20),
			"rec": i,
			"resist": b.decode_s16(p + 36) if p + 38 <= o + 75 else -1,
			"reach": b.decode_s16(p + 12),
		}
		if int(sp["class"]) < 0 or int(sp["class"]) > 17 or int(sp["level"]) < 1 or int(sp["level"]) > 20:
			continue
		if seen.has(str(sp["id"]) + nm):
			continue
		seen[str(sp["id"]) + nm] = true
		sp["key"] = "s%d" % int(sp["id"]) if not seen.has(sp["id"]) else "s%d_%d" % [int(sp["id"]), i]
		seen[sp["id"]] = true
		out.append(sp)
	return out


## Dungeon maps in MDATA11.MDR, 20 bytes per record.
## First number = number of levels, then one record per level with the start record's number.
## Each cell is a VB Currency number (64 bit / 10000) used as a bit field:
##  0 wall to the east, 1 wall to the south, 2 door east, 3 door south, 4 secret door east,
##  5 secret door south, 12 stairs up, 13 stairs down, 14 teleporter,
##  17 rotator, 19 solid rock, 21 chute.
static func parse_maps(b: PackedByteArray) -> Array:
	var out := []
	if b.size() < 40:
		return out
	var count := b.decode_s16(0)
	for li in clampi(count, 0, 40):
		var start := b.decode_s16(20 * (li + 1)) - 1
		var o := 20 * start
		if start < 1 or o + 12 > b.size():
			break
		var w := b.decode_s16(o)
		var h := b.decode_s16(o + 2)
		var max_chutes := b.decode_s16(o + 8)
		var max_tele := b.decode_s16(o + 10)
		if w <= 0 or w > 60 or h <= 0 or h > 60 or 20 * (start + 1 + w * h) > b.size():
			break
		var cells := []
		var areas := []
		for k in w * h:
			cells.append(int(b.decode_s64(20 * (start + 1 + k) + 2) / 10000))
			areas.append(b.decode_s16(20 * (start + 1 + k)))
		# Room records: record no. id+1 after the cells describes room no. id.
		# Field 3 is the monster that has its lair in the room (0 = none).
		var area_count := b.decode_s16(o + 6)
		var lairs := {}
		var masks := {}
		for a in range(1, clampi(area_count + 3, 0, 200) + 1):
			var ao := 20 * (start + 1 + w * h + a)
			if ao + 6 > b.size():
				break
			var mid := b.decode_s16(ao + 4)
			if mid > 0 and mid < 1000:
				lairs[str(a - 1)] = mid
			# Which monster classes can come in the room (SpawnMask).
			masks[str(a - 1)] = b.decode_s32(ao)
		var ext := start + 1 + w * h
		var tele := []
		for t in clampi(max_tele, 0, 50):
			var to := 20 * (ext + 203 + t)
			if to + 10 > b.size():
				break
			var x := b.decode_s16(to)
			var y := b.decode_s16(to + 2)
			if x > 0 and y > 0 and x <= w and y <= h:
				tele.append([x - 1, y - 1, b.decode_s16(to + 4) - 1, b.decode_s16(to + 6) - 1,
					b.decode_s16(to + 8)])
		var chutes := []
		for t in clampi(max_chutes, 0, 50):
			var co := 20 * (ext + 204 + max_tele + t)
			if co + 6 > b.size():
				break
			var x := b.decode_s16(co)
			var y := b.decode_s16(co + 2)
			var drop := b.decode_s16(co + 4)
			if x > 0 and y > 0 and x <= w and y <= h and drop > 0 and drop < 20:
				chutes.append([x - 1, y - 1, drop])
		out.append({"w": w, "h": h, "cells": cells, "areas": areas, "lairs": lairs, "masks": masks,
			"tele": tele, "chutes": chutes, "nareas": area_count})
	return out


# --- Conversion to the game's own rules ---------------------------------

const GUILD_INFO := {
	"Nomad": {"atk": 2, "role": "warrior", "caster": "", "da": "Nomade"},
	"Warrior": {"atk": 2, "role": "warrior", "caster": "", "da": "Kriger"},
	"Paladin": {"atk": 1, "role": "cleric", "caster": "wis", "da": "Paladin"},
	"Ninja": {"atk": 2, "role": "thief", "caster": "", "da": "Ninja"},
	"Villain": {"atk": 1, "role": "thief", "caster": "int", "da": "Skurk"},
	"Seeker": {"atk": 1, "role": "cleric", "caster": "wis", "da": "Søger"},
	"Thief": {"atk": 1, "role": "thief", "caster": "", "da": "Tyv"},
	"Scavenger": {"atk": 1, "role": "thief", "caster": "", "da": "Ådselgraver"},
	"Mage": {"atk": -1, "role": "mage", "caster": "int", "da": "Mager"},
	"Sorcerer": {"atk": -1, "role": "mage", "caster": "int", "da": "Troldmand"},
	"Wizard": {"atk": -1, "role": "mage", "caster": "int", "da": "Heksemester"},
	"Healer": {"atk": 0, "role": "cleric", "caster": "wis", "da": "Helbreder"},
}
const RACE_DA := {"Human": "Menneske", "Elf": "Elver", "Giant": "Kæmpe", "Gnome": "Gnom",
	"Dwarf": "Dværg", "Ogre": "Ogre", "Morloch": "Morloch", "Osiri": "Osiri", "Troll": "Trold"}


static func convert_race(raw: Dictionary) -> Dictionary:
	var mods := {}
	for k in STAT_ORDER:
		var mid := (float(raw["min"][k]) + float(raw["max"][k])) / 2.0
		mods[k] = roundi(mid - 10.5)
	return {"name": RACE_DA.get(raw["name"], raw["name"]), "mods": mods, "min": raw["min"],
		"max": raw["max"], "mordor": true, "resist": raw.get("resist", []), "points": clampi(int(raw.get("points", 5)), 0, 20),
		"maxage": int(raw.get("maxage", 100)), "align": clampi(int(raw.get("align", 7)), 1, 7),
		"size": int(raw.get("size", 1)), "expf": float(raw.get("expf", 0.0)), "idx": int(raw.get("idx", 0))}


## Which spells a guild can learn, and at which level.
## Mordor stores a number per spell class: 0 = never, 1 = fastest.
## Which spells a guild can learn, and from which guild level (FRMCHAR3.BAS via
## OpenDejenol): spell level × the class's rate <= guild level / 2 + 0.5, and at most the class's cap.
static func _guild_spells(raw_guild: Dictionary, spells: Dictionary) -> Dictionary:
	var out := {}
	var classes: Array = raw_guild["classes"]
	var caps: Array = raw_guild.get("caps", [])
	for sid in spells:
		var sp: Dictionary = spells[sid]
		var cls := int(sp["mclass"])
		if cls < 0 or cls >= classes.size():
			continue
		var cap := int(caps[cls]) if cls < caps.size() else (1 if float(classes[cls]) > 0.0 else 0)
		if cap <= 0 or int(sp["level"]) > cap:
			continue
		var rate := float(classes[cls])
		if rate <= 0.0:
			rate = 1.0
		out[sid] = maxi(1, ceili(2.0 * int(sp["level"]) * rate - 1.0 - 0.0001))
	return out


static func convert_guild(raw: Dictionary, spells: Dictionary) -> Dictionary:
	var info: Dictionary = GUILD_INFO.get(raw["name"], {"atk": 0, "role": "warrior", "caster": "", "da": raw["name"]})
	var learn := _guild_spells(raw, spells)
	var caster := String(info["caster"])
	if learn.is_empty():
		caster = ""
	elif caster == "":
		caster = "int"
	var req := {}
	for k in STAT_ORDER:
		if int(raw["req"][k]) > 3:
			req[k] = int(raw["req"][k])
	var hit_die := clampi(int(raw["hp"]) * 2, 4, 14)
	var desc := "%d LP pr. niveau-terning, %d besværgelser" % [hit_die, learn.size()]
	if info["role"] == "thief":
		desc += ", desarmerer fælder"
	return {"name": info["da"], "hit_die": hit_die, "atk": info["atk"], "caster": caster,
		"min": req, "desc": desc + ".", "role": info["role"], "bit": raw["bit"],
		"xp_factor": 1.0, "spells": learn, "mordor": true,
		"align": clampi(int(raw.get("align", 7)), 1, 7),
		# The original's numbers (MDATA1), used by the rules in game.gd.
		"ah": int(raw["hp"]), "ml": int(raw.get("ml", 25)), "mh": int(raw.get("mh", 2)),
		"expf": float(raw.get("expf", 10.0)), "abil": raw.get("abil", []), "quest": int(raw.get("quest", 15)),
		"rate": raw.get("classes", []), "caps": raw.get("caps", []), "gold": int(raw.get("gold", 0)),
		"usef": float(raw.get("usef", 1.0)), "attpl": float(raw.get("attpl", 0.0)),
		"defpl": float(raw.get("defpl", 0.0)), "admax": int(raw.get("admax", 999)),
		"adevery": float(raw.get("adevery", 1.0)),
		# Which races the guild accepts (bit = the race's number in MDATA1), and all six requirements.
		"racemask": int(raw.get("racemask", 511)), "req6": raw.get("req", {})}


static func convert_spell(raw: Dictionary) -> Dictionary:
	var cls := int(raw["class"])
	var nm := String(raw["name"])
	var sp := {"name": nm, "level": int(raw["level"]), "mclass": cls,
		# Spell Damage Formula: Base and Power, for example Firebolt(10/1).
		"base": maxi(1, int(raw["base"])), "power": maxi(1, int(raw["extra"]) + 1),
		"mp": maxi(1, roundi(int(raw["mana"]) / 5.0)), "mordor": true, "u4": int(raw["mana"]),
		"rec": int(raw.get("rec", 0)), "resist": int(raw.get("resist", -1)),
		"special": int(raw["extra"]), "dmg2": int(raw["base"]),
		# The original's reach: Damage1 = number of groups, AffectGroup = at most this many monsters
		# in each group, Effect (100 = all or nothing, 75-99 = only one monster class).
		"ngroups": int(raw["area"]), "pergroup": int(raw["dice"]), "effect": int(raw.get("target", 0))}
	var n_dice := maxi(1, roundi(int(raw["dice"]) / 2.0))
	if cls <= 6:
		if int(raw["dice"]) <= 0 and int(raw["base"]) <= 0:
			return {}
		sp["type"] = "dmg_all" if int(raw["area"]) >= 3 else "dmg_one"
		sp["dice"] = [n_dice, 6, roundi(int(raw["base"]) / 5.0)]
		return sp
	var eff := int(raw.get("target", 0))
	var by_eff := {1: "cure_poison", 2: "cure_disease", 3: "levitate", 6: "protect", 7: "teleport",
		8: "displace", 9: "passwall", 10: "cure_par", 11: "detect_rock", 12: "depth", 13: "direction",
		16: "set_sanctuary", 17: "sanctuary", 18: "cure", 20: "revive", 21: "revive", 22: "revive",
		30: "unlock", 31: "unlock", 32: "unlock", 200: "heal_all", 203: "levitate_all", 206: "protect",
		4: "invisible", 5: "see_invisible", 204: "invisible_all", 14: "soul_search", 15: "retrieve_soul",
		19: "fate", 40: "bind", 41: "bind", 42: "bind", 150: "bind_life"}
	if cls >= 8 and cls != 11 and cls != 12 and by_eff.has(eff) and not (eff == 7 and cls == 9):
		sp["type"] = by_eff[eff]
		sp["eff"] = eff
		if eff == 18 or eff == 200:
			sp["dice"] = [maxi(1, roundi(int(raw["base"]) / 5.0)), 6, int(raw["extra"])]
		return sp
	if cls == 13 and eff >= 50 and eff < 62:
		sp["type"] = "resist"
		sp["eff"] = eff
		return sp
	if cls == 9 and eff == 7:
		return {}
	if cls == 7:
		# The charm spells: work like damage, but what they would have killed joins you.
		sp["type"] = "charm"
		sp["mtype"] = eff - 75 if eff >= 75 else -1
		sp["dice"] = [n_dice, 6, roundi(int(raw["base"]) / 5.0)]
		return sp
	if cls == 9:
		var low := nm.to_lower()
		if low.contains("raise") or low.contains("resurrect"):
			sp["type"] = "revive"
		elif low == "cure poison":
			sp["type"] = "cure_poison"
		elif low == "cure disease":
			sp["type"] = "cure_disease"
		elif int(raw["base"]) <= 0:
			return {}
		elif low.begins_with("mass"):
			sp["type"] = "heal_all"
			sp["dice"] = [maxi(1, roundi(int(raw["base"]) / 5.0)), 6, int(raw["extra"])]
		else:
			sp["type"] = "heal_one"
			sp["dice"] = [maxi(1, roundi(int(raw["base"]) / 5.0)), 6, int(raw["extra"])]
	elif cls == 11 or cls == 12:
		sp["type"] = "banish"
		sp["mtype"] = int(raw["target"]) - 75
		sp["dice"] = [maxi(2, n_dice), 8, roundi(int(raw["base"]) / 3.0)]
	elif cls == 17:
		sp["type"] = "protect"
	elif cls == 10 and (nm.to_lower().contains("feather") or nm.to_lower().contains("levitate")):
		# Float over pits, quicksand, water and chutes.
		sp["type"] = "levitate_all" if nm.to_lower().begins_with("mass") else "levitate"
	elif nm.to_lower() == "set sanctuary":
		sp["type"] = "set_sanctuary"
	elif nm.to_lower() == "sanctuary":
		sp["type"] = "sanctuary"
	elif nm.to_lower().contains("opening"):
		# Charm of Opening: opens magically locked chests.
		sp["type"] = "unlock"
	else:
		return {}
	return sp


# --- Conversion of items and monsters ------------------------------------

static func _guilds_for(mask: int) -> Array:
	var out := []
	for g in GUILD_BITS:
		for bit in GUILD_BITS[g]:
			if mask & (1 << int(bit)):
				out.append(g)
				break
	return out


## The original's prices are used directly (for example Bronze Sword 350, Copper Helm 75).
static func _price(raw: int) -> int:
	return maxi(1, raw)


static func convert_item(raw: Dictionary) -> Dictionary:
	var t: Array = ITEM_TYPES[int(raw["type"])]
	var slot: String = t[0]
	var atk := int(raw["atk"])
	var def := int(raw["def"])
	var it := {
		"name": raw["name"],
		"kind": t[1],
		"price": _price(int(raw["price"])),
		"level": maxi(0, int(raw["level"])),
		"rarity": maxi(0, int(raw["rarity"])),
		"mordor": true,
	}
	it["mask"] = int(raw["guilds"]) & 4095
	# For the Info view: the original's own numbers.
	it["raw_atk"] = atk
	it["raw_def"] = def
	it["mult"] = float(raw["mult"])
	it["hands"] = int(raw["hands"])
	it["use"] = maxi(0, int(raw.get("use", 0)))
	it["charges"] = maxi(0, int(raw.get("charges", 0)))
	it["special"] = int(raw.get("special", 0))
	it["spellid"] = int(raw.get("spellid", 0))
	it["spellidx"] = int(raw.get("spellidx", 0))
	it["spelllvl"] = int(raw.get("spelllvl", 0))
	it["itype"] = int(raw["type"])
	it["iabil"] = int(raw.get("iabil", 0)) & 63
	it["resfl"] = int(raw.get("resfl", 0)) & 2047
	it["rid"] = int(raw.get("rid", 0))
	it["cursed_flag"] = int(raw.get("cursed", 0)) != 0
	# Curse 2 (Ball and Chain and others) puts itself on when found (Loot.cs AttachesItself).
	it["cursed_type"] = int(raw.get("cursed", 0))
	it["classr"] = int(raw.get("classr", 0))
	it["aligns"] = int(raw.get("aligns", 1)) & 15
	if it["aligns"] == 0:
		it["aligns"] = 1
	if slot == "weapon":
		it["swings"] = clampi(int(raw.get("swings", 1)), 0, 9)
	var req := {}
	var mods := {}
	for k in mini(6, raw.get("req", []).size()):
		if int(raw["req"][k]) > 0:
			req[STAT_ORDER[k]] = int(raw["req"][k])
		if int(raw["mods"][k]) != 0:
			mods[STAT_ORDER[k]] = int(raw["mods"][k])
	it["req"] = req
	it["mods"] = mods
	var guilds := _guilds_for(int(raw["guilds"]))
	if guilds.size() >= 4:
		guilds = []
	it["guilds"] = guilds
	var hit := roundi(atk / 3.0)
	var ac := roundi(def / 3.0)
	match slot:
		"weapon":
			var mult := maxf(0.0, float(raw["mult"]))
			var top := maxi(2, roundi(4.0 * mult + maxf(0.0, atk) / 3.0))
			it["type"] = "weapon"
			it["slot"] = "weapon"
			it["dice"] = [1, top]
			if hit != 0:
				it["hit"] = hit
			if ac != 0:
				it["ac"] = ac
		"armor", "shield", "head", "extra":
			it["type"] = "armor"
			it["slot"] = slot
			it["ac"] = ac
			if hit != 0:
				it["hit"] = hit
		"potion":
			# As in the original: potions work through their spell and charges
			# (for example Potion of Healing = Minor Heal at level 15, 3 charges) or SpecialType.
			it["type"] = "misc"
			it["guilds"] = []
		_:
			it["type"] = "misc"
			it["guilds"] = []
	return it


static func convert_monster(raw: Dictionary) -> Dictionary:
	var t := int(raw["type"])
	var look: Array = MONSTER_TYPES.get(t, MONSTER_TYPES[0])
	var lv := int(raw["level"])
	var hp := clampi(roundi(sqrt(float(raw["hp"])) * 3.0), 3, 150)
	var avg_hp := maxi(2, hp)
	var top := 2 + roundi(sqrt(maxf(1.0, float(raw["dmg"]))) * 1.2)
	return {
		"name": raw["name"],
		"hp": [2, avg_hp - 1] if avg_hp > 2 else [1, 2],
		"atk": clampi(roundi(sqrt(maxf(0.0, float(raw["atk"]))) * 0.5), 0, 14),
		"dmg": [1, top, int(lv / 3.0)],
		"ac": clampi(roundi(sqrt(maxf(0.0, float(raw["def"]))) * 0.4) - 1, -1, 10),
		"xp": 5 + lv * lv * 4 + hp,
		"gold": [lv + 1, 10 * lv],
		"color": look[1],
		"shape": look[0],
		"size": 1.25 if BIG_TYPES.has(t) else 1.0,
		"mlevel": lv,
		"mtype": t,
		"mid": int(raw["id"]),
		"group": clampi(int(raw.get("group", 1)), 1, 4),
		"pic": int(raw.get("pic", 0)),
		"chance": raw.get("chance", [0, 0, 0]),
		"traps": int(raw.get("traps", 0)),
		"lock": clampi(int(raw.get("lock", 0)), 0, 100),
		"align": clampi(int(raw.get("align", 1)), 0, 2),
		"maxn": clampi(int(raw.get("maxn", 3)), 1, 20),
		"price": companion_price(raw),
		# The original's scale (used by the combat formulas from dejenol.com).
		"matk": maxi(0, int(raw["atk"])),
		"mdef": maxi(0, int(raw["def"])),
		"hp_avg": maxi(1, int(raw["hp"])),
		"str": clampi(int(raw.get("str", 10)), 1, 40),
		"glvl": maxi(1, int(raw["dmg"])),
		"dammod": clampf(float(raw.get("dammod", 1.0)), 0.5, 5.0),
		"resist": raw.get("resist", []),
		"aflags": int(raw.get("aflags", 0)),
		"pflags": int(raw.get("pflags", 0)),
		"msize": int(raw.get("msize", 1)),
		"goldf": int(raw.get("goldf", 0)),
		"drops": raw.get("drops", []),
		"droplvl": int(raw.get("droplvl", lv)),
		"itemch": int(raw.get("itemch", 0)),
		"dex": int(raw.get("dex", 10)),
		"con": int(raw.get("con", 10)),
		"boxes": raw.get("boxes", [0, 0, 0, 0]),
		"found": maxi(1, lv),
		"found0": lv,
		"sflags": int(raw.get("sflags", 0)),
		"mchance": int(raw.get("mchance", 0)),
		"sub": int(raw.get("sub", -1)),
		"ref": int(raw.get("ref", 0)),
		"strraw": int(raw.get("strraw", 0)),
		"resraw": raw.get("resraw", []),
		"glvl0": int(raw["dmg"]),
		"ctype": int(raw.get("ctype", -1)),
		"cmode": int(raw.get("cmode", 0)),
		"cid": int(raw.get("cid", 0)),
		"csub": int(raw.get("csub", 0)),
		"groups0": int(raw.get("groups0", 1)),
		"ingroup": maxi(1, int(raw.get("maxn", 1))),
	}


## The price in Confinement & Holding. Fitted to seven prices from the original
## (Kobold 49,216, Gredlan Rogue 57,586, Giant Owl 70,421, Black Bear 75,000,
## Giant Centipede 107,871, Giant Spider 109,163, Clean-Up 272,431): base price plus
## extra for hit points, attack, defense, resistances and special abilities.
static func companion_price(raw: Dictionary) -> int:
	var v := 5152 + 646 * int(raw["hp"]) + 1548 * maxi(0, int(raw["atk"])) \
		+ 872 * maxi(0, int(raw["def"])) + 278 * int(raw.get("res", 0)) \
		+ 47800 * int(raw.get("abil", 0)) + 20083 * int(raw.get("poison", 0))
	return maxi(1000, v)


## Which of the game's depths does a Mordor level belong to?
static func depth_for_level(lv: int) -> int:
	if lv <= 2:
		return 1
	if lv <= 5:
		return 2
	if lv <= 9:
		return 3
	return 4


## Read a Mordor folder. Returns {"ok", "msg", "data"}.
static func import_folder(folder: String) -> Dictionary:
	var paths := {}
	for f in DATA_FILES:
		paths[f] = find_file(folder, f)
	if paths["MDATA3.MDR"] == "" or paths["MDATA5.MDR"] == "":
		return {"ok": false, "msg": Lang.t("Fandt ikke MDATA3.MDR og MDATA5.MDR i %s eller dens DATA-mappe.") % folder}
	var raw_items := parse_items(FileAccess.get_file_as_bytes(paths["MDATA3.MDR"]))
	var raw_mons := parse_monsters(FileAccess.get_file_as_bytes(paths["MDATA5.MDR"]))
	if raw_items.size() < 50 or raw_mons.size() < 50:
		return {"ok": false, "msg": Lang.t("Filerne kunne ikke læses som Mordor v1.1-data.")}

	var items := {}
	for r in raw_items:
		items["m%d" % int(r["id"])] = convert_item(r)
	var monsters := []
	for r in raw_mons:
		monsters.append(convert_monster(r))

	var spells := {}
	if paths["MDATA2.MDR"] != "":
		for r in parse_spells(FileAccess.get_file_as_bytes(paths["MDATA2.MDR"])):
			var sp := convert_spell(r)
			if not sp.is_empty():
				spells[String(r.get("key", "s%d" % int(r["id"])))] = sp
	var races := {}
	var guilds := {}
	if paths["MDATA1.MDR"] != "":
		var b1 := FileAccess.get_file_as_bytes(paths["MDATA1.MDR"])
		for r in parse_races(b1):
			races["r_" + String(r["name"]).to_lower()] = convert_race(r)
		for r in parse_guilds(b1):
			guilds["g_" + String(r["name"]).to_lower()] = convert_guild(r, spells)
	var maps := []
	if paths["MDATA11.MDR"] != "":
		maps = parse_maps(FileAccess.get_file_as_bytes(paths["MDATA11.MDR"]))

	var data := {"version": CACHE_VERSION, "source": folder, "items": items, "monster_list": monsters,
		"spells": spells, "races": races, "guilds": guilds, "maps": maps}
	var msg := Lang.t("Indlæst %d genstande, %d monstre, %d besværgelser, %d racer, %d gilder og %d dungeon-niveauer.") % [
		items.size(), monsters.size(), spells.size(), races.size(), guilds.size(), maps.size()]
	return {"ok": true, "data": data, "msg": msg}


static func save_cache(data: Dictionary) -> void:
	var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_to_json(data)))
		f.close()
	keep_copy(String(data.get("source", "")))


## Put a copy of the data files in the user folder, so the data can be read again after an update,
## even if the original folder has been moved or deleted. The copy stays on the player's own
## machine. Does nothing if the folder does not exist, or the files are already copied.
static func keep_copy(folder: String) -> void:
	if folder == "":
		return
	var dest := ProjectSettings.globalize_path(KEEP_DIR).path_join("DATA")
	for fname in DATA_FILES:
		var src := find_file(folder, fname)
		if src == "":
			continue
		var to := dest.path_join(fname)
		if src.simplify_path() == to.simplify_path():
			continue
		if FileAccess.file_exists(to) and FileAccess.get_modified_time(to) >= FileAccess.get_modified_time(src) \
				and _file_size(to) == _file_size(src):
			continue
		DirAccess.make_dir_recursive_absolute(dest)
		DirAccess.copy_absolute(src, to)


static func _file_size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return -1
	var n := f.get_length()
	f.close()
	return n


static func load_cache() -> Dictionary:
	if not FileAccess.file_exists(CACHE_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CACHE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var out := _from_json(parsed)
	var source := String(parsed.get("source", ""))
	if not out.is_empty():
		# Older installations have no copy yet: make it while the folder still exists.
		keep_copy(source)
		return out
	# Old cache from an earlier version: load the Mordor folder again by itself. If the folder is
	# gone, the copy in the user folder is used (the source is still listed as the original folder).
	var result := {}
	if source != "":
		result = import_folder(source)
	if not result.get("ok", false):
		result = import_folder(ProjectSettings.globalize_path(KEEP_DIR))
		if result.get("ok", false) and source != "":
			result["data"]["source"] = source
	if result.get("ok", false):
		save_cache(result["data"])
		var again = JSON.parse_string(FileAccess.get_file_as_string(CACHE_PATH))
		if typeof(again) == TYPE_DICTIONARY:
			out = _from_json(again)
	return out


static func clear_cache() -> void:
	if FileAccess.file_exists(CACHE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE_PATH))


# JSON does not know Color, so colours are saved as text and numbers as decimals.
static func _to_json(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	for m in out.get("monster_list", []):
		m["color"] = (m["color"] as Color).to_html()
	return out


static func _ints(d: Dictionary, keys: Array) -> void:
	for k in keys:
		if d.has(k):
			if d[k] is Array:
				var arr: Array = d[k]
				for i in arr.size():
					if arr[i] is float:
						arr[i] = int(arr[i])
			elif d[k] is float:
				d[k] = int(d[k])


static func _from_json(data: Dictionary) -> Dictionary:
	if int(data.get("version", 0)) < CACHE_VERSION:
		return {}
	for m in data.get("monster_list", []):
		m["color"] = Color.html(String(m["color"]))
		_ints(m, ["atk", "ac", "xp", "mlevel", "mtype", "mid", "group", "pic", "hp", "dmg", "gold",
			"chance", "traps", "lock", "align", "maxn", "price", "matk", "mdef", "hp_avg", "str", "glvl",
			"resist", "aflags", "pflags", "msize", "found", "goldf", "dex", "boxes", "drops", "droplvl", "itemch",
			"sflags", "mchance", "sub", "ref", "strraw", "resraw", "glvl0", "found0", "ctype", "cmode", "cid", "csub",
			"groups0", "ingroup", "con"])
	for id in data.get("items", {}):
		var itm: Dictionary = data["items"][id]
		_ints(itm, ["price", "level", "rarity", "hit", "ac", "mask", "dice", "heal", "mana",
			"raw_atk", "raw_def", "hands", "swings", "use", "aligns", "charges", "rid", "itype",
			"special", "spellid", "spelllvl", "spellidx", "iabil", "resfl", "cursed_type", "classr"])
		for key in ["req", "mods"]:
			if typeof(itm.get(key)) == TYPE_DICTIONARY:
				for st in itm[key]:
					itm[key][st] = int(itm[key][st])
	for id in data.get("spells", {}):
		_ints(data["spells"][id], ["level", "mclass", "mp", "mtype", "dice", "base", "power", "u4", "rec", "eff",
			"resist", "special", "dmg2"])
	for id in data.get("races", {}):
		var r: Dictionary = data["races"][id]
		_ints(r, ["points", "maxage", "align", "size", "idx"])
		for k in ["mods", "min", "max"]:
			var d: Dictionary = r[k]
			for s in d:
				d[s] = int(d[s])
	for id in data.get("guilds", {}):
		var g: Dictionary = data["guilds"][id]
		_ints(g, ["hit_die", "atk", "bit", "align", "ah", "ml", "mh", "quest", "gold", "admax", "caps", "racemask"])
		if g.has("req6"):
			for s6 in g["req6"]:
				g["req6"][s6] = int(g["req6"][s6])
		for k in ["min", "spells"]:
			var d: Dictionary = g[k]
			for s in d:
				d[s] = int(d[s])
	for m in data.get("maps", []):
		_ints(m, ["w", "h", "cells", "areas", "nareas"])
		var lairs: Dictionary = m.get("lairs", {})
		for a in lairs:
			lairs[a] = int(lairs[a])
		var masks: Dictionary = m.get("masks", {})
		for a in masks:
			masks[a] = int(masks[a])
		for k in ["tele", "chutes"]:
			for e in m[k]:
				for i in e.size():
					e[i] = int(e[i])
	return data
