class_name Sf2Render
extends RefCounted
## Plays a MIDI track through a SoundFont (SoundFont2) and gives the sound back as one
## AudioStreamWAV (16 bit stereo). It happens once in a background thread; Sound saves
## the result in user://, so it does not have to be done again.
##
## Included: program changes, drums on channel 10, channel volume (CC7) and expression (CC11) along the way,
## panning (CC10), sustain pedal (CC64), volume and modulation envelopes (ADSR),
## low-pass filter, loops in samples and exclusive class (for example hi-hat). Reverb is added when
## the sound is played (the "Music" bus in Sound).

const RATE := 32000
## A voice ends when it is this weak (about -80 dB).
const SILENT := 0.0001
## Longest release after a note (seconds), so a very long release does not take forever.
const MAX_RELEASE := 6.0


## The whole track. Returns null if the file is not a MIDI file, or the SoundFont is missing.
static func render(midi: PackedByteArray, sf: SoundFont2) -> AudioStreamWAV:
	if sf == null or not sf.ok:
		return null
	var song := parse_midi(midi)
	var notes: Array = song["notes"]
	if notes.is_empty():
		return null
	var curves: Array = song["gain"]
	var pans: Array = song["pan"]

	# The voices: one per SoundFont zone that matches the note.
	var voices := []
	for nt in notes:
		var ch := int(nt[2])
		var bank := 128 if ch == 9 else 0
		var program := 0 if ch == 9 else int(nt[5])
		for v in sf.voices(bank, program, int(nt[3]), int(nt[4])):
			var g: Dictionary = v["gens"]
			voices.append({"v": v, "start": float(nt[0]), "end": float(nt[1]), "ch": ch,
				"key": int(nt[3]), "vel": int(nt[4]), "excl": int(g.get(SoundFont2.G_EXCLUSIVE, 0)),
				"cut": -1.0, "pan": _pan_at(pans[ch], float(nt[0]))})
	# Exclusive class: a new note in the same class (and channel) stops the previous one right away.
	var last_excl := {}
	voices.sort_custom(func(a, b): return float(a["start"]) < float(b["start"]))
	for v in voices:
		if int(v["excl"]) == 0:
			continue
		var k := "%d:%d" % [int(v["ch"]), int(v["excl"])]
		if last_excl.has(k):
			for prev in last_excl[k]:
				if float(prev["start"]) < float(v["start"]):
					prev["cut"] = float(v["start"])
		var group: Array = []
		if last_excl.has(k):
			for prev in last_excl[k]:
				if float(prev["start"]) == float(v["start"]):
					group.append(prev)
		group.append(v)
		last_excl[k] = group

	var song_end := 0.0
	for nt in notes:
		song_end = maxf(song_end, float(nt[1]))
	var total := int((song_end + 2.0) * RATE)

	# Each different voice (zone, note, velocity, length) is only calculated once, and they are calculated
	# on several cores at once.
	var keys := {}
	var jobs := []
	for v in voices:
		var start := float(v["start"])
		var dur := float(v["end"]) - start
		var cut := float(v["cut"])
		if cut >= 0.0:
			dur = minf(dur, cut - start)
		var key := "%s/%d/%d/%d/%d" % [v["v"]["id"], int(v["key"]), int(v["vel"]),
			int(dur * 200.0), 1 if cut >= 0.0 else 0]
		if not keys.has(key):
			keys[key] = jobs.size()
			jobs.append([v["v"], int(v["key"]), int(v["vel"]), dur, cut >= 0.0])
			sf.sample_data(int(v["v"]["sample"]))
		v["job"] = keys[key]
		var p := clampf((float(v["v"]["gens"].get(SoundFont2.G_PAN, 0)) + float(v["pan"])) / 1000.0, -0.5, 0.5)
		v["gl"] = cos((p + 0.5) * PI * 0.5)
		v["gr"] = sin((p + 0.5) * PI * 0.5)
		v["i0"] = int(start * RATE)
	var bufs := []
	bufs.resize(jobs.size())
	var render_job := func(j: int) -> void:
		var jb: Array = jobs[j]
		bufs[j] = render_voice(sf, jb[0], jb[1], jb[2], jb[3], jb[4])
	var task := WorkerThreadPool.add_group_task(render_job, jobs.size(), -1, true, "sf2 voices")
	WorkerThreadPool.wait_for_group_task_completion(task)

	# The mix is split into pieces, which are also made on several cores; each piece has its own
	# buffers, so the threads do not write to the same place.
	var used := 0
	for v in voices:
		used = maxi(used, int(v["i0"]) + (bufs[int(v["job"])] as PackedFloat32Array).size())
	total = mini(total, used + RATE / 10)
	var pieces := 16
	var plen := total / pieces + 1
	var outs := []
	outs.resize(pieces)
	var mix_piece := func(k: int) -> void:
		var c0 := k * plen
		var c1 := mini(total, c0 + plen)
		var l := PackedFloat32Array()
		var r := PackedFloat32Array()
		l.resize(maxi(0, c1 - c0))
		r.resize(maxi(0, c1 - c0))
		for v in voices:
			var i0 := int(v["i0"])
			var buf: PackedFloat32Array = bufs[int(v["job"])]
			var a := maxi(0, c0 - i0)
			var b := mini(buf.size(), c1 - i0)
			if a < b:
				_mix(l, r, c0, buf, i0, a, b, float(v["gl"]), float(v["gr"]), curves[int(v["ch"])])
		var peak := 0.0
		for i in l.size():
			peak = maxf(peak, maxf(absf(l[i]), absf(r[i])))
		outs[k] = [l, r, peak]
	task = WorkerThreadPool.add_group_task(mix_piece, pieces, -1, true, "sf2 mix")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var peak := 0.0001
	for o in outs:
		peak = maxf(peak, float(o[2]))
	var gain := 0.89 / peak
	var pcms := []
	pcms.resize(pieces)
	var encode := func(k: int) -> void:
		var l: PackedFloat32Array = outs[k][0]
		var r: PackedFloat32Array = outs[k][1]
		var pb := PackedByteArray()
		pb.resize(l.size() * 4)
		for i in l.size():
			pb.encode_s16(i * 4, int(clampf(l[i] * gain, -1.0, 1.0) * 32767.0))
			pb.encode_s16(i * 4 + 2, int(clampf(r[i] * gain, -1.0, 1.0) * 32767.0))
		pcms[k] = pb
	task = WorkerThreadPool.add_group_task(encode, pieces, -1, true, "sf2 pcm")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var pcm := PackedByteArray()
	for pb in pcms:
		pcm.append_array(pb)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = true
	stream.data = pcm
	return stream


