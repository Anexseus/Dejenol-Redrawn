class_name GuildInfoWindow
extends CenterContainer
## Guild & Race Information (til Create Character). Gilder: beskrivelse, krav (stats, racer,
## alignment) og hvilke besværgelser man lærer på hvilket gilde-niveau. Racer: beskrivelse,
## stat-grænser, levetid, modstandskraft og hvilke gilder de kan komme i.
## Beskrivelserne er fra spillerens egen Mordor-hjælp (MORDOR.hhc), ellers en kort tekst.
## Krav, man ikke opfylder med de valgte stats/race/alignment, står med rødt.

const GUILD_BLURB := {
	"Nomad": "Everyone starts here. Learns quickly and fights decently, with some thieving and no magic.",
	"Warrior": "The best pure fighter: most hits, the best weapons and the quickest at critical hits. No spells.",
	"Paladin": "A fighter with critical hits and some healing magic.",
	"Ninja": "Weapon master with critical hits and backstab, but very restricted in armour and items.",
	"Villain": "A fallen thief who fights, backstabs, lands critical hits and knows some healing.",
	"Seeker": "The explorer: levitation, teleport, locating characters and mapping. Fights well, no attack spells.",
	"Thief": "Best at finding treasure and opening chests, and backstabs, but a weak fighter.",
	"Scavenger": "Half warrior, half thief: fights and steals almost as well as each of them.",
	"Mage": "Charms and binds monsters as companions and can cure, but cannot raise the dead.",
	"Sorcerer": "Strong damage spells and protection spells, but no healing.",
	"Wizard": "Teleports the party, with damage spells like a Healer and protection like a Sorcerer.",
	"Healer": "The best at curing and raising the dead, with a good range of damage spells as well.",
}
const RACE_BLURB := {
	"Human": "Versatile and the quickest learners, accepted everywhere, but no resistances and the shortest life.",
	"Elf": "Natural spell casters with a long life and resistance to magic and mind, but frail fighters.",
	"Giant": "Huge warriors that resist most attacks; only a few guilds accept them.",
	"Gnome": "Charming and mostly good; fine mages, healers and paladins.",
	"Dwarf": "Curious and sturdy, fairly resistant to the elements, and found in many guilds.",
	"Ogre": "Very tough and hard to kill but dim-witted; good warriors and scavengers.",
	"Morloch": "Ugly but full of natural magic, with good resistance to poison and disease.",
	"Osiri": "Extremely dexterous thieves and scavengers, resistant to electricity and mind.",
	"Troll": "Strong and swift; good ninjas and scavengers, and seldom neutral.",
}

const STAT_NAMES := {"str": "Strength", "int": "Intelligence", "wis": "Wisdom", "con": "Constitution",
	"cha": "Charisma", "dex": "Dexterity"}

var race := ""
var align := ""
var stats: Dictionary = {}
var start_guild := ""

var guild_list: ItemList
var text: RichTextLabel
var guild_ids: Array = []
var mode := "guilds"
var tabs: HBoxContainer
var start_race := ""


static func open(parent: Control, race_id: String, align_id: String, cur_stats: Dictionary,
		guild: String = "", show_races: bool = false) -> GuildInfoWindow:
	var w := GuildInfoWindow.new()
	w.mode = "races" if show_races else "guilds"
	w.race = race_id
	w.align = align_id
	w.stats = cur_stats
	w.start_guild = guild
	parent.add_child(w)
	return w


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var win := UI.window("Guild & Race Information")
	add_child(win)
	var body := UI.vbox(8)
	UI.window_body(win).add_child(body)
	tabs = UI.hbox(0)
	body.add_child(tabs)
	var cols := UI.hbox(10)
	body.add_child(cols)

	guild_list = ItemList.new()
	guild_list.custom_minimum_size = Vector2(190, 470)
	guild_list.focus_mode = Control.FOCUS_NONE
	guild_list.add_theme_font_size_override("font_size", 15)
	cols.add_child(guild_list)
	guild_list.item_selected.connect(func(i: int): _show_item(String(guild_ids[i])))

	var tbg := StyleBoxFlat.new()
	tbg.bg_color = Color.WHITE
	tbg.border_color = UI.SHADOW
	tbg.set_border_width_all(2)
	tbg.set_content_margin_all(8)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.custom_minimum_size = Vector2(520, 470)
	text.add_theme_stylebox_override("normal", tbg)
	text.add_theme_font_size_override("normal_font_size", 14)
	text.add_theme_font_size_override("bold_font_size", 15)
	text.add_theme_color_override("default_color", Color(0.05, 0.05, 0.05))
	cols.add_child(text)

	body.add_child(UI.wrap_label(Lang.t("Grå laug kan ikke optage den valgte race eller det valgte livssyn. Rødt er krav, du ikke opfylder endnu."), 12, UI.DIM))
	start_race = race
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(row)
	row.add_child(UI.button("OK", queue_free, 110))

	_set_mode(mode)


