class_name SoundFont2
extends RefCounted
## En SoundFont 2 (.sf2) læst ind: presets, instrumenter, zoner og samples.
## Bruges af Sf2Render til at spille originalens MIDI-numre (fra spillerens egen Mordor-kopi)
## med en rigtig SoundFont i stedet for den lille indbyggede synth.
## Formatet: SoundFont 2.04-specifikationen (RIFF "sfbk" med LIST INFO/sdta/pdta).

## Generatornumre fra specifikationen (afsnit 8.1.2).
const G_START_OFS := 0
const G_END_OFS := 1
const G_LOOP_START_OFS := 2
const G_LOOP_END_OFS := 3
const G_START_COARSE := 4
const G_FILTER_FC := 8
const G_FILTER_Q := 9
const G_MODENV_TO_FC := 11
const G_END_COARSE := 12
const G_PAN := 17
const G_MODENV_DELAY := 25
const G_MODENV_ATTACK := 26
const G_MODENV_HOLD := 27
const G_MODENV_DECAY := 28
const G_MODENV_SUSTAIN := 29
const G_MODENV_RELEASE := 30
const G_VOLENV_DELAY := 33
const G_VOLENV_ATTACK := 34
const G_VOLENV_HOLD := 35
const G_VOLENV_DECAY := 36
const G_VOLENV_SUSTAIN := 37
const G_VOLENV_RELEASE := 38
const G_KEY_TO_HOLD := 39
const G_KEY_TO_DECAY := 40
const G_INSTRUMENT := 41
const G_KEY_RANGE := 43
const G_VEL_RANGE := 44
const G_LOOP_START_COARSE := 45
const G_KEYNUM := 46
const G_VELOCITY := 47
const G_ATTENUATION := 48
const G_LOOP_END_COARSE := 50
const G_COARSE_TUNE := 51
const G_FINE_TUNE := 52
const G_SAMPLE_ID := 53
const G_SAMPLE_MODES := 54
const G_SCALE_TUNING := 56
const G_EXCLUSIVE := 57
const G_ROOT_KEY := 58

## Standardværdier for de generatorer, vi bruger (resten er 0).
const DEFAULTS := {
	G_FILTER_FC: 13500, G_MODENV_DELAY: -12000, G_MODENV_ATTACK: -12000,
	G_MODENV_HOLD: -12000, G_MODENV_DECAY: -12000, G_MODENV_RELEASE: -12000,
	G_VOLENV_DELAY: -12000, G_VOLENV_ATTACK: -12000, G_VOLENV_HOLD: -12000,
	G_VOLENV_DECAY: -12000, G_VOLENV_RELEASE: -12000, G_SCALE_TUNING: 100,
	G_ROOT_KEY: -1, G_KEYNUM: -1, G_VELOCITY: -1,
}

## Generatorer, der ikke lægges sammen mellem preset og instrument (områder og
## instrumentets egne valg).
const NOT_ADDITIVE := [G_KEY_RANGE, G_VEL_RANGE, G_INSTRUMENT, G_SAMPLE_ID, G_SAMPLE_MODES,
	G_EXCLUSIVE, G_ROOT_KEY, G_KEYNUM, G_VELOCITY, G_START_OFS, G_END_OFS, G_LOOP_START_OFS,
	G_LOOP_END_OFS, G_START_COARSE, G_END_COARSE, G_LOOP_START_COARSE, G_LOOP_END_COARSE]

## Standard-modulatorerne fra spec 8.4, som afhænger af tonen selv (styrke). Kanalens
## volumen, expression og panorering regnes i Sf2Render for hele kanalen.
const DEFAULT_MODS := [
	[0x0502, G_ATTENUATION, 960, 0, 0],  # anslag -> dæmpning (konkav)
	[0x0102, G_FILTER_FC, -2400, 0, 0],  # anslag -> filter
]

var ok := false
## 16-bit samples som rå bytes (smpl-chunken).
var _smpl := PackedByteArray()
## Presets efter bank * 128 + program: [ {lo, hi, vlo, vhi, gens: {}} for hver zone ]
var _presets := {}
## Instrumenter: [ [zone, ...], ... ] hvor zone = {lo, hi, vlo, vhi, gens: {}}
var _instruments: Array = []
## Samples: {start, end, loop_start, loop_end, rate, root, corr}
var _samples: Array = []
## Samples omsat til float, efter sample-nummer.
var _floats := {}