## Add a voice into a piece of the mix (sample c0 to c1), multiplied by the channel's volume,
## which can change along the way. curve: [[second, gain], ...] sorted by time.
static func _mix(left: PackedFloat32Array, right: PackedFloat32Array, c0: int, buf: PackedFloat32Array,
		i0: int, a: int, b: int, gl: float, gr: float, curve: Array) -> void:
	# a..b is the piece of the voice (index in buf) that falls within the mix's piece.
	var seg := 0
	var t0 := float(i0 + a) / RATE
	while seg + 1 < curve.size() and float(curve[seg + 1][0]) <= t0:
		seg += 1
	var i := a
	var off := i0 - c0
	while i < b:
		var g := float(curve[seg][1])
		var stop := b
		if seg + 1 < curve.size():
			stop = clampi(int(float(curve[seg + 1][0]) * RATE) - i0, i + 1, b)
		var ga := gl * g
		var gb := gr * g
		if g > 0.0:
			for j in range(i, stop):
				var s := buf[j]
				left[off + j] += s * ga
				right[off + j] += s * gb
		i = stop
		if seg + 1 < curve.size():
			seg += 1


static func _pan_at(list: Array, t: float) -> float:
	var p := 0.0
	for e in list:
		if float(e[0]) > t:
			break
		p = float(e[1])
	return p


static func _tc(v: float) -> float:
	## Timecents -> seconds.
	return pow(2.0, float(v) / 1200.0)


