extends Node
## Sound and music from the player's own Mordor copy (the MUSIC folder).
##  - Sound effects: the original's WAV files, loaded directly from disk.
##  - Music: the original's MIDI files, played with the SoundFont GeneralUser GS (free license,
##    in soundfont/). Each track is made into audio once and saved in user://.
##    If the player has their own recordings (music/midi_*.ogg next to the exe or in user://music),
##    they are used instead.
## If the files are not found, the game is just silent.

const SETTINGS_PATH := "user://sound.json"

var music_on := true
var sfx_on := true
var music_volume := 0.8
var sfx_volume := 0.9
## The original's "No HELP Sound", and our own for the MESSAGE sound at each new message.
var help_on := true
var message_on := true

var _folder := ""
var _wavs := {}
var _sfx_players: Array = []
var _next_sfx := 0

var _music_player: AudioStreamPlayer
## The original's mciMusic.Tag: the track that was last opened. It is not played again until
## the player is closed (No Music, fn19DC), not even when it has finished playing (sub063F,
## MUSIC.BAS:433-469 via OpenDejenol MusicTrack.cs).
var _track := ""
var _music_timer: Timer

## The tracks in the original's table gv2164 (sub10AB, MUSIC.BAS:401-422), number 0 to 7.
const TRACK_TABLE := ["CITY", "MAIN", "DUNGEON", "INTRO", "GENERAL", "GEN2", "GEN3", "THEME"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = _music_bus()
	add_child(_music_player)
	_remove_old_cache()
	# timMusic (FRMMAIN.BAS:291-303): every 10th second a new track is chosen if nothing is playing.
	_music_timer = Timer.new()
	_music_timer.wait_time = 10.0
	_music_timer.autostart = true
	_music_timer.timeout.connect(_tick_music)
	add_child(_music_timer)


# --- Settings --------------------------------------------------------

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if typeof(d) == TYPE_DICTIONARY:
		music_on = bool(d.get("music", true))
		sfx_on = bool(d.get("sfx", true))
		music_volume = clampf(float(d.get("music_volume", 0.8)), 0.0, 1.0)
		sfx_volume = clampf(float(d.get("sfx_volume", 0.9)), 0.0, 1.0)
		help_on = bool(d.get("help", true))
		message_on = bool(d.get("message", true))


func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"music": music_on, "sfx": sfx_on,
			"music_volume": music_volume, "sfx_volume": sfx_volume,
			"help": help_on, "message": message_on}))


func set_music(on: bool) -> void:
	music_on = on
	save_settings()
	if not on:
		_stop_music()
	else:
		# chkCheck_Click (FRMOPTIO.BAS:76-87): No Music fjernet = THEME.
		music("THEME")


## Volume 0-1. The music changes right away; sound effects from the next sound.
func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	if _music_player:
		_music_player.volume_db = linear_to_db(maxf(music_volume, 0.0001))
	save_settings()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	save_settings()


func set_sfx(on: bool) -> void:
	sfx_on = on
	save_settings()


## Where are the sound files? (The Mordor folder from the import, or its MUSIC subfolder.)
func _music_folder() -> String:
	var src := String(DB.data_root())
	if src == "":
		return ""
	if src != _folder:
		_folder = src
		_wavs.clear()
	for sub in ["MUSIC", "music", "Music", ""]:
		var p := src.path_join(sub) if sub != "" else src
		if DirAccess.dir_exists_absolute(p):
			return p
	return ""


func _find(name: String) -> String:
	var folder := _music_folder()
	if folder == "":
		return ""
	var dir := DirAccess.open(folder)
	if dir == null:
		return ""
	for f in dir.get_files():
		if f.to_upper() == name.to_upper():
			return folder.path_join(f)
	return ""


# --- Sound effects -------------------------------------------------------------

## Play one of the original's sounds, for example play("HIT"). Unknown names are ignored.
func play(name: String) -> void:
	if not sfx_on:
		return
	var stream: AudioStreamWAV = _wav(name)
	if stream == null:
		return
	var p: AudioStreamPlayer = _sfx_players[_next_sfx]
	_next_sfx = (_next_sfx + 1) % _sfx_players.size()
	p.stream = stream
	p.volume_db = linear_to_db(maxf(sfx_volume, 0.0001))
	p.play()