static func load_file(path: String) -> SoundFont2:
	var sf := SoundFont2.new()
	if not FileAccess.file_exists(path):
		return sf
	sf.parse(FileAccess.get_file_as_bytes(path))
	return sf


func parse(b: PackedByteArray) -> void:
	ok = false
	if b.size() < 12 or b.slice(0, 4).get_string_from_ascii() != "RIFF" \
			or b.slice(8, 12).get_string_from_ascii() != "sfbk":
		return
	var chunks := {}
	var o := 12
	while o + 8 <= b.size():
		var id := b.slice(o, o + 4).get_string_from_ascii()
		var n := b.decode_u32(o + 4)
		if id == "LIST":
			var kind := b.slice(o + 8, o + 12).get_string_from_ascii()
			var p := o + 12
			var end := mini(o + 8 + n, b.size())
			while p + 8 <= end:
				var sid := b.slice(p, p + 4).get_string_from_ascii()
				var sn := b.decode_u32(p + 4)
				chunks[kind + "/" + sid] = [p + 8, sn]
				p += 8 + sn + (sn % 2)
		o += 8 + n + (n % 2)
	for need in ["sdta/smpl", "pdta/phdr", "pdta/pbag", "pdta/pgen", "pdta/inst",
			"pdta/ibag", "pdta/igen", "pdta/shdr"]:
		if not chunks.has(need):
			return
	var sm: Array = chunks["sdta/smpl"]
	_smpl = b.slice(int(sm[0]), int(sm[0]) + int(sm[1]))

	# Samples (46 bytes pr. post, den sidste er "EOS").
	var sh: Array = chunks["pdta/shdr"]
	var count := int(sh[1]) / 46 - 1
	for i in count:
		var q := int(sh[0]) + i * 46
		_samples.append({
			"start": b.decode_u32(q + 20), "end": b.decode_u32(q + 24),
			"loop_start": b.decode_u32(q + 28), "loop_end": b.decode_u32(q + 32),
			"rate": b.decode_u32(q + 36), "root": b[q + 40], "corr": b.decode_s8(q + 41),
		})

	# Instrumenter: inst -> ibag -> igen.
	var ibags := _bags(b, chunks["pdta/ibag"])
	var igens := _gens(b, chunks["pdta/igen"])
	var imods := _mods(b, chunks["pdta/imod"]) if chunks.has("pdta/imod") else []
	var ins: Array = chunks["pdta/inst"]
	var ninst := int(ins[1]) / 22
	for i in ninst - 1:
		var q := int(ins[0]) + i * 22
		var bag0 := b.decode_u16(q + 20)
		var bag1 := b.decode_u16(q + 22 + 20)
		_instruments.append(_zones(ibags, igens, imods, bag0, bag1, G_SAMPLE_ID))

	# Presets: phdr -> pbag -> pgen.
	var pbags := _bags(b, chunks["pdta/pbag"])
	var pgens := _gens(b, chunks["pdta/pgen"])
	var pmods := _mods(b, chunks["pdta/pmod"]) if chunks.has("pdta/pmod") else []
	var ph: Array = chunks["pdta/phdr"]
	var nph := int(ph[1]) / 38
	for i in nph - 1:
		var q := int(ph[0]) + i * 38
		var program := b.decode_u16(q + 20)
		var bank := b.decode_u16(q + 22)
		var bag0 := b.decode_u16(q + 24)
		var bag1 := b.decode_u16(q + 38 + 24)
		_presets[bank * 128 + program] = _zones(pbags, pgens, pmods, bag0, bag1, G_INSTRUMENT)
	ok = not _presets.is_empty()


static func _bags(b: PackedByteArray, c: Array) -> Array:
	var out := []
	for i in int(c[1]) / 4:
		out.append([b.decode_u16(int(c[0]) + i * 4), b.decode_u16(int(c[0]) + i * 4 + 2)])
	return out


## Modulatorer (10 bytes): [kilde, mål, mængde, mængde-kilde, transform].
static func _mods(b: PackedByteArray, c: Array) -> Array:
	var out := []
	for i in int(c[1]) / 10:
		var q := int(c[0]) + i * 10
		out.append([b.decode_u16(q), b.decode_u16(q + 2), b.decode_s16(q + 4),
			b.decode_u16(q + 6), b.decode_u16(q + 8)])
	return out


