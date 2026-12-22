class_name ManualDialog
extends CenterContainer
## The manual: topics on the left, text on the right and a search that finds all topics with
## the search word and highlights it in the text. The game stands still while it is open.
## The text is in ManualText (Danish or English by the language in Options).

var topics: Array = []          # [{title, lines: Array, plain: String}]
var shown: Array = []           # index in topics, which the list shows right now
var search: LineEdit
var list: ItemList
var text: RichTextLabel
var hits_label: Label
var _was_paused := false


static func open(parent: Node, topic: String = "") -> ManualDialog:
	var d := ManualDialog.new()
	parent.add_child(d)
	if topic != "":
		d.show_topic_named(topic)
	return d


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	_was_paused = get_tree().paused
	get_tree().paused = true
	if UI.pad_ui:
		_build_pad()
		return
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var win := UI.window("Manual")
	add_child(win)
	var vp := get_viewport().get_visible_rect().size
	var body := UI.vbox(8)
	body.custom_minimum_size = Vector2(minf(1000.0, vp.x - 60.0), minf(680.0, vp.y - 90.0))
	UI.window_body(win).add_child(body)

	var top := UI.hbox(8)
	body.add_child(top)
	top.add_child(UI.label(Lang.t("Søg:"), 15))
	search = LineEdit.new()
	search.placeholder_text = Lang.t("Skriv et ord, fx kiste, opgave eller tåge")
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t): _filter())
	top.add_child(search)
	hits_label = UI.label("", 13, UI.DIM)
	top.add_child(hits_label)

	var cols := HSplitContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)
	list = ItemList.new()
	list.custom_minimum_size.x = 230
	list.add_theme_font_size_override("font_size", 15)
	list.item_selected.connect(func(i): _show(int(shown[i])))
	cols.add_child(list)
	var page := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = UI.INFO_BG
	ps.set_content_margin_all(10)
	ps.border_color = UI.SHADOW
	ps.set_border_width_all(1)
	page.add_theme_stylebox_override("panel", ps)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(page)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.scroll_active = true
	text.selection_enabled = true
	text.add_theme_color_override("default_color", UI.TEXT)
	text.add_theme_font_size_override("normal_font_size", 16)
	text.add_theme_font_size_override("bold_font_size", 17)
	text.meta_clicked.connect(func(m): show_topic_named(str(m)))
	page.add_child(text)

	var row := UI.hbox(8)
	body.add_child(row)
	row.add_child(UI.wrap_label(Lang.t("Manualen er skrevet til denne udgave. Tabellerne kommer fra dine egne Mordor-data."), 12, UI.DIM))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	row.add_child(UI.access(UI.button(Lang.t("Luk"), close, 110), "l"))

	_parse(ManualText.source())
	_filter()
	if not shown.is_empty() and text.text == "":
		list.select(0)
		_show(int(shown[0]))
	search.grab_focus.call_deferred()


# --- Controller (UI.pad_ui): the topics as a list, the text on the right (the right stick scrolls) ----

var pad: PadBuilding


func _build_pad() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.01, 1.0)
	shade.custom_minimum_size = get_viewport().get_visible_rect().size   # CenterContainer otherwise gives 0 × 0
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_meta("pad_hidden", true)
	add_child(shade)
	_parse(ManualText.source())
	_pad_backdrop(self)
	pad = PadBuilding.new()
	# A little lower than the screen: CenterContainer centers it, so the buttons at the bottom are not cut off.
	pad.custom_minimum_size = get_viewport().get_visible_rect().size - Vector2(0, 30)
	add_child(pad)
	pad.setup(self, tr("Manual"), "")
	pad.offset_bottom = -14


func pad_gold() -> bool:
	return false


# The topic titles are short; the tables in the text need the room.
func pad_list_ratio() -> float:
	return 0.5


func pad_no_chars() -> void:
	pass


func pad_no_alpha() -> void:
	pass


func pad_back() -> bool:
	close()
	return true


func pad_back_text() -> String:
	return "Close"


func pad_tabs() -> Array:
	return [["topics", Lang.t("Emner")]]


func pad_rows(_tab: String) -> Array:
	var out := []
	for i in topics.size():
		out.append({"text": String(topics[i]["title"]), "i": i, "key": "t%d" % i})
	return out


func pad_detail(_tab: String, r: Dictionary) -> String:
	if r.is_empty():
		return ""
	# Dark background: the headings in gold instead of dark blue.
	return _topic_bb(int(r["i"]), "").replace("#000080", "#ffd36b")


func pad_actions(_tab: String, _r: Dictionary) -> Array:
	return []


func close() -> void:
	get_tree().paused = _was_paused
	queue_free()


