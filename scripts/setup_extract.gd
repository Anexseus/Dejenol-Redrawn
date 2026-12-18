class_name SetupExtract
extends RefCounted
## Henter Mordor-filerne direkte ud af en installer (MordorSetup2026.exe, MordorDemoSetup.exe).
## Begge er lavet med Tarma InstallMate: efter mærket "tiz3" ligger én rå LZMA-strøm, og i den
## ligger filerne ukomprimeret. Først kommer en filtabel ("file"-poster med navn, id og
## størrelse), derefter hver fil bag et "tzf3"-hoved med samme id (selve filen 0x40 efter).
## Strømmen pakkes kun ud, så langt som de ønskede filer ligger.

## Filer, spillet bruger (data, monsterbilleder, originalens grafik).
const WANT := ["MDATA1.MDR", "MDATA2.MDR", "MDATA3.MDR", "MDATA5.MDR", "MDATA11.MDR", "MORDOR.EXE", "MG11.DLL"]


## Er filen en installer, vi kan læse? (Kun hovedet læses.)
static func is_setup(path: String) -> bool:
	return _stream_start(path) >= 0


## Find LZMA-strømmen: efter "tiz3" står egenskabsbyten 0x5D og en ordbogsstørrelse.
static func _stream_start(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 0x1000:
		return -1
	var len := f.get_length()
	# Mærket ligger i en sektion (.tsuarch) eller efter exe'ens egen del; læs i bidder.
	# Der kan være flere strømme (installerens eget program og selve filerne): tag den største.
	var chunk := 1 << 20
	var pos := 0
	var tag := "tiz3".to_ascii_buffer()
	var best := -1
	var best_size := -1
	while pos < len:
		f.seek(pos)
		var b := f.get_buffer(mini(chunk + 256, len - pos))
		var i := 0
		while true:
			i = _find(b, tag, i)
			if i < 0 or i >= chunk:
				break
			var k := i + 0x38
			if k + 6 <= b.size() and b[k] == 0x5D and b[k + 1] == 0 and b[k + 2] == 0 and b[k + 5] == 0:
				var dsz := b[k + 1] | (b[k + 2] << 8) | (b[k + 3] << 16) | (b[k + 4] << 24)
				var size := b.decode_u32(i + 0x10)
				if dsz >= 0x10000 and dsz <= 0x10000000 and size > best_size:
					best = pos + k
					best_size = size
			i += 4
		pos += chunk
	return best


static func _find(b: PackedByteArray, pat: PackedByteArray, from: int) -> int:
	var n := pat.size()
	var last := b.size() - n
	var first := pat[0]
	var i := b.find(first, from)
	while i >= 0 and i <= last:
		var ok := true
		for j in range(1, n):
			if b[i + j] != pat[j]:
				ok = false
				break
		if ok:
			return i
		i = b.find(first, i + 1)
	return -1


## Pak filerne ud i `dest`/DATA (MDR) og `dest` (resten). Returnerer {"ok", "msg", "files"}.
## `progress` kaldes med (byte pakket ud) undervejs (fra en tråd: brug call_deferred).
static func extract(path: String, dest: String, progress: Callable = Callable(), names: Array = WANT) -> Dictionary:
	var start := _stream_start(path)
	if start < 0:
		return {"ok": false, "msg": Lang.t("Filen er ikke en Mordor-installer, spillet kan læse."), "files": []}
	var f := FileAccess.open(path, FileAccess.READ)
	f.seek(start)
	var src := f.get_buffer(f.get_length() - start)
	var dec := Lzma.new()
	dec.begin(src)
	var table := {}       # id (hex) -> [navn, størrelse]
	var found := {}       # navn -> PackedByteArray
	var scan_t := 0       # så langt filtabellen er gennemsøgt
	var scan_h := 0       # så langt filhovederne er gennemsøgt
	var step := 1 << 20
	var target := step
	var file_tag := "file".to_ascii_buffer()
	var hdr_tag := "tzf3".to_ascii_buffer()
	while true:
		var more := dec.run(target)
		var out := dec.out
		# Filtabellen: "file" 0 0 0 0, id (8), ..., størrelse ved +0x3C, navnelængde ved +0x54.
		var i := scan_t
		while true:
			i = _find(out, file_tag, i)
			if i < 0 or i + 0x98 > out.size():
				break
			if out[i + 4] == 0 and out[i + 5] == 0 and out[i + 6] == 0 and out[i + 7] == 0:
				var n := out.decode_u32(i + 0x54)
				if n > 0 and n < 64:
					var nm := out.slice(i + 0x58, i + 0x58 + n).get_string_from_ascii().to_upper()
					if nm in names and not found.has(nm):
						table[out.slice(i + 8, i + 16).hex_encode()] = [nm, out.decode_u32(i + 0x3C)]
			i += 4
		scan_t = maxi(scan_t, out.size() - 0x100)
		# Filerne selv: "tzf3" 0 0 0 0 id, data fra +0x40. Et hoved, hvis fil ikke er færdig endnu,
		# søges igen næste gang.
		var j := scan_h
		while not table.is_empty():
			j = _find(out, hdr_tag, j)
			if j < 0 or j + 16 > out.size():
				scan_h = maxi(scan_h, out.size() - 0x40)
				break
			var key := out.slice(j + 8, j + 16).hex_encode()
			if table.has(key):
				var nm: String = table[key][0]
				var sz: int = table[key][1]
				if j + 0x40 + sz > out.size():
					scan_h = j
					break
				found[nm] = out.slice(j + 0x40, j + 0x40 + sz)
				table.erase(key)
			j += 4
			scan_h = j
		if progress.is_valid():
			progress.call(out.size())
		if found.size() == names.size() or not more:
			break
		target += step
	if names == WANT and (not found.has("MDATA3.MDR") or not found.has("MDATA5.MDR")):
		return {"ok": false, "msg": Lang.t("Fandt ikke MDATA3.MDR og MDATA5.MDR i installeren."), "files": found.keys()}
	if found.is_empty():
		return {"ok": false, "msg": Lang.t("Installeren indeholder ikke de filer, spillet skal bruge."), "files": []}
	DirAccess.make_dir_recursive_absolute(dest.path_join("DATA"))
	for nm in found:
		var sub: String = "DATA" if String(nm).ends_with(".MDR") or nm == "MG11.DLL" else ""
		var fp := dest.path_join(sub).path_join(nm) if sub != "" else dest.path_join(nm)
		var w := FileAccess.open(fp, FileAccess.WRITE)
		if w != null:
			w.store_buffer(found[nm])
			w.close()
	return {"ok": true, "msg": "", "files": found.keys()}
