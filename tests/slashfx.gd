extends SceneTree
## The slash effect: the texture is drawn, and a slash is laid over the figure and disappears again.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var MS = load("res://scripts/monster_sprites_3d.gd")
	var texs: Array = MS.slash_textures()
	print("variants ", texs.size(), " frames ", (texs[0] as Array).size(), " size ", ((texs[0] as Array)[0] as Texture2D).get_size())
	var vp := Node3D.new()
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.15, 0.13, 0.12)
	vp.add_child(env)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var fake := Node.new()
	fake.add_user_signal("monster_hurt", [{"name": "grp", "type": TYPE_INT}])
	var ms = MS.new()
	ms.combat = fake
	vp.add_child(ms)
	ms.set_process(false)
	var art := "t0"
	var st: Dictionary = ms._make(art, 2, 10, 1)
	ms._groups[0] = st
	var spr: Sprite3D = st["sprite"]
	spr.position = Vector3(0, -1.0, -1.6)
	for i in 3:
		await process_frame
	# Three strikes at the same moment (for example a killing strike where the fight ends right away).
	fake.emit_signal("monster_hurt", 0)
	fake.emit_signal("monster_hurt", 0)
	fake.emit_signal("monster_hurt", 0)
	fake.emit_signal("monster_hurt", 5)   # unknown group: nothing happens
	for i in 4:
		await process_frame
	print("slash children ", spr.get_child_count())
	await create_timer(0.07).timeout
	root.get_viewport().get_texture().get_image().save_png("/tmp/slash_mid.png")
	await create_timer(0.3).timeout
	var seen := 0
	for ch in spr.get_children():
		if ch is Sprite3D:
			seen += 1
	print("slashes shown by 0.3 s ", seen)
	root.get_viewport().get_texture().get_image().save_png("/tmp/slash.png")
	((texs[0] as Array)[0] as Texture2D).get_image().save_png("/tmp/slash_tex0.png")
	await create_timer(0.6).timeout
	var left := 0
	for ch in spr.get_children():
		if ch is Sprite3D:
			left += 1
	print("slash sprites left after 0.6 s ", left)
	quit()