func show_topic_named(name: String) -> void:
	if topics.is_empty():
		_parse(ManualText.source())
	for i in topics.size():
		if String(topics[i]["title"]).to_lower() == name.to_lower():
			if pad != null:
				pad.sel = i
				pad.refresh()
				return
			if list != null:
				search.text = ""
				_filter()
				list.select(shown.find(i))
			_show(i)
			return


func _parse(src: String) -> void:
	topics = []
	var cur: Dictionary = {}
	for raw in src.split("\n"):
		var ln := String(raw)
		if ln.begins_with("# "):
			cur = {"title": ln.substr(2).strip_edges(), "lines": []}
			topics.append(cur)
		elif not cur.is_empty():
			cur["lines"].append(ln)
	for t in topics:
		var lines: Array = t["lines"]
		var out := []
		for ln in lines:
			var s := String(ln)
			var key := s.strip_edges()
			if TABLES.has(key):
				for part in _table_text(key).split("\n"):
					out.append(part)
			else:
				out.append(s)
		t["lines"] = out
		var re := RegEx.create_from_string("\\[[^\\]]*\\]")
		var plain := []
		for ln in out:
			plain.append(re.sub(String(ln).replace("[lb]", "["), " ", true) if String(ln).begins_with("[table") else String(ln))
		t["plain"] = (String(t["title"]) + "\n" + "\n".join(plain)).to_lower()


func _filter() -> void:
	var q := search.text.strip_edges().to_lower()
	list.clear()
	shown = []
	var total := 0
	for i in topics.size():
		var n := 0
		if q != "":
			n = String(topics[i]["plain"]).count(q)
			if n == 0:
				continue
		total += n
		shown.append(i)
		list.add_item(String(topics[i]["title"]) + ("  (%d)" % n if q != "" else ""))
	if q == "":
		hits_label.text = ""
	elif shown.is_empty():
		hits_label.text = Lang.t("Intet fundet")
	else:
		hits_label.text = Lang.t("%d fund i %d emner") % [total, shown.size()]
	if not shown.is_empty():
		list.select(0)
		_show(int(shown[0]))
	elif q != "":
		text.text = ""


func _show(i: int) -> void:
	var q := search.text.strip_edges() if search != null else ""
	text.text = _topic_bb(i, q)
	text.scroll_to_line(0)


## The topic's text as BBCode (headings, bullet lists, tables; the search word highlighted).
func _topic_bb(i: int, q: String) -> String:
	var t: Dictionary = topics[i]
	var b := "[font_size=24][color=#000080][b]%s[/b][/color][/font_size]\n" % _hl(String(t["title"]), q)
	var in_list := false
	for ln in t["lines"]:
		var s := String(ln)
		if s.begins_with("[table"):
			b += s + "\n"
			continue
		if s.begins_with("## "):
			b += ("" if b.ends_with("\n\n") else "\n") + "[font_size=19][color=#000080][b]%s[/b][/color][/font_size]\n" % _hl(s.substr(3), q)
		elif s.begins_with("- "):
			b += "  •  %s\n" % _hl(s.substr(2), q)
		elif s.strip_edges() == "":
			b += "\n" if not b.ends_with("\n\n") else ""
		else:
			b += _hl(s, q) + "\n"
	return b


static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


## Highlight the search word in raw text; the text is escaped here, so the search never hits bbcode.
static func _hl(s: String, q: String) -> String:
	if q == "":
		return _esc(s)
	var low := s.to_lower()
	var ql := q.to_lower()
	var out := ""
	var at := 0
	while true:
		var j := low.find(ql, at)
		if j < 0:
			break
		out += _esc(s.substr(at, j - at)) + "[bgcolor=#ffd84a]" + _esc(s.substr(j, q.length())) + "[/bgcolor]"
		at = j + q.length()
	return out + _esc(s.substr(at))


# --- Tables from the player's data -------------------------------------------

## Placeholders in ManualText and the functions that make their text from the player's data.
const TABLES := ["{RACES}", "{RACE_RES}", "{GUILDS}", "{GUILD_STATS}", "{SPELLS}", "{GUILD_SPELLS}"]


static func _table_text(key: String) -> String:
	match key:
		"{RACES}":
			return _races_table()
		"{RACE_RES}":
			return _race_res_table()
		"{GUILDS}":
			return _guilds_table()
		"{GUILD_STATS}":
			return _guild_stats_table()
		"{SPELLS}":
			return _spells_tables()
		"{GUILD_SPELLS}":
			return _guild_spells_text()
	return ""
const ABILITY_NAMES := ["Thief", "Back", "Crit", "Swing", "Fight", "Perc"]
const ABILITY_NAMES_DA := ["Tyv", "Ryg", "Krit", "Slag", "Kamp", "Opf"]
const RESIST_SHORT := ["Fire", "Cold", "Elec", "Mind", "Dis", "Pois", "Mag", "Stone", "Para", "Drain", "Acid"]
const RESIST_SHORT_DA := ["Ild", "Kul", "Elek", "Sind", "Syg", "Gift", "Magi", "Sten", "Lam", "Dræn", "Syre"]

