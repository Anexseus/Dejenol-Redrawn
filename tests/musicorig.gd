extends SceneTree
## Music like the original: the sub1A50 choice, no loop, the same track is refused, No Music clears the tag.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var Snd = root.get_node("Sound")
	var S = load("res://scripts/sound.gd")
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var counts := {}
	for i in 4000:
		var t: String = S.next_track("GEN2", true, true, r)
		counts[t] = int(counts.get(t, 0)) + 1
	print("dungeon picks ", counts)
	var town := {}
	for i in 1000:
		var t: String = S.next_track("DUNGEON", true, false, r)
		town[t] = int(town.get(t, 0)) + 1
	print("town picks ", town)
	print("no party ", S.next_track("CITY", false, true, r))
	print("empty tag replay -> ", S.next_track("", true, true, r) != "")
	Snd.music_on = true
	Snd.music("CITY")
	await process_frame
	var st = Snd._music_player.stream
	var looping := false
	if st is AudioStreamOggVorbis:
		looping = (st as AudioStreamOggVorbis).loop
	elif st is AudioStreamWAV:
		looping = (st as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	print("CITY playing ", Snd._music_player.playing, " loop ", looping, " stream ", st.resource_path if st else "none")
	Snd._music_player.stop()
	Snd.music("CITY")
	print("same tag refused ", not Snd._music_player.playing)
	Snd.music("THEME")
	print("other plays ", Snd._music_player.playing, " tag ", Snd._track)
	Snd.music_on = false
	Snd._stop_music()
	print("stop clears tag ", Snd._track == "")
	quit()
