class_name PadCreate
extends Control
## Create Character with a controller (UI.pad_ui): the same screen as the buildings. The ordinary
## dialog is still built (hidden) in title.gd, and this page controls its fields, so the rules
## (stat points, Auto, guilds, save) only exist in one place.
##   Tabs: Character (name, race, sex, alignment, portrait), Stats, Guilds and Save.
##   ◀▶ changes, A types the name/password or selects, B goes back to the main menu.

var t: Node   # title.gd
var pad: PadBuilding

const STAT_EN := {"str": "Strength", "int": "Intelligence", "wis": "Wisdom", "con": "Constitution",
	"cha": "Charisma", "dex": "Dexterity"}


static func make(title_screen: Node) -> PadCreate:
	var p := PadCreate.new()
	p.t = title_screen
	return p


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.01, 1.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.set_meta("pad_hidden", true)
	add_child(shade)
	ManualDialog._pad_backdrop(self)
	pad = PadBuilding.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.offset_bottom = -14
	add_child(pad)
	pad.setup(self, "Create Character", "")


func refresh() -> void:
	if pad != null:
		pad.refresh()


func pad_gold() -> bool:
	return false


func pad_no_chars() -> void:
	pass


func pad_no_alpha() -> void:
	pass


func pad_back() -> bool:
	t.call("_close")
	return true


func pad_back_text() -> String:
	return "Exit"


func pad_tabs() -> Array:
	return [["basic", Lang.t("Karakter")], ["stats", Lang.t("Evner")], ["guilds", Lang.msg("Guilds")],
		["save", Lang.t("Gem")]]


func _opt_step(d: int, o: OptionButton) -> void:
	if o.item_count == 0:
		return
	o.select(posmod(o.selected + d, o.item_count))
	o.item_selected.emit(o.selected)


func pad_rows(tab: String) -> Array:
	var out := []
	match tab:
		"basic":
			var nm := String(t.get("name_edit").text)
			out.append({"text": Lang.t("Navn"), "key": "name", "sub": nm if nm != "" else Lang.t("(tryk A)")})
			for e in [["race", Lang.t("Race"), t.get("race_opt")], ["sex", Lang.t("Køn"), t.get("gender_opt")],
					["align", "Alignment", t.get("align_opt")]]:
				var o: OptionButton = e[2]
				out.append({"text": String(e[1]), "key": String(e[0]), "sub": "◀ %s ▶" % Lang.msg(o.get_item_text(o.selected)),
					"adjust": _opt_step.bind(o)})
			out.append({"text": Lang.t("Portræt"), "key": "portrait", "sub": "◀▶",
				"adjust": func(d: int):
					t.set("portrait_idx", MordorPics.step_portrait(int(t.get("portrait_idx")), d))
					t.call("_show_portrait")})
		"stats":
			var lim := Game.race_limits(String(t.call("_c_race")))
			var bs: Dictionary = t.get("base_stats")
			for k in DB.STATS:
				out.append({"text": String(STAT_EN.get(k, k)), "key": "st_" + String(k),
					"sub": "◀ %d ▶   (%d-%d)" % [int(bs[k]), int(lim["min"][k]), int(lim["max"][k])],
					"adjust": func(d: int): t.call("_adjust", String(k), d)})
			out.append({"text": Lang.t("Point tilbage"), "key": "points", "sub": str(int(t.get("points_left"))),
				"col": Color(1.0, 0.83, 0.42)})
		"guilds":
			var race := String(t.call("_c_race"))
			var al := String(t.call("_c_align"))
			var bs: Dictionary = t.get("base_stats")
			for g in DB.GUILD_ORDER:
				if not Game.guild_allows_race(g, race):
					continue
				var ok: bool = Game.guild_allows_align(g, al) and Game.meets_guild(bs, g)
				out.append({"text": String(DB.GUILDS[g]["name"]), "key": "g_" + String(g), "g": String(g),
					"sub": Lang.t("Kan optages") if ok else "", "dim": not ok})
		"save":
			var pw := String(t.get("pw1").text)
			out.append({"text": "Password", "key": "pw", "sub": "•".repeat(pw.length()) if pw != "" else Lang.t("(valgfri)")})
			out.append({"text": Lang.t("Gem karakter"), "key": "save", "col": Color(1.0, 0.83, 0.42)})
	return out