static func _cell(s: String, head: bool = false) -> String:
	var t := s.replace("[", "[lb]")
	return "[cell padding=4,2,4,2]%s[/cell]" % ("[b]%s[/b]" % t if head else t)


static func _aligns(mask: int, bits: Dictionary) -> String:
	var out := []
	for a in [["good", "G"], ["neutral", "N"], ["evil", "O" if Lang.lang() == "da" else "E"]]:
		if mask & int(bits[a[0]]):
			out.append(a[1])
	return "/".join(out)


static func _races_table() -> String:
	if DB.RACE_ORDER.is_empty():
		return ""
	var heads := ["Race"]
	for k in DB.STATS:
		heads.append(Lang.msg(String(k).capitalize()).to_upper())
	heads += ["Bonus", Lang.msg("Align"), Lang.t("Maks. alder")]
	var b := "[table=%d]" % heads.size()
	for h in heads:
		b += _cell(h, true)
	for r in DB.RACE_ORDER:
		var lim := Game.race_limits(String(r))
		b += _cell(Lang.t(String(DB.RACES[r]["name"])))
		for k in DB.STATS:
			b += _cell("%d-%d" % [int(lim["min"][k]), int(lim["max"][k])])
		b += _cell(str(int(lim["points"])))
		b += _cell(_aligns(int(lim["align"]), {"good": 1, "neutral": 2, "evil": 4}))
		b += _cell(str(int(DB.RACES[r].get("maxage", 100))))
	return b + "[/table]"


static func _guilds_table() -> String:
	if DB.GUILD_ORDER.is_empty():
		return ""
	var heads := [Lang.msg("Guild")]
	for k in DB.STATS:
		heads.append(Lang.msg(String(k).capitalize()).to_upper())
	heads += [Lang.msg("Align"), Lang.t("Racer")]
	var b := "[table=%d]" % heads.size()
	for h in heads:
		b += _cell(h, true)
	for gid in DB.GUILD_ORDER:
		if not DB.GUILDS.has(gid):
			continue
		var g: Dictionary = DB.GUILDS[gid]
		var req: Dictionary = g.get("req6", g.get("min", {}))
		b += _cell(String(g["name"]))
		for k in DB.STATS:
			b += _cell(str(int(req.get(k, 0))) if int(req.get(k, 0)) > 0 else "-")
		b += _cell(_aligns(int(g.get("align", 7)), Game.ALIGN_BITS))
		var races := []
		for r in DB.RACE_ORDER:
			if not g.has("racemask") or Game.guild_allows_race(gid, String(r)):
				races.append(Lang.t(String(DB.RACES[r]["name"])))
		b += _cell(", ".join(races) if races.size() < DB.RACE_ORDER.size() else Lang.t("alle"))
	return b + "[/table]"


func _input(event: InputEvent) -> void:
	if pad != null:
		var pb := event as InputEventJoypadButton
		if pb != null and pb.pressed and pb.button_index == JOY_BUTTON_START:
			get_viewport().set_input_as_handled()
			close()
		return
	var jb := event as InputEventJoypadButton
	if jb != null and jb.pressed:
		match jb.button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				get_viewport().set_input_as_handled()
				close()
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP:
				get_viewport().set_input_as_handled()
				if shown.is_empty():
					return
				var sel := list.get_selected_items()
				var i := int(sel[0]) if not sel.is_empty() else 0
				i = clampi(i + (1 if jb.button_index == JOY_BUTTON_DPAD_DOWN else -1), 0, shown.size() - 1)
				list.select(i)
				_show(int(shown[i]))
		return
	var jm := event as InputEventJoypadMotion
	if jm != null and jm.axis == JOY_AXIS_RIGHT_Y and absf(jm.axis_value) > 0.5:
		text.get_v_scroll_bar().value += 40.0 * signf(jm.axis_value)
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


static func _num(v: float) -> String:
	var t := "%.2f" % v
	return t.trim_suffix("0").trim_suffix("0").trim_suffix(".")


## The races' experience factor and resistance in percent (the order of Sheets.RESIST_NAMES).
static func _race_res_table() -> String:
	if DB.RACE_ORDER.is_empty():
		return ""
	var heads := ["Race", Lang.msg("Exp")]
	heads += RESIST_SHORT_DA if Lang.lang() == "da" else RESIST_SHORT
	var b := "[table=%d]" % heads.size()
	for h in heads:
		b += _cell(h, true)
	for r in DB.RACE_ORDER:
		var rd: Dictionary = DB.RACES[r]
		var res: Array = rd.get("resist", [])
		b += _cell(String(rd["name"]))
		b += _cell(_num(float(rd.get("expf", 0.0))))
		for i in Sheets.RESIST_NAMES.size():
			b += _cell(str(int(res[i])) if i < res.size() else "-")
	return b + "[/table]"


