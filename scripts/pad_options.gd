class_name PadOptions
extends Control
## Options with a controller (UI.pad_ui): the same settings as the Options windows, but as tabs
## and lists in PadBuilding: up/down selects, ◀▶ or A changes, LB/RB switches tab, B closes.
## Used by the main menu's Options (title.gd) and Game Options (OptionsDialog).
##
## ctx (all optional):
##   close: Callable()            closes (called by B and "Close")
##   lang: Callable(idx)          changes language (0 = English, 1 = Danish); missing = cannot be changed here
##   modern: Callable(on)         switches Modern UI (the screen is rebuilt)
##   redraw: Callable()           redraws lists after an icon choice
##   title: bool                  the main menu: updates, log folder and Mordor data
##   check_now: Callable()        tjek for opdatering
##   update: Callable()           opens the update window, when a newer version was found
##   upd_status: Callable() -> String
##   data_status: Callable() -> String
##   classic: Callable()          open the ordinary window (for example to pick folders with the mouse)
##   exit: Callable()             leaves the game for the main menu (Y on every tab; the dungeon)
##   reset_windows: bool          show "Reset Windows" (town and the dungeon)

var ctx := {}
var pad: PadBuilding
var _msg := ""


static func make(c: Dictionary) -> PadOptions:
	var p := PadOptions.new()
	p.ctx = c
	return p


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.01, 0.97)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_meta("pad_hidden", true)
	add_child(shade)
	ManualDialog._pad_backdrop(self)
	pad = PadBuilding.new()
	add_child(pad)
	pad.setup(self, tr("Game Options") if not bool(ctx.get("title", false)) else tr("Options"), "")
	pad.offset_bottom = -14


func _close() -> void:
	var cb: Callable = ctx.get("close", Callable())
	if cb.is_valid():
		cb.call()
	else:
		queue_free()


# --- The PadBuilding host ------------------------------------------------------

func pad_gold() -> bool:
	return false


func pad_no_chars() -> void:
	pass


func pad_back() -> bool:
	_close()
	return true


func pad_back_text() -> String:
	return "Close"


func pad_message() -> String:
	return _msg


func pad_tabs() -> Array:
	var t := [["sound", Lang.t("Lyd")], ["display", Lang.t("Skærm")], ["play", Lang.t("Spil")],
		["bugs", tr("Original Bugs")], ["other", Lang.t("Andet")]]
	return t


func _onoff(on: bool) -> String:
	return Lang.t("Til") if on else Lang.t("Fra")


## Row with On/Off: ◀▶ and A toggle.
func _toggle(text: String, on: bool, cb: Callable, info: String = "") -> Dictionary:
	var flip := func(_d: int = 0):
		cb.call(not on)
	return {"text": text, "sub": _onoff(on), "col": PadHud.TEXT if on else PadHud.DIM.lightened(0.15),
		"adjust": flip, "act": flip, "info": info, "key": text}


## Row with a percentage (0..1 in steps of 5 %).
func _volume(text: String, v: float, cb: Callable, info: String = "") -> Dictionary:
	return {"text": text, "sub": "%d%%" % roundi(v * 100.0), "info": info, "key": text,
		"adjust": func(d: int): cb.call(clampf(snappedf(v + 0.05 * d, 0.05), 0.0, 1.0))}


## Row that picks between fixed choices (◀▶ browses, A takes the next).
func _choice(text: String, labels: Array, cur: int, cb: Callable, info: String = "",
		allowed: Callable = Callable()) -> Dictionary:
	var step := func(d: int):
		var i := cur
		for n in labels.size():
			i = posmod(i + d, labels.size())
			if not allowed.is_valid() or bool(allowed.call(i)):
				cb.call(i)
				return
	return {"text": text, "sub": String(labels[clampi(cur, 0, labels.size() - 1)]), "info": info,
		"key": text, "adjust": step, "act": step.bind(1)}