func pad_message() -> String:
	var m: Label = t.get("dlg_msg")
	return m.text if m != null else ""


func pad_detail(tab: String, r: Dictionary) -> Variant:
	if tab == "guilds" and r.has("g"):
		return _guild_text(String(r["g"]))
	return _summary()


func pad_detail_pic(tab: String, _r: Dictionary) -> Texture2D:
	if tab == "guilds":
		return null
	return MordorPics.portrait(int(t.get("portrait_idx")))


func _summary() -> String:
	var nm := String(t.get("name_edit").text)
	var race := String(t.call("_c_race"))
	var b := "[b]%s[/b]\n" % (nm if nm != "" else Lang.t("(uden navn)"))
	b += "%s %s, %s\n\n" % [Lang.msg(t.get("gender_opt").get_item_text(t.get("gender_opt").selected)),
		Lang.t(String(DB.RACES[race]["name"])), Lang.msg(t.get("align_opt").get_item_text(t.get("align_opt").selected))]
	var bs: Dictionary = t.get("base_stats")
	var parts := []
	for k in DB.STATS:
		parts.append("%s %d" % [Lang.msg(String(k).capitalize()), int(bs[k])])
	b += "   ".join(parts) + "\n"
	b += Lang.t("Point tilbage") + ": %d\n\n" % int(t.get("points_left"))
	var ok := []
	for g in DB.GUILD_ORDER:
		if Game.guild_allows_race(g, race) and Game.guild_allows_align(g, String(t.call("_c_align"))) \
				and Game.meets_guild(bs, g):
			ok.append(String(DB.GUILDS[g]["name"]))
	b += Lang.t("Kan optages i") + ": " + (", ".join(ok) if not ok.is_empty() else "-")
	return b


func _guild_text(g: String) -> String:
	var gd: Dictionary = DB.GUILDS[g]
	var req: Dictionary = gd.get("min", {})
	var bs: Dictionary = t.get("base_stats")
	var b := "[b]%s[/b]\n\n" % gd["name"]
	for k in DB.STATS:
		var need := int(req.get(k, 0))
		if need <= 0:
			continue
		var have := int(bs[k])
		b += "[color=%s]%s %d[/color]   (%d)\n" % ["#9be08a" if have >= need else "#ff8a70", Lang.msg(String(STAT_EN.get(k, k))), need, have]
	var al := []
	for a in ["good", "neutral", "evil"]:
		if Game.guild_allows_align(g, a):
			al.append(Lang.msg(a.capitalize()))
	b += "\n" + Lang.msg("Alignment") + ": " + "/".join(al)
	return b


func pad_actions(tab: String, r: Dictionary) -> Array:
	if r.is_empty():
		return []
	match String(r.get("key", "")):
		"name":
			return [["A", "Type name", _type_name]]
		"pw":
			return [["A", "Type password", _type_pw]]
		"save":
			return [["A", "Save", _save]]
	if tab == "guilds" and r.has("g") and bool(r.get("dim", false)) \
			and not (t.call("_auto_plan", String(r["g"])) as Dictionary).is_empty() \
			and Game.guild_allows_align(String(r["g"]), String(t.call("_c_align"))):
		return [["A", "Auto", _auto.bind(String(r["g"]))]]
	return []


func _type_name() -> void:
	var le: LineEdit = t.get("name_edit")
	PadKeyboard.open(self, Lang.t("Navn"), le.text, false, le.max_length, _set_name)


func _set_name(s: String) -> void:
	(t.get("name_edit") as LineEdit).text = s
	refresh()


func _type_pw() -> void:
	PadKeyboard.open(self, "Password", "", true, 16, _set_pw)


func _set_pw(s: String) -> void:
	(t.get("pw1") as LineEdit).text = s
	(t.get("pw2") as LineEdit).text = s
	refresh()


func _save() -> void:
	t.call("_save_character")
	if is_instance_valid(self) and not is_queued_for_deletion():
		refresh()


func _auto(g: String) -> void:
	t.call("_auto_stats", g)
	refresh()
