extends Control
## The guild hall as in the original (frmCityGuild): you visit a guild from the list and see its
## GuildMaster, stat requirements and greeting, and can then join (Join) or switch to it
## (Re-Acquaint), gain a level and read the guild's log.

var sheets: Sheets
var msg_label: Label
var gold_label: Label
var body: VBoxContainer
## The guild you are in. Always starts at the character's current guild.
var visited := ""
var listed: Array = []
var guild_list: ItemList


func _ready() -> void:
	add_child(UI.desktop())
	sheets = Sheets.new()
	sheets.say_fn = say
	sheets.changed_fn = _draw
	add_child(sheets)
	sheets.build()
	UI.place(sheets.char_win, 0.0, 0.0, 0.30, 0.72)
	add_child(sheets.char_win)
	var pair := UI.centered_window("Guilds")
	pair[0].anchor_left = 0.30
	pair[0].offset_left = 0
	add_child(pair[0])
	body = UI.vbox(8)
	body.custom_minimum_size = Vector2(720, 0)
	UI.window_body(pair[1]).add_child(body)
	visited = String(Game.active_char().get("guild", ""))
	_draw()


var last_msg := ["", true]


func say(text: String, good: bool = true) -> void:
	last_msg = [text, good]
	if msg_label == null:
		return
	msg_label.text = text
	msg_label.tooltip_text = text
	msg_label.add_theme_color_override("font_color", UI.GOOD if good else UI.BAD)


func _maroon(t: String) -> Label:
	return UI.label(t, 15, Color(0.55, 0.0, 0.0))