static func _gens(b: PackedByteArray, c: Array) -> Array:
	var out := []
	for i in int(c[1]) / 4:
		var q := int(c[0]) + i * 4
		var oper := b.decode_u16(q)
		# Områder er to bytes (lo, hi); alt andet er et 16-bit tal med fortegn.
		if oper == G_KEY_RANGE or oper == G_VEL_RANGE:
			out.append([oper, b[q + 2], b[q + 3]])
		else:
			out.append([oper, b.decode_s16(q + 2), 0])
	return out


## Zonerne mellem to bags. En første zone uden terminal-generator (instrument eller sample)
## er global, og dens værdier gælder for de andre zoner, der ikke selv sætter dem.
static func _zones(bags: Array, gens: Array, mods: Array, bag0: int, bag1: int, terminal: int) -> Array:
	var zones := []
	var global := {}
	var global_mods := []
	for z in range(bag0, bag1):
		if z + 1 >= bags.size():
			break
		var g := {}
		var lo := 0
		var hi := 127
		var vlo := 0
		var vhi := 127
		var zm := []
		for k in range(int(bags[z][1]), int(bags[z + 1][1])):
			if k < mods.size():
				zm.append(mods[k])
		for k in range(int(bags[z][0]), int(bags[z + 1][0])):
			if k >= gens.size():
				break
			var e: Array = gens[k]
			var oper := int(e[0])
			if oper == G_KEY_RANGE:
				lo = int(e[1])
				hi = int(e[2])
			elif oper == G_VEL_RANGE:
				vlo = int(e[1])
				vhi = int(e[2])
			else:
				g[oper] = int(e[1])
		if not g.has(terminal):
			if z == bag0:
				global = g
				global["_lo"] = lo
				global["_hi"] = hi
				global["_vlo"] = vlo
				global["_vhi"] = vhi
				global_mods = zm
			continue
		var merged := global.duplicate()
		for k in g:
			merged[k] = g[k]
		if not g.has(G_KEY_RANGE) and global.has("_lo") and lo == 0 and hi == 127:
			lo = int(global["_lo"])
			hi = int(global["_hi"])
		if global.has("_vlo") and vlo == 0 and vhi == 127:
			vlo = int(global["_vlo"])
			vhi = int(global["_vhi"])
		merged.erase("_lo")
		merged.erase("_hi")
		merged.erase("_vlo")
		merged.erase("_vhi")
		# Zonens modulatorer erstatter den globale zones med samme kilde, mål og mængde-kilde.
		var mm := []
		for gm in global_mods:
			var same := false
			for m in zm:
				if _same_mod(m, gm):
					same = true
					break
			if not same:
				mm.append(gm)
		mm.append_array(zm)
		zones.append({"lo": lo, "hi": hi, "vlo": vlo, "vhi": vhi, "gens": merged, "mods": mm})
	return zones


static func _same_mod(a: Array, b: Array) -> bool:
	return int(a[0]) == int(b[0]) and int(a[1]) == int(b[1]) and int(a[3]) == int(b[3]) \
		and int(a[4]) == int(b[4])


## Konkav kurve fra spec 8.2.1 (som FluidSynth): 0..1 -> 0..1.
static func concave(x: float) -> float:
	if x >= 1.0:
		return 1.0
	if x <= 0.0:
		return 0.0
	return clampf(-(400.0 / 960.0) * log(pow(1.0 - x, 2.0)) / log(10.0), 0.0, 1.0)


## En modulatorkilde (spec 8.2) ud fra tonens anslag og tonehøjde. CC-kilder og andre
## controllere giver null (de bruges ikke her).
static func mod_source(src: int, vel: int, key: int) -> Variant:
	var idx := src & 127
	if src & 0x80:
		return null
	var x := 0.0
	match idx:
		0:
			return 1.0
		2:
			x = vel / 127.0
		3:
			x = key / 127.0
		_:
			return null
	if (src >> 8) & 1:
		x = 1.0 - x
	var bipolar := ((src >> 9) & 1) == 1
	var kind := src >> 10
	var y := x
	match kind:
		1:
			if bipolar:
				y = concave(2.0 * x - 1.0) if x >= 0.5 else -concave(1.0 - 2.0 * x)
				return y
			y = concave(x)
		2:
			if bipolar:
				y = (1.0 - concave(1.0 - (2.0 * x - 1.0))) if x >= 0.5 else -(1.0 - concave(1.0 - (1.0 - 2.0 * x)))
				return y
			y = 1.0 - concave(1.0 - x)
		3:
			y = 1.0 if x >= 0.5 else 0.0
	if bipolar:
		return 2.0 * y - 1.0
	return y