func _wav(name: String) -> AudioStreamWAV:
	var key := name.to_upper()
	if _wavs.has(key):
		return _wavs[key]
	var path := _find(key + ".WAV")
	var stream: AudioStreamWAV = null
	if path != "":
		stream = _parse_wav(FileAccess.get_file_as_bytes(path))
	_wavs[key] = stream
	return stream


static func _parse_wav(b: PackedByteArray) -> AudioStreamWAV:
	if b.size() < 44 or b.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	var channels := 1
	var rate := 22050
	var bits := 8
	var data := PackedByteArray()
	var o := 12
	while o + 8 <= b.size():
		var id := b.slice(o, o + 4).get_string_from_ascii()
		var n := b.decode_u32(o + 4)
		if id == "fmt ":
			channels = b.decode_u16(o + 10)
			rate = b.decode_u32(o + 12)
			bits = b.decode_u16(o + 22)
		elif id == "data":
			data = b.slice(o + 8, mini(o + 8 + n, b.size()))
		o += 8 + n + (n % 2)
	if data.is_empty():
		return null
	var s := AudioStreamWAV.new()
	s.mix_rate = rate
	s.stereo = channels == 2
	if bits == 8:
		# WAV stores 8 bit unsigned, Godot wants signed.
		for i in data.size():
			data[i] = (data[i] + 128) & 255
		s.format = AudioStreamWAV.FORMAT_8_BITS
	else:
		s.format = AudioStreamWAV.FORMAT_16_BITS
	s.data = data
	return s


# --- Music ---------------------------------------------------------------------
# The MIDI tracks are converted once to audio in a background thread with the SoundFont (Sf2Render)
# and saved in user://, so it only happens once. If the SoundFont is missing, the small
# built-in synth (render_midi) is used as a fallback.

const MUSIC_RATE := 11025
const SOUNDFONT := "res://soundfont/GeneralUser-GS.sf2"
## Change this when the sound from Sf2Render changes, so old files in user:// are remade.
const CACHE_TAG := "sf2v1"
## Recordings of the tracks (for example the player's own, made with FluidSynth and GeneralUser GS).
## They are not in the repo; they are in res://music in a local build, or in a
## music folder next to the exe or in user://music.
const MP3_TRACKS := {
	"THEME": "res://music/midi_theme.ogg",
	"CITY": "res://music/midi_town.ogg",
	"DUNGEON": "res://music/midi_dungeon.ogg",
	"GENERAL": "res://music/midi_general.ogg",
	"GEN2": "res://music/midi_general2.ogg",
	"GEN3": "res://music/midi_general3.ogg",
	"INTRO": "res://music/midi_intro.ogg",
	"MAIN": "res://music/midi_main.ogg",
}

var _rendered := {}
var _thread: Thread
var _soundfont: SoundFont2
## The track waiting to be made into audio (empty if nothing is waiting).
var _waiting := ""


## Play one of the original's MIDI tracks once, for example music("CITY") (sub063F). As in the original
## the track does not loop, and the same track as last time is not played again; when it is over,
## _tick_music picks a new one. Uses the Sound Canvas version (…SC.MID) if it exists.
func music(track: String) -> void:
	if not music_on or track == _track:
		return
	_track = track
	# Finished recordings of the tracks come before everything else.
	var rec := recording(track)
	if rec != null:
		_play(rec, false)
		return
	if _rendered.has(track):
		_start(_rendered[track])
		return
	var cached := _load_cached(track)
	if cached != null:
		_rendered = {track: cached}
		_start(cached)
		return
	var path := _midi_path(track)
	if path == "":
		_stop_music()
		return
	_waiting = track
	if _thread != null and _thread.is_started():
		# The thread is preparing another track; when it is done, _render_done takes this one.
		return
	_begin_render(track, path)


## A recording of the track: music/midi_*.ogg next to the exe, in user://music or in
## the project (local build). Null if there is none.
func recording(track: String) -> AudioStream:
	var res := String(MP3_TRACKS.get(track, ""))
	if res == "":
		return null
	var file := res.get_file()
	for dir in [OS.get_executable_path().get_base_dir().path_join("music"), "user://music"]:
		var p := String(dir).path_join(file)
		if FileAccess.file_exists(p):
			var st := AudioStreamOggVorbis.load_from_file(p)
			if st != null:
				return st
	if ResourceLoader.exists(res):
		return load(res) as AudioStream
	return null


