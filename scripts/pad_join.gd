class_name PadJoin
extends Control
## Join with a controller (UI.pad_ui): a list of those who can join the party. A selects,
## and the on-screen keyboard asks for the password (a character without a password joins right away).
##   In town it opens like a building (town.open_popup), in the dungeon as its own layer (standalone).
##   `on_join(name, password)` does the actual work; it returns a message or "".

var names: Array = []
var on_join: Callable
var on_close: Callable
var standalone := false
var title_text := "Ask to Join"
var action_text := "Ask to Join"   # "" = view only (Character List)
var empty_text := "Der er ingen her at følges med."
var pad: PadBuilding
var _msg := ""
## The town's Party menu (Y): the Leave tab, and the list stays after Join/Leave.
var names_fn: Callable      # loads the Join list again
var on_leave: Callable      # (index in the party) -> message


static func make(p_names: Array, p_join: Callable, p_close: Callable, p_standalone: bool) -> PadJoin:
	var p := PadJoin.new()
	p.names = p_names.duplicate()
	p.on_join = p_join
	p.on_close = p_close
	p.standalone = p_standalone
	p.set_meta("popup", "join")
	return p


func _ready() -> void:
	if not standalone:
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.set_meta("pad_hidden", true)
	add_child(shade)
	pad = PadBuilding.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.offset_left = 40
	pad.offset_right = -40
	pad.offset_top = 30
	pad.offset_bottom = -30
	add_child(pad)
	pad.setup(self, title_text, "")


func refresh() -> void:
	if pad != null:
		pad.refresh()
	elif has_meta("pad_building"):
		(get_meta("pad_building") as PadBuilding).refresh()


func pad_gold() -> bool:
	return false


func pad_no_chars() -> void:
	pass


func pad_tabs() -> Array:
	if on_leave.is_valid():
		return [["join", "Join"], ["leave", "Leave"]]
	return [["join", title_text]]


func pad_rows(tab: String) -> Array:
	var out := []
	if tab == "leave":
		for i in Game.party.size():
			var m: Dictionary = Game.party[i]
			var gm := String(DB.GUILDS.get(m.get("guild", ""), {}).get("name", ""))
			out.append({"text": String(m["name"]), "nm": String(m["name"]), "idx": i,
				"sub": "%s %d" % [gm, int(m.get("level", 1))]})
		return out
	if names_fn.is_valid():
		names = names_fn.call()
	for nm in names:
		var c: Dictionary = Game.roster.get(String(nm), {})
		if c.is_empty():
			continue
		var g := String(DB.GUILDS.get(c.get("guild", ""), {}).get("name", String(c.get("guild", "")).capitalize()))
		var sub := "%s %d" % [g, int(c.get("level", 1))]
		if not bool(c.get("alive", true)):
			sub = Lang.t("Død")
		out.append({"text": String(nm), "nm": String(nm), "sub": sub, "dim": not bool(c.get("alive", true))})
	return out


func pad_detail(tab: String, r: Dictionary) -> Variant:
	if tab == "leave":
		if r.is_empty():
			return ""
		if Game.party.size() <= 1:
			return "[b]%s[/b]\n\n%s" % [r["nm"], Lang.t("Brug Afslut for at forlade spillet med den sidste karakter.")]
		return "[b]%s[/b]\n\n%s" % [r["nm"], Lang.t("A: forlader gruppen og bliver i byen. Kan komme med igen under Tilslut.")]
	if r.is_empty():
		return Lang.t(empty_text)
	var c: Dictionary = Game.roster.get(String(r["nm"]), {})
	if c.is_empty():
		return ""
	var race := String(c.get("race", ""))
	var b := "[b]%s[/b]\n" % String(r["nm"])
	b += "%s, %s\n" % [Lang.t(String(DB.RACES.get(race, {}).get("name", race.capitalize()))),
		String(c.get("align", "")).capitalize()]
	b += "%s\n" % String(r.get("sub", ""))
	b += "%s\n\n" % Game.where_text(c)
	if action_text == "":
		return b
	if String(c.get("pw", "")) != "":
		b += Lang.t("Har adgangskode: tastaturet spørger, når du trykker A.")
	else:
		b += Lang.t("Uden adgangskode.")
	return b


func pad_detail_pic(_tab: String, r: Dictionary) -> Texture2D:
	if r.is_empty():
		return null
	var c: Dictionary = Game.roster.get(String(r["nm"]), {})
	if c.is_empty():
		return null
	return MordorPics.portrait(MordorPics.portrait_of(c))


func pad_actions(tab: String, r: Dictionary) -> Array:
	if tab == "leave":
		if r.is_empty() or Game.party.size() <= 1:
			return []
		return [["A", "Leave", _leave.bind(int(r["idx"]))]]
	if r.is_empty() or action_text == "":
		return []
	return [["A", action_text, _ask.bind(String(r["nm"]))]]


func pad_back() -> bool:
	close()
	return true


func pad_back_text() -> String:
	return "Close"


func pad_message() -> String:
	return _msg


func _ask(nm: String) -> void:
	var c: Dictionary = Game.roster.get(nm, {})
	if String(c.get("pw", "")) == "":
		_do(nm, "")
		return
	PadKeyboard.open(self, Lang.t("Adgangskode for %s") % nm, "", true, 16, func(pw: String): _do(nm, pw))


func _do(nm: String, pw: String) -> void:
	var res = on_join.call(nm, pw)
	# Load Character changes the screen right away: then there is nothing to close.
	if not is_instance_valid(self) or is_queued_for_deletion() or not is_inside_tree():
		return
	# If the character joined (or was loaded: ""), the list closes; otherwise the message
	# (for example wrong password) stays here.
	if on_leave.is_valid():   # the Party menu stays
		_msg = String(res) if res != null else ""
		refresh()
		return
	if Game.in_party(nm) or res == null or String(res) == "":
		close()
		return
	_msg = String(res) if res != null else ""
	refresh()


func _leave(i: int) -> void:
	_msg = String(on_leave.call(i))
	refresh()


func close() -> void:
	if on_close.is_valid():
		on_close.call()
	if standalone:
		queue_free()