func _set_mode(m: String) -> void:
	mode = m
	UI.clear(tabs)
	for t in [["guilds", "Guilds"], ["races", "Races"]]:
		tabs.add_child(UI.tab_button(t[1], mode == t[0], _set_mode.bind(t[0])))
	guild_list.clear()
	guild_ids = []
	var sel := 0
	var ids: Array = DB.GUILD_ORDER if mode == "guilds" else DB.RACE_ORDER
	for id in ids:
		var d: Dictionary = DB.GUILDS[id] if mode == "guilds" else DB.RACES[id]
		var i := guild_list.add_item(String(d["name"]))
		guild_ids.append(id)
		if mode == "guilds" and not _allowed(id):
			guild_list.set_item_custom_fg_color(i, Color(0.5, 0.5, 0.5))
		if id == (start_guild if mode == "guilds" else start_race):
			sel = i
	if not guild_ids.is_empty():
		guild_list.select(sel)
		_show_item(String(guild_ids[sel]))


func _show_item(id: String) -> void:
	if mode == "guilds":
		_show(id)
	else:
		_show_race(id)


## Originalens engelske navn ud fra id'et (g_sorcerer -> Sorcerer).
static func _en(id: String) -> String:
	return id.substr(2).capitalize()


static func _describe(topic: String, en: String, blurbs: Dictionary) -> String:
	# The original help file is English, so Danish always uses our own short description.
	var t := "" if Lang.lang() == "da" else HelpText.section(topic, en)
	if t == "":
		t = Lang.msg(String(blurbs.get(en, "")))
	return t


func _input(event: InputEvent) -> void:
	var jb := event as InputEventJoypadButton
	if jb != null and jb.pressed and jb.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
		get_viewport().set_input_as_handled()
		queue_free()
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		queue_free()


func _allowed(g: String) -> bool:
	return Game.guild_allows_race(g, race) and Game.guild_allows_align(g, align)