func _draw() -> void:
	UI.clear(body)
	var c := Game.active_char()
	if not c.has("name"):
		body.add_child(UI.label(Lang.t("Ingen karakter er valgt."), 16))
		body.add_child(UI.access(UI.button("EXIT", func(): Game.goto("town", {}), 120), "x"))
		return
	if visited == "" or not DB.GUILDS.has(visited):
		visited = String(c["guild"])
	var g := visited
	var gd: Dictionary = DB.GUILDS[g]
	var levels: Dictionary = c.get("guild_levels", {})
	var member := levels.has(g)
	var is_current := g == String(c["guild"])
	var greet := Game.guild_greeting(c, g)
	var refused: bool = greet[1]

	var title := UI.label("Welcome to the %s's guild!" % gd["name"], 22, Color(0.0, 0.0, 0.85))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)

	var cols := UI.hbox(16)
	body.add_child(cols)
	var left := UI.vbox(6)
	left.custom_minimum_size.x = 420
	cols.add_child(left)
	var right := UI.vbox(6)
	cols.add_child(UI.expand(right))

	# GuildMaster and stat requirements
	left.add_child(_maroon("GuildMaster"))
	left.add_child(UI.field(Game.guildmaster_text(g, c), 400))
	left.add_child(_maroon("Stats Required"))
	var sp := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UI.INFO_BG
	sb.border_color = UI.SHADOW
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	sp.add_theme_stylebox_override("panel", sb)
	left.add_child(sp)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 18)
	sp.add_child(grid)
	var req := Game.guild_requirements(g)
	for k in DB.STATS:
		var n := UI.label(String(k).capitalize(), 15)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(n)
	for k in DB.STATS:
		var low := int(c[k]) < int(req[k])
		var v := UI.label(str(int(req[k])), 15, UI.BAD if low else UI.TEXT)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(v)
	var gl := UI.wrap_label(String(greet[0]), 15, UI.BAD if refused else UI.TEXT)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.custom_minimum_size.y = 48
	left.add_child(gl)

	# The buttons
	var bgrid := GridContainer.new()
	bgrid.columns = 2
	bgrid.add_theme_constant_override("h_separation", 8)
	bgrid.add_theme_constant_override("v_separation", 6)
	left.add_child(bgrid)
	var make := UI.button("Make Level", _make_level, 200)
	UI.access(make, "m")
	make.disabled = not is_current or not Game.can_train(c)
	bgrid.add_child(make)
	var info := UI.button("Exp. Info", _exp_info, 200)
	UI.access(info, "i")
	info.disabled = not is_current
	bgrid.add_child(info)
	var join := UI.button("Re-Acquaint" if member else "Join", _join, 200)
	join.disabled = is_current or refused
	bgrid.add_child(join)
	bgrid.add_child(UI.access(UI.button("Read Guild Log", _read_log, 200), "r"))
	# The Library is in the guilds, as in the original (FRMCTYG.BAS:170-171).
	bgrid.add_child(UI.access(UI.button("Library", func(): LibraryDialog.open(self), 200), "l"))
	if Game.quest_text(c) != "" and Game.is_pinned(c) and is_current:
		left.add_child(UI.button("Forfeit Quest", func():
			say(Game.forfeit_quest(c))
			Game.save_game()
			_draw(), 200))

	# The guild list: the guilds the race and alignment may join, with the level for those you are in.
	right.add_child(_maroon("Guilds"))
	guild_list = ItemList.new()
	guild_list.custom_minimum_size = Vector2(240, 230)
	guild_list.add_theme_font_size_override("font_size", 15)
	right.add_child(guild_list)
	listed = []
	for gid in DB.GUILD_ORDER:
		if not DB.GUILDS.has(gid):
			continue
		if DB.GUILDS[gid].has("racemask") and not Game.guild_allows_race(gid, String(c["race"])):
			continue
		if not Game.guild_allows_align(gid, String(c.get("align", "neutral"))):
			continue
		listed.append(gid)
		var nm := String(DB.GUILDS[gid]["name"])
		if levels.has(gid):
			nm += " (%d)" % int(c["level"] if gid == c["guild"] else levels[gid])
		guild_list.add_item(nm)
	# A click on a guild visits it right away (no Visit button).
	var vi := listed.find(visited)
	if vi >= 0:
		guild_list.select(vi)
		guild_list.ensure_current_is_visible.call_deferred()
	if _list_focus:
		guild_list.grab_focus.call_deferred()
	_list_focus = false
	guild_list.item_selected.connect(func(_i): _visit.call_deferred())
	right.add_child(UI.access(UI.button("EXIT", func(): Game.goto("town", {}), 240), "x"))

	var bottom := UI.hbox(10)
	body.add_child(bottom)
	gold_label = UI.label("%s – Gold: %s   Bank: %s" % [c["name"], Game.fmt(Game.gold), Game.fmt(Game.bank_gold)], 14)
	bottom.add_child(gold_label)
	# The message gets its own line and wraps, so for example the whole quest text can be read.
	msg_label = UI.label("", 14, UI.GOOD)
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.custom_minimum_size.x = 300
	body.add_child(msg_label)
	msg_label.text = String(last_msg[0])
	msg_label.add_theme_color_override("font_color", UI.GOOD if bool(last_msg[1]) else UI.BAD)
	if sheets:
		sheets.refresh()


var _list_focus := false


func _visit() -> void:
	if guild_list == null or not is_instance_valid(guild_list):
		return
	var sel := guild_list.get_selected_items()
	if sel.is_empty():
		return
	var g := String(listed[sel[0]])
	if g == visited:
		return
	visited = g
	# With the arrow keys: the list keeps focus when the screen is redrawn.
	_list_focus = guild_list.has_focus()
	_draw()


func _exp_info() -> void:
	_popup("Current Experience Information", Game.guild_info_text(Game.active_char()))


func _read_log() -> void:
	var lines: Array = Game.guild_logs.get(visited, [])
	_popup("%s Guild Log" % DB.GUILDS[visited]["name"],
		"\n".join(lines.slice(maxi(0, lines.size() - 25))) if not lines.is_empty() else "The log is empty.")