func _midi_path(track: String) -> String:
	for candidate in [track + "SC.MID", track.left(6) + "SC.MID", track + ".MID"]:
		var path := _find(candidate)
		if path != "":
			return path
	return ""


func _begin_render(track: String, path: String) -> void:
	_thread = Thread.new()
	_thread.start(_render_thread.bind(track, FileAccess.get_file_as_bytes(path)), Thread.PRIORITY_LOW)


func _render_thread(track: String, bytes: PackedByteArray) -> void:
	var stream: AudioStreamWAV = null
	if _soundfont == null:
		_soundfont = SoundFont2.load_file(SOUNDFONT)
	if _soundfont.ok:
		stream = Sf2Render.render(bytes, _soundfont)
	else:
		stream = render_midi(bytes)
	if stream != null and _soundfont.ok:
		stream.save_to_wav(_cache_path(track))
	call_deferred("_render_done", track, stream)


func _render_done(track: String, stream: AudioStreamWAV) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if music_on and _waiting != "" and _waiting == _track:
		if track == _waiting:
			_waiting = ""
			if stream != null:
				_rendered = {track: stream}
				_start(stream)
		else:
			var t := _waiting
			_waiting = ""
			_track = ""
			music(t)
	if _thread == null:
		_prefetch_next()


## Prepare the other tracks in the background, one at a time, so there is no waiting when they
## are to be played. Only with the SoundFont (the small synth is fast enough already).
func _prefetch_next() -> void:
	if _soundfont == null or not _soundfont.ok:
		_soundfont = null
		return
	for t in TRACK_TABLE:
		var tr := String(t)
		if recording(tr) != null or FileAccess.file_exists(_cache_path(tr)):
			continue
		var path := _midi_path(tr)
		if path != "":
			_begin_render(tr, path)
			return
	# Everything is ready; the SoundFont (32 MB) does not need to stay in memory.
	_soundfont = null


## sub1A50 (MUSIC.BAS:79-97): without a party in play THEME; otherwise a 26 % chance of the track
## that just ended (which is then refused, so there is silence until next time); in town CITY; in the dungeon
## a random one of tracks 1-7 (MAIN, DUNGEON, INTRO, GENERAL, GEN2, GEN3, THEME).
static func next_track(tag: String, in_play: bool, in_dungeon: bool, r: RandomNumberGenerator) -> String:
	if not in_play:
		return "THEME"
	if r.randi_range(0, 99) <= 25:
		return tag if tag != "" else "CITY"
	if not in_dungeon:
		return "CITY"
	return String(TRACK_TABLE[r.randi_range(1, TRACK_TABLE.size() - 1)])


var _music_rng := RandomNumberGenerator.new()


## timMusic_Timer: only with music turned on, not paused and when nothing is playing.
func _tick_music() -> void:
	if not music_on or get_tree().paused or _music_player.playing:
		return
	if _thread != null and _thread.is_started():
		return
	var g := get_node_or_null("/root/Game")
	var in_play := g != null and not (g.get("party") as Array).is_empty()
	var in_dungeon := g != null and int(g.get("depth")) > 0
	music(next_track(_track, in_play, in_dungeon, _music_rng))


func _cache_path(track: String) -> String:
	return "user://music_%s_%s.wav" % [CACHE_TAG, track.to_lower()]


## The old synth's files (user://music_city.wav etc.) are no longer used.
func _remove_old_cache() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("music_") and f.ends_with(".wav") and not f.begins_with("music_%s_" % CACHE_TAG):
			dir.remove(f)


## The "Music" bus with a little reverb (as FluidSynth adds), sent on to Master.
static func _music_bus() -> String:
	if AudioServer.get_bus_index("Music") >= 0:
		return "Music"
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Music")
	AudioServer.set_bus_send(i, "Master")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.6
	rev.damping = 0.5
	rev.spread = 1.0
	rev.dry = 1.0
	rev.wet = 0.12
	rev.predelay_msec = 20.0
	AudioServer.add_bus_effect(i, rev)
	AudioServer.set_bus_effect_enabled(i, 0, false)
	return "Music"