## The guilds' hits (AH/ML/MH), experience factor, quest numbers and skill weights.
static func _guild_stats_table() -> String:
	if DB.GUILD_ORDER.is_empty():
		return ""
	var heads := [Lang.msg("Guild"), "AH", "ML", "MH", Lang.msg("Exp"), Lang.msg("Quest")]
	heads += ABILITY_NAMES_DA if Lang.lang() == "da" else ABILITY_NAMES
	var b := "[table=%d]" % heads.size()
	for h in heads:
		b += _cell(h, true)
	for gid in DB.GUILD_ORDER:
		if not DB.GUILDS.has(gid):
			continue
		var g: Dictionary = DB.GUILDS[gid]
		if not g.has("ah"):
			continue
		var ab: Array = g.get("abil", [])
		b += _cell(String(g["name"]))
		for k in ["ah", "ml", "mh"]:
			b += _cell(str(int(g[k])))
		b += _cell(_num(float(g.get("expf", 0.0))))
		b += _cell(str(int(g.get("quest", 0))))
		for i in ABILITY_NAMES.size():
			var v := float(ab[i]) if i < ab.size() else 0.0
			b += _cell(_num(v) if v > 0.0 else "-")
	return b + "[/table]"


## Which guilds learn a spell, and from which guild level: "Sorcerer 3, Mage 5".
static func _spell_guilds(sid: String) -> String:
	var out := []
	for gid in DB.GUILD_ORDER:
		if not DB.GUILDS.has(gid):
			continue
		var sp: Dictionary = DB.GUILDS[gid].get("spells", {})
		if sp.has(sid):
			out.append("%s %d" % [String(DB.GUILDS[gid]["name"]), int(sp[sid])])
	return ", ".join(out) if not out.is_empty() else "-"


## One table per school with level, base cost and guilds.
static func _spells_tables() -> String:
	var by_class := {}
	for sid in DB.SPELL_ORDER:
		var sp: Dictionary = DB.SPELLS.get(sid, {})
		if not sp.has("mclass"):
			continue
		var c := int(sp["mclass"])
		if not by_class.has(c):
			by_class[c] = []
		by_class[c].append(String(sid))
	var lines := []
	for c in range(Sheets.SPELL_CLASSES.size()):
		if not by_class.has(c):
			continue
		var ids: Array = by_class[c]
		ids.sort_custom(func(a, b2): return int(DB.SPELLS[a]["level"]) < int(DB.SPELLS[b2]["level"]))
		lines.append("## " + Sheets.school_name(c))
		var b := "[table=4]"
		for h in [Lang.t("Besværgelse"), Lang.msg("Level"), "Mana", Lang.msg("Guilds")]:
			b += _cell(h, true)
		for sid in ids:
			var sp: Dictionary = DB.SPELLS[sid]
			b += _cell(String(sp["name"]))
			b += _cell(str(int(sp["level"])))
			b += _cell(str(int(sp.get("u4", sp.get("mp", 0)))))
			b += _cell(_spell_guilds(sid))
		lines.append(b + "[/table]")
	return "\n".join(lines)


## Each guild's spells, grouped by the guild level where they can be learned.
static func _guild_spells_text() -> String:
	var lines := []
	for gid in DB.GUILD_ORDER:
		if not DB.GUILDS.has(gid):
			continue
		var g: Dictionary = DB.GUILDS[gid]
		var sp: Dictionary = g.get("spells", {})
		lines.append("## " + String(g["name"]))
		if sp.is_empty():
			lines.append(Lang.t("Ingen besværgelser."))
			continue
		var by_lvl := {}
		for sid in sp:
			if not DB.SPELLS.has(sid):
				continue
			var l := int(sp[sid])
			if not by_lvl.has(l):
				by_lvl[l] = []
			by_lvl[l].append(String(DB.SPELLS[sid]["name"]))
		var lvls := by_lvl.keys()
		lvls.sort()
		for l in lvls:
			var names: Array = by_lvl[l]
			names.sort()
			lines.append("- %s %d: %s" % [Lang.t("Niveau"), int(l), ", ".join(names)])
		lines.append("")
	return "\n".join(lines)


## Background behind the controller screen: the town's picture, dimmed (instead of all black).
static func _pad_backdrop(parent: Control) -> void:
	var path := "res://own_art/ui/bg/title_bg.png"
	if not ResourceLoader.exists(path):
		return
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.modulate = Color(0.3, 0.28, 0.27)
	tr.custom_minimum_size = parent.get_viewport().get_visible_rect().size
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_meta("pad_hidden", true)
	parent.add_child(tr)