## Modulatorernes bidrag til generatorerne for én tone: {generator: tillæg}.
static func mod_values(mods: Array, vel: int, key: int) -> Dictionary:
	var out := {}
	for m in mods:
		var dest := int(m[1])
		if dest & 0x8000:
			continue
		var a: Variant = mod_source(int(m[0]), vel, key)
		if a == null:
			continue
		var amt := 1.0
		if int(m[3]) != 0:
			var bsrc: Variant = mod_source(int(m[3]), vel, key)
			if bsrc == null:
				continue
			amt = float(bsrc)
		out[dest] = float(out.get(dest, 0.0)) + float(m[2]) * float(a) * amt
	return out


func has_preset(bank: int, program: int) -> bool:
	return _presets.has(bank * 128 + program)


## De zoner, der skal spille for en tone: én pr. instrumentzone, der passer på tone og styrke.
## Hver post: {gens: samlede generatorer, sample: nummer, id: fast nøgle til cache}.
func voices(bank: int, program: int, key: int, vel: int) -> Array:
	var pk := bank * 128 + program
	if not _presets.has(pk):
		# Ukendt program: prøv bank 0 (eller trommesættet 0 i bank 128).
		pk = (bank * 128) if bank == 128 else program
		if not _presets.has(pk):
			pk = 0
			if not _presets.has(pk):
				return []
	var out := []
	var pzones: Array = _presets[pk]
	for pi in pzones.size():
		var pz: Dictionary = pzones[pi]
		if key < int(pz["lo"]) or key > int(pz["hi"]) or vel < int(pz["vlo"]) or vel > int(pz["vhi"]):
			continue
		var pg: Dictionary = pz["gens"]
		var inst := int(pg[G_INSTRUMENT])
		if inst < 0 or inst >= _instruments.size():
			continue
		var izones: Array = _instruments[inst]
		for zi in izones.size():
			var iz: Dictionary = izones[zi]
			if key < int(iz["lo"]) or key > int(iz["hi"]) or vel < int(iz["vlo"]) or vel > int(iz["vhi"]):
				continue
			var ig: Dictionary = iz["gens"]
			var sid := int(ig[G_SAMPLE_ID])
			if sid < 0 or sid >= _samples.size():
				continue
			var g := {}
			for k in DEFAULTS:
				g[k] = DEFAULTS[k]
			for k in ig:
				g[k] = ig[k]
			# Presetets generatorer lægges til instrumentets (spec 9.4).
			for k in pg:
				if k in NOT_ADDITIVE:
					continue
				g[k] = int(g.get(k, 0)) + int(pg[k])
			# Modulatorer (spec 9.5): standard, erstattet af instrumentets, plus presetets.
			var mods := []
			for dm in DEFAULT_MODS:
				var same := false
				for m in iz["mods"]:
					if _same_mod(m, dm):
						same = true
						break
				if not same:
					mods.append(dm)
			mods.append_array(iz["mods"])
			mods.append_array(pz["mods"])
			out.append({"gens": g, "mods": mods, "sample": sid, "id": "%d.%d.%d.%d" % [pk, pi, inst, zi]})
	return out


func sample_info(sid: int) -> Dictionary:
	return _samples[sid]


## Samplets data som float (-1..1), fra start til slut i smpl-chunken.
func sample_data(sid: int) -> PackedFloat32Array:
	if _floats.has(sid):
		return _floats[sid]
	var s: Dictionary = _samples[sid]
	var a := int(s["start"])
	var e := mini(int(s["end"]), _smpl.size() / 2)
	var out := PackedFloat32Array()
	out.resize(maxi(0, e - a) + 2)
	for i in range(a, e):
		out[i - a] = _smpl.decode_s16(i * 2) / 32768.0
	_floats[sid] = out
	return out
