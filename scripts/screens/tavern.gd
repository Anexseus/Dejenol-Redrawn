extends BaseScreen
## The tavern (from Mordor II 0.98b): News!, Bounties and Additional Information.

var news_list: ItemList
var bounty_list: ItemList
var info: RichTextLabel
var shown: Array = []


func _ready() -> void:
	build("The Tavern", "News from the city and bounties for those brave enough.", "tavern")
	Tavern.refresh()
	Sound.play("HELLO")
	var cols := UI.hbox(14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(cols)

	var left := UI.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	left.add_child(UI.label("News!", 20, UI.GOLD))
	news_list = ItemList.new()
	news_list.custom_minimum_size = Vector2(420, 170)
	news_list.focus_mode = Control.FOCUS_NONE
	news_list.item_selected.connect(_show_news)
	left.add_child(news_list)
	left.add_child(UI.label("", 18, UI.BAD))
	bounty_list = ItemList.new()
	bounty_list.custom_minimum_size = Vector2(420, 170)
	bounty_list.focus_mode = Control.FOCUS_NONE
	bounty_list.item_selected.connect(_show_bounty)
	left.add_child(bounty_list)
	var row := UI.hbox(8)
	left.add_child(row)
	row.add_child(UI.access(UI.button("Turn in Bounty", _turn_in, 180), "t"))
	row.add_child(UI.access(UI.button("Delete Bounty", _delete, 180), "d"))

	var right := UI.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UI.label("Additional Information", 20, UI.GOLD))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color.WHITE
	bg.border_color = UI.SHADOW
	bg.set_border_width_all(2)
	bg.set_content_margin_all(8)
	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.custom_minimum_size = Vector2(380, 380)
	info.add_theme_stylebox_override("normal", UI.skinned_or("field", bg))
	info.add_theme_font_size_override("normal_font_size", 16)
	info.add_theme_color_override("default_color", Color(0.05, 0.05, 0.05))
	right.add_child(info)
	_fill()


func _fill() -> void:
	var t := Tavern.data()
	news_list.clear()
	for n in t["news"]:
		news_list.add_item("%s %s" % [Tavern.when(int(n["day"])), n["text"]])
	if news_list.item_count == 0:
		news_list.add_item("(Today) All is quiet in the city.")
	var b: Array = t["bounties"]
	shown = b.duplicate()
	bounty_list.clear()
	for x in shown:
		bounty_list.add_item(Tavern.short_text(x))
	# The heading above the bounties: "Bounties (N Entries)".
	var head: Label = bounty_list.get_parent().get_child(bounty_list.get_index() - 1)
	head.text = "Bounties (%d %s)" % [shown.size(), "Entry" if shown.size() == 1 else "Entries"]
	if not shown.is_empty():
		bounty_list.select(0)
		_show_bounty(0)
	elif news_list.item_count > 0:
		news_list.select(0)
		_show_news(0)


func _show_news(i: int) -> void:
	var n: Array = Tavern.data()["news"]
	if i < n.size():
		info.text = "%s %s" % [Tavern.when(int(n[i]["day"])), n[i]["text"]]
	else:
		info.text = String(news_list.get_item_text(i))
	bounty_list.deselect_all()


func _show_bounty(i: int) -> void:
	if i < shown.size():
		info.text = Tavern.long_text(shown[i])
	news_list.deselect_all()


func _selected() -> Dictionary:
	var sel := bounty_list.get_selected_items()
	if sel.is_empty() or int(sel[0]) >= shown.size():
		return {}
	return shown[int(sel[0])]


func _turn_in() -> void:
	var b := _selected()
	if b.is_empty():
		say("Select a bounty first.", false)
		return
	var msg := Tavern.turn_in(b)
	say(msg, not Tavern.data()["bounties"].has(b) )
	update_gold()
	_fill()


func _delete() -> void:
	var b := _selected()
	if b.is_empty():
		return
	Tavern.delete(b)
	say("The bounty has been torn from the board.")
	_fill()


# --- Controller (PadBuilding) -----------------------------------------------------------

func pad_tabs() -> Array:
	return [["bounties", "Bounties"], ["news", "News!"]]


func pad_rows(tab: String) -> Array:
	var t := Tavern.data()
	var out := []
	if tab == "news":
		for n in t["news"]:
			out.append({"text": "%s %s" % [Tavern.when(int(n["day"])), n["text"]], "n": n})
		if out.is_empty():
			out.append({"text": "(Today) All is quiet in the city."})
	else:
		for b in t["bounties"]:
			out.append({"text": Tavern.short_text(b), "b": b})
	return out


func pad_detail(tab: String, r: Dictionary) -> String:
	if r.is_empty():
		return ""
	if tab == "news" or not r.has("b"):
		return String(r["text"])
	return Tavern.long_text(r["b"])


func pad_actions(tab: String, r: Dictionary) -> Array:
	if tab != "bounties" or r.is_empty():
		return []
	var b: Dictionary = r["b"]
	return [["A", "Turn in Bounty", func():
		var msg := Tavern.turn_in(b)
		say(msg, not Tavern.data()["bounties"].has(b))
		update_gold()
		_fill()], ["R3", "Delete Bounty", func():
		Tavern.delete(b)
		say("The bounty has been torn from the board.")
		_fill()]]


func pad_message() -> String:
	return msg_label.text