## One note from one zone, mono, with volume envelope, pitch and filter.
static func render_voice(sf: SoundFont2, voice: Dictionary, key: int, vel: int, dur: float,
		cut: bool) -> PackedFloat32Array:
	var g: Dictionary = (voice["gens"] as Dictionary).duplicate()
	# Modulators that depend on the note (velocity and pitch) are added to the generators.
	# The attenuation is kept separate, because only the generator's part is multiplied by 0.4.
	var gv := int(voice["gens"].get(SoundFont2.G_VELOCITY, -1))
	var mv := SoundFont2.mod_values(voice.get("mods", []), gv if gv >= 0 else vel, key)
	for k in mv:
		if int(k) != SoundFont2.G_ATTENUATION:
			g[k] = float(g.get(k, 0)) + float(mv[k])
	var sid := int(voice["sample"])
	var info := sf.sample_info(sid)
	var data := sf.sample_data(sid)
	var s0 := int(info["start"])
	var start := int(g.get(SoundFont2.G_START_OFS, 0)) + 32768 * int(g.get(SoundFont2.G_START_COARSE, 0))
	var end := int(info["end"]) - s0 + int(g.get(SoundFont2.G_END_OFS, 0)) + 32768 * int(g.get(SoundFont2.G_END_COARSE, 0))
	var ls := int(info["loop_start"]) - s0 + int(g.get(SoundFont2.G_LOOP_START_OFS, 0)) + 32768 * int(g.get(SoundFont2.G_LOOP_START_COARSE, 0))
	var le := int(info["loop_end"]) - s0 + int(g.get(SoundFont2.G_LOOP_END_OFS, 0)) + 32768 * int(g.get(SoundFont2.G_LOOP_END_COARSE, 0))
	end = clampi(end, 1, data.size() - 2)
	start = clampi(start, 0, end - 1)
	var mode := int(g.get(SoundFont2.G_SAMPLE_MODES, 0)) & 3
	var looping := (mode == 1 or mode == 3) and le > ls + 1 and le <= end + 1 and ls >= 0
	if not looping:
		mode = 0

	var pkey := int(g[SoundFont2.G_KEYNUM]) if int(g[SoundFont2.G_KEYNUM]) >= 0 else key
	var root := int(g[SoundFont2.G_ROOT_KEY]) if int(g[SoundFont2.G_ROOT_KEY]) >= 0 else int(info["root"])
	var cents := float(pkey - root) * float(g[SoundFont2.G_SCALE_TUNING]) \
		+ 100.0 * float(g.get(SoundFont2.G_COARSE_TUNE, 0)) + float(g.get(SoundFont2.G_FINE_TUNE, 0)) \
		+ float(info["corr"])
	var step := pow(2.0, cents / 1200.0) * float(info["rate"]) / RATE

	# Volume: attenuation (the generator ×0.4 like FluidSynth) plus the velocity via the modulators.
	var att := 0.4 * float(g.get(SoundFont2.G_ATTENUATION, 0)) + float(mv.get(SoundFont2.G_ATTENUATION, 0.0))
	var amp := pow(10.0, -maxf(0.0, att) / 200.0) * 0.3

	# The volume envelope (spec 8.1.2): delay, attack (linear), hold, decay and release in dB.
	var kd := 60 - key
	var delay := int(_tc(int(g[SoundFont2.G_VOLENV_DELAY])) * RATE)
	var attack := maxi(1, int(_tc(int(g[SoundFont2.G_VOLENV_ATTACK])) * RATE))
	var hold := int(_tc(int(g[SoundFont2.G_VOLENV_HOLD]) + kd * int(g.get(SoundFont2.G_KEY_TO_HOLD, 0))) * RATE)
	var decay_t := _tc(int(g[SoundFont2.G_VOLENV_DECAY]) + kd * int(g.get(SoundFont2.G_KEY_TO_DECAY, 0)))
	var sus_cb := clampf(float(g.get(SoundFont2.G_VOLENV_SUSTAIN, 0)), 0.0, 1440.0)
	var sustain := pow(10.0, -sus_cb / 200.0)
	var release_t := minf(_tc(int(g[SoundFont2.G_VOLENV_RELEASE])), MAX_RELEASE)
	if cut:
		release_t = 0.005
	# In decay and release the sound drops 100 dB over the given time (like FluidSynth).
	var decay_k := pow(10.0, -1000.0 / 200.0 / maxf(1.0, decay_t * RATE))
	var release_k := pow(10.0, -1000.0 / 200.0 / maxf(1.0, release_t * RATE))

	# The modulation envelope (for the filter): 0..1.
	var to_fc := float(g.get(SoundFont2.G_MODENV_TO_FC, 0))
	var fc := float(g.get(SoundFont2.G_FILTER_FC, 13500))
	var use_filter := (fc < 13490.0 or absf(to_fc) > 0.0) 
	var m_delay := int(_tc(int(g[SoundFont2.G_MODENV_DELAY])) * RATE)
	var m_attack := maxi(1, int(_tc(int(g[SoundFont2.G_MODENV_ATTACK])) * RATE))
	var m_hold := int(_tc(int(g[SoundFont2.G_MODENV_HOLD])) * RATE)
	var m_decay := maxf(1.0, _tc(int(g[SoundFont2.G_MODENV_DECAY])) * RATE)
	var m_sus := 1.0 - clampf(float(g.get(SoundFont2.G_MODENV_SUSTAIN, 0)) / 1000.0, 0.0, 1.0)
	var m_release := maxf(1.0, minf(_tc(int(g[SoundFont2.G_MODENV_RELEASE])), MAX_RELEASE) * RATE)
	var q_db := maxf(0.0, float(g.get(SoundFont2.G_FILTER_Q, 0)) / 10.0)
	var q := maxf(0.5, pow(10.0, (q_db - 3.01) / 20.0) * 1.0)
	if q_db == 0.0:
		q = 0.7071
	var b0 := 1.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0

	# The volume envelope is first calculated as a table, in simple loops per phase.
	var on := int(dur * RATE)
	var max_len := on + int((release_t + 0.05) * RATE) + delay
	var env := PackedFloat32Array()
	env.resize(max_len)
	var n := mini(delay, on)
	var e := 0.0
	var a_end := mini(n + attack, on)
	while n < a_end:
		e = float(n - delay + 1) / attack
		env[n] = e
		n += 1
	var h_end := mini(n + hold, on)
	if n < h_end:
		e = 1.0
		while n < h_end:
			env[n] = 1.0
			n += 1
	while n < on and e > sustain:
		e = maxf(sustain, e * decay_k)
		env[n] = e
		n += 1
	while n < on:
		env[n] = e
		n += 1
	# Release from the level the envelope reached. Done when the note can no longer be heard.
	var quiet := SILENT / maxf(amp, 0.000001)
	while n < max_len and e > quiet:
		e *= release_k
		env[n] = e
		n += 1
	var env_len := n

	var out := PackedFloat32Array()
	out.resize(env_len)
	var pos := float(start)
	var le_f := float(le)
	var loop_len := float(le - ls)
	n = 0
	if not use_filter:
		while n < env_len:
			var i := int(pos)
			if i >= end:
				break
			var s0v := data[i]
			out[n] = (s0v + (data[i + 1] - s0v) * (pos - i)) * env[n] * amp
			pos += step
			if pos >= le_f and (mode == 1 or (mode == 3 and n < on)):
				pos -= loop_len
			n += 1
		out.resize(n)
		return out

	# With filter: the coefficients follow the modulation envelope and are calculated every 32nd sample.
	var m_env := 0.0
	var m_rel_from := 0.0
	while n < env_len:
		if n % 32 == 0:
			var mt := n - m_delay
			if n >= on:
				if m_rel_from < 0.0:
					m_rel_from = m_env
				m_env = maxf(0.0, m_rel_from - float(n - on) / m_release)
			elif mt < 0:
				m_env = 0.0
			elif mt < m_attack:
				m_env = float(mt) / m_attack
			elif mt < m_attack + m_hold:
				m_env = 1.0
			else:
				m_env = maxf(m_sus, 1.0 - float(mt - m_attack - m_hold) / m_decay)
			if n < on:
				m_rel_from = -1.0
			var f := clampf(8.176 * pow(2.0, (fc + to_fc * m_env) / 1200.0), 20.0, RATE * 0.45)
			var w := TAU * f / RATE
			var cw := cos(w)
			var alpha := sin(w) / (2.0 * q)
			var a0 := 1.0 + alpha
			b0 = (1.0 - cw) * 0.5 / a0
			b1 = (1.0 - cw) / a0
			b2 = b0
			a1 = -2.0 * cw / a0
			a2 = (1.0 - alpha) / a0
		var i := int(pos)
		if i >= end:
			break
		var s0v := data[i]
		var s := s0v + (data[i + 1] - s0v) * (pos - i)
		var y := b0 * s + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = s
		y2 = y1
		y1 = y
		out[n] = y * env[n] * amp
		pos += step
		if pos >= le_f and (mode == 1 or (mode == 3 and n < on)):
			pos -= loop_len
		n += 1
	out.resize(n)
	return out