func _load_cached(track: String) -> AudioStreamWAV:
	var path := _cache_path(track)
	if not FileAccess.file_exists(path):
		return null
	var s := _parse_wav(FileAccess.get_file_as_bytes(path))
	if s == null:
		return null
	var frames := s.data.size() / (2 if s.format == AudioStreamWAV.FORMAT_16_BITS else 1) / (2 if s.stereo else 1)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = frames
	return s


## Attack sound by monster class (sub0D35, MODULE9.BAS:466). The classes: 0 Humanoid,
## 1 Cleanup, 2 Demon, 3 Devil, 4 Elemental, 5 Reptile, 6 Dragon, 7 Animal, 8 Insect,
## 9 Undead, 10 Aquatic, 11 Giant, 12 Mythical, 13 Lycanthrope, 14 Thief, 15 Mage,
## 16 Warrior, 17 Indigini. Animals with picture 18 are birds; Asmodeus has his own sound.
const CRY := {0: "GOBLIN", 1: "SLIME", 2: "DEMON", 3: "DEVIL", 4: "SLIME", 5: "SNAKE",
	6: "DRAGON", 7: "DOG", 8: "BUG", 9: "UNDEAD", 10: "WATERD", 11: "GIANT", 12: "MYTHIC",
	13: "LYCAN", 14: "GOBLIN", 15: "MAGE", 16: "WARRIOR", 17: "PLANTATT"}
const BIRD_PIC := 18


func monster_cry(m: Dictionary, boss: bool = false) -> void:
	if (boss or String(m.get("name_en", m.get("name", ""))).begins_with("Asmodeus")) and _wav("ASMO") != null:
		play("ASMO")
		return
	var t := int(m.get("mtype", 0))
	if t == 7 and int(m.get("pic", -1)) == BIRD_PIC:
		play("BIRD")
		return
	if CRY.has(t):
		play(String(CRY[t]))


## Death sound (sub0CB7, MODULE9.BAS:94).
func monster_death(m: Dictionary) -> void:
	var t := int(m.get("mtype", 0))
	match t:
		0, 14, 15, 16:
			play("DI-HUMAN")
		2, 6, 11:
			play("DI-DEMON")
		3, 7, 12, 13:
			play("BIRDDIE" if int(m.get("pic", -1)) == BIRD_PIC else "DI-ANIM")
		8:
			play("BUGDIE")
		9:
			play("DI-UNDEA")
		_:
			play("KILL")


func set_help(on: bool) -> void:
	help_on = on
	save_settings()


func set_message(on: bool) -> void:
	message_on = on
	save_settings()


## MESSAGE.WAV at each new line in the message window (sub085B).
func ding() -> void:
	if message_on:
		play("MESSAGE")


func _start(stream: AudioStreamWAV) -> void:
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_play(stream, true)