func pad_rows(tab: String) -> Array:
	var da := Lang.lang() == "da"
	var out := []
	match tab:
		"sound":
			out.append(_volume(tr("Music Vol."), Sound.music_volume, Sound.set_music_volume))
			out.append(_toggle(Lang.t("Musik"), Sound.music_on, func(on: bool):
				Sound.set_music(on)
				if on and not Sound.music_playing():
					Sound.music("THEME")))
			out.append(_volume(tr("FX Vol."), Sound.sfx_volume, func(v: float):
				Sound.set_sfx_volume(v)
				Sound.play("HIT")))
			out.append(_toggle(Lang.t("Lydeffekter"), Sound.sfx_on, func(on: bool): Sound.set_sfx(on)))
			out.append(_toggle(Lang.t("Hjælpelyd"), Sound.help_on, func(on: bool): Sound.set_help(on)))
			out.append(_toggle(Lang.t("Beskedlyd"), Sound.message_on, func(on: bool): Sound.set_message(on)))
		"display":
			var labels := []
			var scr := Display.screen_size()
			for sz in Display.SIZES:
				labels.append("%d × %d" % [sz.x, sz.y] + (" (4K)" if sz.x == 3840 else ""))
			out.append(_choice(Lang.t("Opløsning"), labels, Display.size_index(),
				func(i: int): Display.set_size_index(i),
				Lang.t("Vinduets størrelse. Størrelser over skærmens kan kun bruges i fuld skærm."),
				func(i: int) -> bool:
					var s: Vector2i = Display.SIZES[i]
					return s.x <= scr.x and s.y <= scr.y))
			out.append(_toggle(tr("Fullscreen"), Display.fullscreen, func(on: bool): Display.set_fullscreen(on)))
			var mcb: Callable = ctx.get("modern", Callable())
			out.append(_toggle(tr("Modern UI"), Display.modern, func(on: bool):
				if mcb.is_valid():
					mcb.call(on)
				else:
					Display.set_modern(on),
				"Parchment windows and wooden buttons, our own town pictures, dungeon textures and monster pictures,\nand the monsters as animated figures in the 3D view. Turn off for the original look."))
			var lay := []
			var cur := 0
			for i in Display.PAD_LAYOUTS.size():
				lay.append(String(Display.PAD_LAYOUTS[i][2 if da else 1]))
				if String(Display.PAD_LAYOUTS[i][0]) == Display.pad_layout:
					cur = i
			out.append(_choice("Controller-layout" if da else "Controller Layout", lay, cur,
				func(i: int): Display.set_pad_layout(String(Display.PAD_LAYOUTS[i][0])),
				("Auto: skærmen skifter til controller-layoutet, når du trykker på controlleren,\nog tilbage, når du bruger musen eller tastaturet." if da
				else "Auto: the screen switches to the controller layout when you press the controller,\nand back when you use the mouse or keyboard.")))
			var gl := []
			var gc := 0
			for i in Display.PAD_GUIDES.size():
				gl.append(String(Display.PAD_GUIDES[i][2 if da else 1]))
				if String(Display.PAD_GUIDES[i][0]) == Display.pad_guide:
					gc = i
			out.append(_choice("Knapguide" if da else "Button Guide", gl, gc,
				func(i: int): Display.set_pad_guide(String(Display.PAD_GUIDES[i][0])),
				Display.PAD_GUIDE_TIP_DA if da else Display.PAD_GUIDE_TIP))
			var rd: Callable = ctx.get("redraw", Callable())
			out.append(_toggle(tr("Own Pictures (not Mordor II)"), Display.own_pics, func(on: bool):
				Display.set_own_pics(on)
				if rd.is_valid():
					rd.call(),
				"Use this mod's own portraits and item icons instead of the Mordor II pictures.\nWithout Mordor II the own pictures are always used."))
			out.append(_toggle(tr("Item Icons in Classic"), Display.classic_icons, func(on: bool):
				Display.set_classic_icons(on)
				if rd.is_valid():
					rd.call(),
				"Show item pictures in the item lists and the store also in the classic look.\nThe original has none. The modern look always shows them."))
			out.append(_toggle(tr("Chests in 3D View"), Display.chests3d, func(on: bool): Display.set_chests3d(on),
				"Show chests as boxes on the floor in the dungeon.\nTakes effect when you next enter the dungeon."))
			out.append(_toggle(tr("Hit Slash Effect"), Display.slash_fx, func(on: bool): Display.set_slash_fx(on),
				"A glowing slash over the monster figure in the 3D view each time it is hit.\nNot in the original."))
			out.append(_toggle(tr("Touch Controls"), Display.touch_pad, func(on: bool): Display.set_touch_pad(on),
				"Large arrow and Fight buttons in their own window in the dungeon (for phones and tablets).\nTakes effect the next time you enter the dungeon."))
		"play":
			var sp := []
			var cs := 0
			for i in Display.COMBAT_SPEEDS.size():
				sp.append(String(Display.COMBAT_SPEEDS[i][2 if da else 1]))
				if is_equal_approx(float(Display.COMBAT_SPEEDS[i][0]), Display.combat_speed):
					cs = i
			out.append(_choice("Kampfart" if da else "Combat Speed", sp, cs,
				func(i: int): Display.set_combat_speed(float(Display.COMBAT_SPEEDS[i][0])),
				"Hvor hurtigt kamprunderne kommer. Originalen har én runde i sekundet." if da
				else "How fast the combat rounds come. The original has one round per second."))
			out.append(_toggle(tr("Tavern (Mordor II)"), Display.tavern, func(on: bool): Display.set_tavern(on)))
			out.append(_toggle(tr("Final Boss (Lord of the Deep)"), Display.boss, func(on: bool): Display.set_boss(on),
				"An extra final boss on the deepest level, with a victory screen when he falls.\nThe original has no final boss. Turn off to play it as the original."))
			out.append(_toggle(tr("Busier Store"), Display.busy_store, func(on: bool): Display.set_busy_store(on),
				"Other adventurers trade more with the store each time you return from the dungeon,\nso new items show up more often. The original only restocks a little, mostly after long rests."))
			out.append(_toggle(tr("Equipment Counts for Item Stats"), Display.gear_stats, func(on: bool): Display.set_gear_stats(on),
				"Stats from worn equipment count when an item needs certain stats, such as a tome's Int and Wis 10.\nThe original only uses your natural stats. Turn off to play it as the original."))
		"bugs":
			for f in Display.BUG_FIXES:
				var key := String(f[0])
				out.append(_toggle(tr(String(f[1])), Display.bug_fix(key), func(on: bool): Display.set_bug_fix(key, on),
					String(f[2])))
		"other":
			var lcb: Callable = ctx.get("lang", Callable())
			var lr := _choice(Lang.t("Sprog / Language"), ["English", "Dansk"], 1 if da else 0,
				func(i: int):
					if lcb.is_valid() and i != (1 if Lang.lang() == "da" else 0):
						# Deferred until after input handling: the language change rebuilds the screen and
						# removes this window while it is still in the middle of its own _input.
						lcb.call_deferred(i),
				"" if lcb.is_valid() else Lang.t("Sproget kan skiftes i byen."))
			if not lcb.is_valid():
				lr.erase("adjust")
				lr.erase("act")
				lr["dim"] = true
			out.append(lr)
			if bool(ctx.get("reset_windows", false)):
				out.append({"text": tr("Reset Windows"), "key": "reset", "act": func():
					WinLayout.reset_all(get_tree())
					_msg = Lang.t("Vinduerne er sat tilbage."),
					"info": Lang.t("Vinduerne i byen og dybet kan flyttes og trækkes større; her sættes de tilbage.")})
			if bool(ctx.get("title", false)):
				var cn: Callable = ctx.get("check_now", Callable())
				var us: Callable = ctx.get("upd_status", Callable())
				# A newer version was found: the same row now opens the update window.
				var newer := bool(Updater.last_info.get("newer", false))
				if newer:
					cn = ctx.get("update", Callable())
				out.append({"text": Updater._t("Update…", "Opdatér…") if newer else Updater._t("Check Now", "Tjek nu"),
					"key": "upd", "act": cn,
					"info": String(us.call()) if us.is_valid() else ""})
				out.append(_toggle(Updater._t("Check at Start", "Tjek ved start"), Display.check_updates,
					func(on: bool): Display.set_check_updates(on)))
				out.append({"text": Updater._t("Open Log Folder", "Åbn logmappen"), "key": "log",
					"act": func(): OS.shell_open(ProjectSettings.globalize_path("user://logs")),
					"info": Lang.t("Åbner mappen med spillets log, så den kan sendes med, når noget går galt.")})
				var ds: Callable = ctx.get("data_status", Callable())
				var cl: Callable = ctx.get("classic", Callable())
				out.append({"text": Lang.t("Mordor-data og billeder…"), "key": "data", "act": cl,
					"info": (String(ds.call()) + "\n\n" if ds.is_valid() else "")
						+ Lang.t("Mapper og installationsfiler vælges med musen i det almindelige vindue med indstillinger. Tryk A for at åbne det.")})
	return out


func pad_detail(_tab: String, r: Dictionary) -> String:
	if r.is_empty():
		return ""
	var b := "[b]%s[/b]" % String(r.get("text", ""))
	if String(r.get("sub", "")) != "":
		b += "\n[color=#ffd36b]%s[/color]" % String(r["sub"])
	var info := String(r.get("info", ""))
	if info != "":
		b += "\n\n" + tr(info).replace("\n", " ")
	return b


func pad_actions(_tab: String, r: Dictionary) -> Array:
	var out := []
	if r.has("act") and (r["act"] as Callable).is_valid():
		var cb: Callable = r["act"]
		var lab := "Change" if r.has("adjust") else "Choose"
		out.append(["A", lab, func():
			_msg = ""
			cb.call()])
	var ex: Callable = ctx.get("exit", Callable())
	if ex.is_valid():
		out.append(["Y", "Exit to Main Menu", ex])
	return out