func _show(g: String) -> void:
	var gd: Dictionary = DB.GUILDS[g]
	var bad := "#b00000"
	var t := "[b][color=#000080]%s[/color][/b]\n" % gd["name"]
	var desc := _describe("The City: Guilds", _en(g), GUILD_BLURB)
	if desc != "":
		t += "[i]%s[/i]\n" % desc
	t += "\nAverage hits per level: %d (until level %d)    Experience factor: %s\n\n" % [
		int(gd.get("ah", 0)), int(gd.get("ml", 0)), _num(float(gd.get("expf", 0.0)))]

	# Stats
	t += "[b]Stats Required[/b]\n[table=6]"
	var req := Game.guild_requirements(g)
	for k in DB.STATS:
		var need := int(req.get(k, 0))
		var have := int(stats.get(k, 0))
		var col := bad if have < need else "#000000"
		t += "[cell]%s  [/cell][cell][color=%s]%d[/color]      [/cell]" % [STAT_NAMES.get(k, k), col, need]
	t += "[/table]\n\n"

	# Racer
	t += "[b]Races[/b]\n"
	var races := []
	for r in DB.RACE_ORDER:
		if Game.guild_allows_race(g, r):
			var nm := Lang.t(String(DB.RACES[r]["name"]))
			races.append("[u]%s[/u]" % nm if r == race else nm)
	if races.size() == DB.RACE_ORDER.size():
		t += "All races"
	else:
		t += ", ".join(races)
	if not Game.guild_allows_race(g, race):
		t += "  [color=%s](not %s)[/color]" % [bad, Lang.t(String(DB.RACES[race]["name"]))]
	t += "\n\n"

	# Alignment
	t += "[b]Alignment[/b]\n"
	var al := []
	for a in ["good", "neutral", "evil"]:
		if Game.guild_allows_align(g, a):
			al.append(("[u]%s[/u]" if a == align else "%s") % Lang.msg(a.capitalize()))
	t += ", ".join(al)
	if not Game.guild_allows_align(g, align):
		t += "  [color=%s](not %s)[/color]" % [bad, Lang.msg(align.capitalize())]
	t += "\n\n"

	# Besværgelser
	var learn: Dictionary = gd.get("spells", {})
	t += "[b]Spells[/b] (%d)\n" % learn.size()
	if learn.is_empty():
		t += "This guild learns no spells.\n"
	else:
		var rows := []
		for sid in learn:
			if DB.SPELLS.has(sid):
				rows.append([int(learn[sid]), String(sid)])
		rows.sort_custom(func(a: Array, b: Array) -> bool:
			if a[0] != b[0]:
				return a[0] < b[0]
			return String(DB.SPELLS[a[1]]["name"]) < String(DB.SPELLS[b[1]]["name"]))
		t += "[table=3][cell][b]Guild Lvl   [/b][/cell][cell][b]Spell[/b][/cell][cell][b]   Class[/b][/cell]"
		for r in rows:
			var sp: Dictionary = DB.SPELLS[r[1]]
			var mc := int(sp.get("mclass", -1))
			var cls: String = Sheets.school_name(mc)
			t += "[cell]%d[/cell][cell]%s[/cell][cell]   %s[/cell]" % [r[0], sp["name"], cls]
		t += "[/table]\n"
	text.text = Lang.msg(t)
	text.scroll_to_line(0)


static func _num(f: float) -> String:
	return str(int(f)) if is_equal_approx(f, roundf(f)) else "%.1f" % f


func _show_race(r: String) -> void:
	var rd: Dictionary = DB.RACES[r]
	var t := "[b][color=#000080]%s[/color][/b]\n" % rd["name"]
	var desc := _describe("Races", _en(r), RACE_BLURB)
	if desc != "":
		t += "[i]%s[/i]\n" % desc
	t += "\n[b]Stats[/b] (min-max)    %d extra points at creation\n[table=6]" % int(rd.get("points", 5))
	var lim := Game.race_limits(r)
	for k in DB.STATS:
		t += "[cell]%s  [/cell][cell]%d-%d      [/cell]" % [STAT_NAMES.get(k, k), int(lim["min"][k]), int(lim["max"][k])]
	t += "[/table]\n\n"
	t += "[b]Life span[/b]  %d years        [b]Experience factor[/b]  %s (lower learns faster)\n\n" % [
		int(rd.get("maxage", 100)), _num(float(rd.get("expf", 0.0)))]
	var al := []
	for a in ["good", "neutral", "evil"]:
		if Game.race_allows_align(r, a):
			al.append(a.capitalize())
	t += "[b]Alignment[/b]\n%s\n\n" % ", ".join(al)
	var res: Array = rd.get("resist", [])
	var rs := []
	for i in mini(res.size(), Sheets.RESIST_NAMES.size()):
		if int(res[i]) > 0:
			rs.append("%s %d%%" % [Sheets.resist_name(i), int(res[i])])
	t += "[b]Resistances[/b]\n%s\n\n" % (", ".join(rs) if not rs.is_empty() else "None")
	var gs := []
	for g in DB.GUILD_ORDER:
		if Game.guild_allows_race(g, r):
			gs.append(String(DB.GUILDS[g]["name"]))
	t += "[b]Guilds[/b]\n%s\n" % ", ".join(gs)
	text.text = Lang.msg(t)
	text.scroll_to_line(0)