## Play a track. The reverb is only for the tracks we made ourselves (the recordings have it).
func _play(stream: AudioStream, reverb: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	var bi := AudioServer.get_bus_index("Music")
	if bi >= 0:
		AudioServer.set_bus_effect_enabled(bi, 0, reverb)
	_music_player.stream = stream
	_music_player.volume_db = linear_to_db(maxf(music_volume, 0.0001))
	_music_player.play()


func music_playing() -> bool:
	return _music_player.playing


## fn19DC: the player is stopped and closed, and the tag is cleared.
func _stop_music() -> void:
	_music_player.stop()
	_track = ""
	_waiting = ""


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


static func _varlen(b: PackedByteArray, pos: Array) -> int:
	var v := 0
	while pos[0] < b.size():
		var c := b[pos[0]]
		pos[0] += 1
		v = (v << 7) | (c & 127)
		if c < 128:
			break
	return v


## Read the MIDI file and return the notes: [start, end, channel, note, velocity, instrument].
static func midi_notes(b: PackedByteArray) -> Array:
	if b.size() < 14 or b.slice(0, 4).get_string_from_ascii() != "MThd":
		return []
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
				if hi == 0x80 or hi == 0x90 or hi == 0xB0 or hi == 0xC0:
					raw.append([tick, seq, status, d1, d2])
					seq += 1
			else:
				break
		o = o + 8 + length
	raw.sort_custom(func(a, c): return a[0] < c[0] or (a[0] == c[0] and a[1] < c[1]))

	var notes := []
	var open := {}
	var programs := []
	var volumes := []
	programs.resize(16)
	volumes.resize(16)
	for c in 16:
		programs[c] = 0
		volumes[c] = 100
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
		elif hi == 0xB0 and d1 == 7:
			volumes[ch] = d2
		elif hi == 0x90 and d2 > 0:
			if open.has(key):
				var prev: Array = open[key]
				prev[1] = sec
				notes.append(prev)
			var vel := d2 / 127.0 * int(volumes[ch]) / 127.0
			open[key] = [sec, sec + 0.5, ch, d1, vel, int(programs[ch])]
		elif hi == 0x80 or (hi == 0x90 and d2 == 0):
			if open.has(key):
				var nt: Array = open[key]
				nt[1] = sec
				notes.append(nt)
				open.erase(key)
	for key in open:
		var nt: Array = open[key]
		nt[1] = sec
		notes.append(nt)
	return notes


## Which base sound a General MIDI instrument gets: 0 triangle, 1 sine, 2 organ,
## 3 sawtooth, 4 square, 5 drums. And whether the note dies away by itself.
static func _wave_for(program: int, ch: int) -> Array:
	if ch == 9:
		return [5, 9.0]
	if program < 8:
		return [0, 0.9]
	if program < 16:
		return [1, 1.4]
	if program < 24:
		return [2, 0.0]
	if program < 32:
		return [3, 1.2]
	if program < 40:
		return [0, 0.3]
	if program < 56:
		return [3, 0.0]
	if program < 64:
		return [3, 0.1]
	if program < 80:
		return [1, 0.0]
	return [4, 0.0]


static func render_midi(b: PackedByteArray) -> AudioStreamWAV:
	var notes := midi_notes(b)
	if notes.is_empty():
		return null
	var song_end := 0.0
	for nt in notes:
		song_end = maxf(song_end, float(nt[1]))
	var total := int((song_end + 0.5) * MUSIC_RATE)
	var mix := PackedFloat32Array()
	mix.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var dt := 1.0 / MUSIC_RATE
	var release := 0.15
	for nt in notes:
		var start := float(nt[0])
		var dur := maxf(0.03, float(nt[1]) - start)
		var ch := int(nt[2])
		var note := int(nt[3])
		var amp := float(nt[4]) * 0.14
		var w: Array = _wave_for(int(nt[5]), ch)
		var wave := int(w[0])
		var decay := float(w[1])
		var freq := 440.0 * pow(2.0, (note - 69) / 12.0)
		var kick := wave == 5 and (note == 35 or note == 36)
		if wave == 5:
			dur = 0.12
		var i0 := int(start * MUSIC_RATE)
		var n := int((dur + release) * MUSIC_RATE)
		if i0 + n > total:
			n = total - i0
		var ph := 0.0
		var attack := 0.01 if (wave == 0 or wave == 5 or decay > 0.5) else 0.04
		for i in n:
			var t := i * dt
			var env := 1.0
			if t < attack:
				env = t / attack
			elif decay > 0.0:
				env = maxf(0.0, 1.0 - (t - attack) * decay)
			else:
				env = 0.8
			if t > dur:
				env *= maxf(0.0, 1.0 - (t - dur) / release)
			if env <= 0.0:
				if t > attack:
					break
				continue
			var s := 0.0
			if wave == 5:
				if kick:
					ph += maxf(40.0, 120.0 - t * 300.0) * dt
					s = sin(TAU * ph) * 2.0
				else:
					s = rng.randf_range(-1.0, 1.0) * (0.9 if note < 45 else 0.45)
			else:
				ph += freq * dt
				ph -= floorf(ph)
				match wave:
					0:
						s = 4.0 * absf(ph - 0.5) - 1.0
					1:
						s = sin(TAU * ph)
					2:
						s = (sin(TAU * ph) + 0.5 * sin(TAU * ph * 2.0)) * 0.7
					3:
						s = (2.0 * ph - 1.0) * 0.6
					_:
						s = (1.0 if ph < 0.5 else -1.0) * 0.45
			mix[i0 + i] += s * amp * env
	var peak := 0.01
	for v in mix:
		peak = maxf(peak, absf(v))
	var gain := minf(1.0, 0.9 / peak)
	var pcm := PackedByteArray()
	pcm.resize(total * 2)
	for i in total:
		pcm.encode_s16(i * 2, int(clampf(mix[i] * gain, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MUSIC_RATE
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = total
	return stream