func _make_level() -> void:
	var c := Game.active_char()
	if not Game.can_train(c):
		_popup("Make Level", "You do not currently have enough experience to make a level.\n\n" + Game.guild_info_text(c))
		return
	var before := int(c["level"])
	var t := Game.train(c)
	if int(c["level"]) > before:
		Sound.play("MAKELEV")
		Game.guild_log_add(String(c["guild"]), "%s has made level %d." % [c["name"], c["level"]])
		var boxes := [["MAKE LEVEL", "Congratulations!\nYou are now Level %d!" % c["level"]]]
		boxes.append_array(Game.claim_mastership(c))
		# New quest from the guild: its own popup, so it is not only in the message line.
		if Game.quest_text(c) != "":
			var q: Dictionary = c["quest"]
			var how := Lang.t("Dræb monstret et sted i dybet.") if String(q.get("type", "")) == "monster" \
				else Lang.t("Find tingen og bring den til lauget.")
			boxes.append(["QUEST", Lang.t("Lauget har givet dig en opgave!\n\n%s\n\n%s\nDu kan ikke stige et niveau igen, før opgaven er løst.") % [Game.quest_text(c), how]])
		_popup_chain(boxes)
	say(t, int(c["level"]) > before)
	Game.save_game()
	_draw()


## cmdJoin_Click: warning below level 10, the question (with price if you are already in a
## guild other than the current one), cursed equipment, payment, and then the guild is the current one.
func _join() -> void:
	var c := Game.active_char()
	var g := visited
	var member: bool = c.get("guild_levels", {}).has(g)
	if member:
		_do_join(c, g, 0)
		return
	var cost := Game.join_cost(c, g)
	var priced: bool = c.get("guild_levels", {}).size() > 1 or cost > 0
	var ask := ""
	if Game.highest_guild_level(c) < 10:
		ask += "A WARNING!\nYour combined experience is below that which is recommended.\n" \
			+ "Our requirements for advancement may be too difficult for you at this point.\n\n"
	if priced:
		ask += "Cost to join the %s's guild\nis %s.\nDo you wish to join?" % [DB.GUILDS[g]["name"], Game.fmt(cost)]
	else:
		ask += "Join the %s's guild?" % DB.GUILDS[g]["name"]
	var dlg := ConfirmationDialog.new()
	dlg.title = "JOIN GUILD"
	dlg.dialog_text = Lang.msg(ask)
	dlg.ok_button_text = "Yes"
	dlg.cancel_button_text = "No"
	add_child(dlg)
	dlg.confirmed.connect(func():
		dlg.queue_free()
		_do_join(c, g, cost))
	dlg.canceled.connect(dlg.queue_free)
	UI.popup_dialog(dlg)


func _do_join(c: Dictionary, g: String, cost: int) -> void:
	for slot in c.get("cursed", {}):
		if c["cursed"][slot]:
			_popup("Join Guild", "Your Aura is Tainted with one or more cursed items!")
			return
	if cost > 0:
		if Game.gold + Game.bank_gold < cost:
			_popup("Join Guild", "Not enough gold!")
			return
		var hand := mini(cost, Game.gold)
		Game.gold -= hand
		Game.bank_gold -= cost - hand
	var was_member: bool = c.get("guild_levels", {}).has(g)
	Game.switch_guild(c, g)
	if not was_member:
		Game.guild_log_add(g, "%s has joined the guild." % c["name"])
	say("%s is now a member of the %s's guild (level %d)." % [c["name"], DB.GUILDS[g]["name"], c["level"]])
	Game.save_game()
	_draw()


## Several message boxes after each other (only one may be open at a time).
func _popup_chain(boxes: Array) -> void:
	if boxes.is_empty():
		return
	var dlg := AcceptDialog.new()
	dlg.title = String(boxes[0][0])
	dlg.dialog_text = Lang.msg(String(boxes[0][1]))
	add_child(dlg)
	var rest := boxes.slice(1)
	var next := func():
		dlg.queue_free()
		_popup_chain.call_deferred(rest)
	dlg.confirmed.connect(next)
	dlg.canceled.connect(next)
	UI.popup_dialog(dlg)


