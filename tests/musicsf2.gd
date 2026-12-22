extends SceneTree
## Music with SoundFont: the original's MIDI tracks are made into audio with GeneralUser GS, saved in
## user:// and played on the "Music" bus with reverb. The player's own recordings
## (user://music/midi_*.ogg) come first. Needs the original's MUSIC folder.
const SRC := "/mnt/user-data/uploads/Mordor/mordor"
var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _run() -> void:
	var Snd = root.get_node("Sound")
	var DBn = root.get_node("DB")
	DBn.mordor_source = SRC
	# Clear earlier files, so the track is made from scratch.
	var d := DirAccess.open("user://")
	for f in d.get_files():
		if f.begins_with("music_"):
			d.remove(f)
	FileAccess.open("user://music_city.wav", FileAccess.WRITE).store_string("old")
	Snd._remove_old_cache()
	check(not FileAccess.file_exists("user://music_city.wav"), "den gamle synths fil er fjernet")
	if DirAccess.dir_exists_absolute("user://music"):
		for f in DirAccess.get_files_at("user://music"):
			DirAccess.remove_absolute("user://music/" + f)

	Snd.music_on = true
	Snd._stop_music()
	var t0 := Time.get_ticks_msec()
	Snd.music("CITY")
	while not Snd._music_player.playing and Time.get_ticks_msec() - t0 < 120000:
		await process_frame
	print("CITY klar efter ", Time.get_ticks_msec() - t0, " ms")
	var st = Snd._music_player.stream
	check(Snd._music_player.playing, "CITY spiller")
	check(st is AudioStreamWAV and (st as AudioStreamWAV).stereo and (st as AudioStreamWAV).mix_rate == Sf2Render.RATE, "lavet med SoundFont'en (stereo)")
	check(st is AudioStreamWAV and (st as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "nummeret looper ikke")
	check(Snd._music_player.bus == "Music", "bussen Music")
	var bi := AudioServer.get_bus_index("Music")
	check(bi >= 0 and AudioServer.is_bus_effect_enabled(bi, 0), "rumklang er slået til")
	check(FileAccess.file_exists(Snd._cache_path("CITY")), "gemt i user://")
	var secs: float = st.data.size() / 4.0 / st.mix_rate
	check(secs > 70.0 and secs < 80.0, "længden passer (%.1f s)" % secs)

	# The other tracks are prepared in the background.
	t0 = Time.get_ticks_msec()
	while Snd._thread != null and Time.get_ticks_msec() - t0 < 300000:
		await process_frame
	var all := true
	for tr in Snd.TRACK_TABLE:
		if not FileAccess.file_exists(Snd._cache_path(tr)):
			all = false
			print("mangler ", tr)
	check(all, "alle 8 numre er lavet klar (%d ms)" % (Time.get_ticks_msec() - t0))
	check(Snd._soundfont == null, "SoundFont'en er sluppet igen")

	# A track from user:// comes up right away.
	Snd._stop_music()
	Snd._rendered = {}
	Snd.music("THEME")
	check(Snd._music_player.playing and Snd._music_player.stream is AudioStreamWAV, "THEME spiller straks fra user://")

	# Own recordings come first and are played without extra reverb.
	var ogg := "/mnt/user-data/uploads/dybet/music/midi_town.ogg"
	if FileAccess.file_exists(ogg):
		DirAccess.make_dir_recursive_absolute("user://music")
		DirAccess.copy_absolute(ogg, "user://music/midi_town.ogg")
		Snd._stop_music()
		Snd.music("CITY")
		check(Snd._music_player.stream is AudioStreamOggVorbis, "egen ogg i user://music bruges")
		check(not (Snd._music_player.stream as AudioStreamOggVorbis).loop, "egen ogg looper ikke")
		check(not AudioServer.is_bus_effect_enabled(bi, 0), "ingen ekstra rumklang på optagelsen")
		DirAccess.remove_absolute("user://music/midi_town.ogg")
	else:
		print("(springer egen ogg over: ", ogg, " findes ikke)")
	Snd._stop_music()
	print("FEJL: %d" % fails if fails else "Alle tjek bestået")
	quit(1 if fails else 0)