## The MIDI file as notes and channel curves.
## notes: [start, end, channel, note, velocity, program] in seconds.
## gain: per channel [[second, gain], ...] from CC7 and CC11.
## pan: per channel [[second, -500..500], ...] from CC10.
static func parse_midi(b: PackedByteArray) -> Dictionary:
	var result := {"notes": [], "gain": [], "pan": []}
	for c in 16:
		result["gain"].append([[0.0, _cc_gain(100)]])
		result["pan"].append([])
	if b.size() < 14 or b.slice(0, 4).get_string_from_ascii() != "MThd":
		return result
	var ntracks := (b[10] << 8) | b[11]
	var division := (b[12] << 8) | b[13]
	if division <= 0 or division >= 0x8000:
		division = 120
	var raw := []
	var seq := 0
	var o := 14
	for t in ntracks:
		if o + 8 > b.size() or b.slice(o, o + 4).get_string_from_ascii() != "MTrk":
			break
		var length := (b[o + 4] << 24) | (b[o + 5] << 16) | (b[o + 6] << 8) | b[o + 7]
		var pos := [o + 8]
		var end := mini(o + 8 + length, b.size())
		var tick := 0
		var running := 0
		while pos[0] < end:
			tick += _varlen(b, pos)
			if pos[0] >= end:
				break
			var status := b[pos[0]]
			if status & 0x80:
				pos[0] += 1
			else:
				status = running
			if status == 0xFF:
				var mtype := b[pos[0]]
				pos[0] += 1
				var n := _varlen(b, pos)
				if mtype == 0x51 and n == 3:
					var us := (b[pos[0]] << 16) | (b[pos[0] + 1] << 8) | b[pos[0] + 2]
					raw.append([tick, seq, 0x51, us, 0])
					seq += 1
				pos[0] += n
			elif status == 0xF0 or status == 0xF7:
				pos[0] += _varlen(b, pos)
			elif status >= 0x80:
				running = status
				var hi := status & 0xF0
				var d1 := b[pos[0]] if pos[0] < end else 0
				var d2 := 0
				if hi == 0xC0 or hi == 0xD0:
					pos[0] += 1
				else:
					d2 = b[pos[0] + 1] if pos[0] + 1 < end else 0
					pos[0] += 2
				raw.append([tick, seq, status, d1, d2])
				seq += 1
			else:
				break
		o = o + 8 + length
	raw.sort_custom(func(a, c): return a[0] < c[0] or (a[0] == c[0] and a[1] < c[1]))

	var notes: Array = result["notes"]
	var gains: Array = result["gain"]
	var pans: Array = result["pan"]
	var open := {}
	var held := {}
	var programs := []
	var vol := []
	var expr := []
	var pedal := []
	for c in 16:
		programs.append(0)
		vol.append(100)
		expr.append(127)
		pedal.append(false)
	var us_per_q := 500000.0
	var last_tick := 0
	var sec := 0.0
	for e in raw:
		sec += (int(e[0]) - last_tick) * us_per_q / 1000000.0 / division
		last_tick = int(e[0])
		var status := int(e[2])
		if status == 0x51:
			us_per_q = float(e[3])
			continue
		var ch := status & 15
		var hi := status & 0xF0
		var d1 := int(e[3])
		var d2 := int(e[4])
		var key := ch * 128 + d1
		if hi == 0xC0:
			programs[ch] = d1
		elif hi == 0xB0:
			if d1 == 7 or d1 == 11:
				if d1 == 7:
					vol[ch] = d2
				else:
					expr[ch] = d2
				var g := _cc_gain(int(vol[ch])) * _cc_gain(int(expr[ch]))
				var list: Array = gains[ch]
				if float(list[-1][0]) == sec:
					list[-1][1] = g
				else:
					list.append([sec, g])
			elif d1 == 10:
				pans[ch].append([sec, (d2 - 64) / 64.0 * 500.0])
			elif d1 == 64:
				pedal[ch] = d2 >= 64
				if not pedal[ch]:
					for k in held.keys():
						if int(k) / 128 == ch:
							var nt: Array = held[k]
							nt[1] = sec
							notes.append(nt)
							held.erase(k)
			elif d1 == 120 or d1 == 123:
				for k in open.keys():
					if int(k) / 128 == ch:
						var nt: Array = open[k]
						nt[1] = sec
						notes.append(nt)
						open.erase(k)
		elif hi == 0x90 and d2 > 0:
			for m in [open, held]:
				if m.has(key):
					var prev: Array = m[key]
					prev[1] = sec
					notes.append(prev)
					m.erase(key)
			open[key] = [sec, sec + 0.5, ch, d1, d2, int(programs[ch])]
		elif hi == 0x80 or (hi == 0x90 and d2 == 0):
			if open.has(key):
				var nt: Array = open[key]
				open.erase(key)
				if pedal[ch]:
					held[key] = nt
				else:
					nt[1] = sec
					notes.append(nt)
	for m in [open, held]:
		for k in m:
			var nt: Array = m[k]
			nt[1] = sec
			notes.append(nt)
	notes.sort_custom(func(a, c): return float(a[0]) < float(c[0]))
	return result


## CC7 and CC11 like the default modulators: concave, up to 96 dB attenuation.
static func _cc_gain(v: int) -> float:
	return pow(10.0, -960.0 * SoundFont2.concave(1.0 - v / 127.0) / 200.0)


static func _varlen(b: PackedByteArray, pos: Array) -> int:
	var v := 0
	while pos[0] < b.size():
		var c := b[pos[0]]
		pos[0] += 1
		v = (v << 7) | (c & 127)
		if c < 128:
			break
	return v