func _popup(title: String, text: String) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = title
	dlg.dialog_text = Lang.msg(text)
	add_child(dlg)
	dlg.confirmed.connect(dlg.queue_free)
	dlg.canceled.connect(dlg.queue_free)
	UI.popup_dialog(dlg)


## The F keys and Ctrl+letter change tabs, as in town.
func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and sheets != null and sheets.handle_key(k):
		get_viewport().set_input_as_handled()


# --- Controller (PadBuilding) -----------------------------------------------------------

func pad_tabs() -> Array:
	return [["guilds", "Guilds"]]


## The controller starts on the guild the character is in.
func pad_start_key(_tab: String) -> Variant:
	return String(Game.active_char().get("guild", ""))


func pad_rows(_tab: String) -> Array:
	var c := Game.active_char()
	var out := []
	if not c.has("name"):
		return out
	var levels: Dictionary = c.get("guild_levels", {})
	for gid in DB.GUILD_ORDER:
		if not DB.GUILDS.has(gid):
			continue
		if DB.GUILDS[gid].has("racemask") and not Game.guild_allows_race(gid, String(c["race"])):
			continue
		if not Game.guild_allows_align(gid, String(c.get("align", "neutral"))):
			continue
		var r := {"text": String(DB.GUILDS[gid]["name"]), "key": String(gid), "g": String(gid)}
		if levels.has(gid):
			r["sub"] = str(int(c["level"] if gid == c["guild"] else levels[gid]))
		if gid == c["guild"]:
			r["col"] = UI.SKIN_TITLE
		out.append(r)
	return out


func pad_detail(_tab: String, r: Dictionary) -> String:
	var c := Game.active_char()
	if r.is_empty() or not c.has("name"):
		return Lang.t("Ingen karakter er valgt.")
	visited = String(r["g"])
	var g := visited
	var greet := Game.guild_greeting(c, g)
	var lines := ["[font_size=24][color=#ffd76a]Welcome to the %s's guild![/color][/font_size]" % DB.GUILDS[g]["name"], ""]
	lines.append("[color=#c9a25a]GuildMaster[/color]   %s" % Game.guildmaster_text(g, c))
	lines.append("")
	lines.append("[color=#c9a25a]Stats Required[/color]")
	var req := Game.guild_requirements(g)
	var st := []
	for k in DB.STATS:
		var low := int(c[k]) < int(req[k])
		st.append("%s [color=%s]%d[/color]" % [String(k).capitalize(), "#ff7a6a" if low else "#f2e6cc", int(req[k])])
	lines.append("   ".join(st))
	lines.append("")
	lines.append(("[color=#ff7a6a]%s[/color]" if bool(greet[1]) else "%s") % String(greet[0]))
	if g == String(c["guild"]):
		lines.append("")
		lines.append(Game.guild_info_text(c))
		if Game.quest_text(c) != "":
			lines.append("")
			lines.append("[color=#c9a25a]Quest[/color]  " + Game.quest_text(c))
	return "\n".join(lines)


func pad_actions(_tab: String, r: Dictionary) -> Array:
	var c := Game.active_char()
	if r.is_empty() or not c.has("name"):
		return []
	visited = String(r["g"])
	var out := []
	var is_current := visited == String(c["guild"])
	if is_current:
		out.append(["A", "Make Level", _make_level])
		out.append(["X", "Exp. Info", _exp_info])
	elif not bool(Game.guild_greeting(c, visited)[1]):
		var member: bool = c.get("guild_levels", {}).has(visited)
		out.append(["A", "Re-Acquaint" if member else "Join", _join])
	out.append(["Y", "Library", func(): LibraryDialog.open(self)])
	out.append(["R3", "Read Guild Log", _read_log])
	return out


func pad_message() -> String:
	return String(last_msg[0])
