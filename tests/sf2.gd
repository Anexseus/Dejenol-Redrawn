extends SceneTree
## The SoundFont player without the original data: GeneralUser GS is read, and a small MIDI track
## (made here) becomes stereo audio with the right notes and channel volume.
var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


static func _vl(v: int) -> PackedByteArray:
	var out := PackedByteArray([v & 127])
	v >>= 7
	while v > 0:
		out.insert(0, (v & 127) | 128)
		v >>= 7
	return out


## Type 0, 480 ticks per quarter note, 120 bpm: events = [[delta, bytes...], ...]
static func _midi(events: Array) -> PackedByteArray:
	var trk := PackedByteArray()
	for e in events:
		trk.append_array(_vl(int(e[0])))
		for i in range(1, e.size()):
			trk.append(int(e[i]))
	trk.append_array(PackedByteArray([0, 0xFF, 0x2F, 0]))
	var b := "MThd".to_ascii_buffer()
	b.append_array(PackedByteArray([0, 0, 0, 6, 0, 0, 0, 1, 1, 0xE0]))
	b.append_array("MTrk".to_ascii_buffer())
	var n := trk.size()
	b.append_array(PackedByteArray([(n >> 24) & 255, (n >> 16) & 255, (n >> 8) & 255, n & 255]))
	b.append_array(trk)
	return b


## The strongest frequency in a piece of the sound (simple DFT over a range).
static func _peak_freq(st: AudioStreamWAV, from_s: float, lo: float, hi: float) -> float:
	var rate := st.mix_rate
	var n := 4096
	var i0 := int(from_s * rate)
	var best := 0.0
	var best_f := 0.0
	var f := lo
	while f <= hi:
		var re := 0.0
		var im := 0.0
		for i in n:
			var s := st.data.decode_s16((i0 + i) * 4) / 32768.0
			re += s * cos(TAU * f * i / rate)
			im += s * sin(TAU * f * i / rate)
		var m := re * re + im * im
		if m > best:
			best = m
			best_f = f
		f += 1.0
	return best_f


static func _rms(st: AudioStreamWAV, a: float, b: float) -> float:
	var sum := 0.0
	var i0 := int(a * st.mix_rate)
	var i1 := int(b * st.mix_rate)
	for i in range(i0, i1):
		var s := st.data.decode_s16(i * 4) / 32768.0
		sum += s * s
	return sqrt(sum / maxi(1, i1 - i0))


func _run() -> void:
	var sf := SoundFont2.load_file("res://soundfont/GeneralUser-GS.sf2")
	check(sf.ok, "GeneralUser GS er læst")
	check(sf.has_preset(0, 0) and sf.has_preset(128, 0), "klaver og trommesæt findes")
	check(not sf.voices(0, 0, 60, 100).is_empty(), "klaveret har zoner til C4")
	check(SoundFont2.concave(0.0) == 0.0 and SoundFont2.concave(1.0) == 1.0, "konkav kurve 0..1")

	# Flute (73), A4 (440 Hz) for 1 s, then CC7 down to 20, A4 again; finally snare drum.
	var ev := [
		[0, 0xC0, 73], [0, 0xB0, 7, 120], [0, 0x90, 69, 100], [960, 0x80, 69, 0],
		[480, 0xB0, 7, 20], [0, 0x90, 69, 100], [960, 0x80, 69, 0],
		[480, 0x99, 38, 110], [240, 0x89, 38, 0],
	]
	var st: AudioStreamWAV = Sf2Render.render(_midi(ev), sf)
	check(st != null and st.stereo, "nummeret er lavet (stereo)")
	if st == null:
		quit(1)
		return
	var secs := st.data.size() / 4.0 / st.mix_rate
	check(secs > 3.0 and secs < 6.0, "længden passer (%.2f s)" % secs)
	var f := _peak_freq(st, 0.3, 400.0, 480.0)
	check(absf(f - 440.0) <= 4.0, "første tone er A4 (%.0f Hz)" % f)
	var loud := _rms(st, 0.3, 0.9)
	var soft := _rms(st, 1.8, 2.4)
	check(loud > 0.02 and soft < loud * 0.4, "CC7 gør anden tone svagere (%.3f -> %.3f)" % [loud, soft])
	var drum := _rms(st, 3.0, 3.2)
	check(drum > 0.005, "trommen på kanal 10 kan høres (%.3f)" % drum)
	print("FEJL: %d" % fails if fails else "Alle tjek bestået")
	quit(1 if fails else 0)
