extends SceneTree
## The fixes from the review of 0.3.12, tested without the original data (runs in CI): the bank's
## amount field, Danish texts inside other texts, the Danish plural of the monster classes, and
## undo in Exchange Items.

var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func _ok(cond: bool, what: String) -> void:
	print(("OK   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _run() -> void:
	var G = root.get_node("Game")
	var LangS = load("res://scripts/lang.gd")
	var was_lang: String = LangS.lang()

	# --- The bank reads the amount the way the game itself writes it (10.000) ---
	var bank = load("res://scripts/screens/bank.gd").new()
	bank.amount = LineEdit.new()
	for pair in [["10.000", 10000], ["10,000", 10000], ["10 000", 10000], ["5000", 5000], [" 250 ", 250],
			["", -1], ["0", -1], ["-50", -1], ["1e3", -1], ["abc", -1], ["12x", -1]]:
		bank.amount.text = String(pair[0])
		_ok(bank._value() == int(pair[1]), "bank: '%s' is %d (%d)" % [pair[0], pair[1], bank._value()])
	bank.amount.free()
	bank.free()

	# --- Danish: a part deep inside another text is not left in English afterwards ---
	LangS.language = "da"
	var D = load("res://scripts/da_translation.gd").new()
	var news: String = D.lookup("(Today) A new bounty has been posted: Kill Pinyl on lev 2, offering 79.000 gold.")
	_ok(not news.contains("gold"), "the news line has no English 'gold' (%s)" % news)
	var line: String = D.lookup("Kill Pinyl on lev 2, offering 79.000 gold")
	_ok(line.contains("79.000 guld"), "the bounty line says guld (%s)" % line)
	var item_line: String = D.lookup("Kill Pinyl on lev 2, offering an Egestav")
	_ok(not item_line.contains(" an "), "no English article before a Danish item name (%s)" % item_line)

	# --- Danish plural of the monster classes (an unidentified group is shown as its class) ---
	_ok(G.monster_plural("Humanoid") == "Humanoider", "3 Humanoider (%s)" % G.monster_plural("Humanoid"))
	_ok(G.monster_plural("Dyr") == "Dyr", "3 Dyr (%s)" % G.monster_plural("Dyr"))
	_ok(G.monster_plural("Udød") == "Udøde", "3 Udøde (%s)" % G.monster_plural("Udød"))
	LangS.language = "en"
	_ok(G.monster_plural("Humanoid") == "Humanoids", "English: 3 Humanoids (%s)" % G.monster_plural("Humanoid"))
	LangS.language = was_lang

	# --- Exchange Items: Cancel gives both back what they had ---
	var title = load("res://scripts/screens/title.gd").new()
	var was_roster: Dictionary = G.roster
	var a := {"name": "A", "gold": 100, "bag": ["x", "y"]}
	var b := {"name": "B", "gold": 5, "bag": []}
	G.roster = {"A": a, "B": b}
	title.ex_undo = {"A": a.duplicate(true), "B": b.duplicate(true)}
	a["gold"] = 40
	b["gold"] = 65
	(b["bag"] as Array).append((a["bag"] as Array).pop_back())
	title._ex_restore()
	_ok(int(a["gold"]) == 100 and int(b["gold"]) == 5, "exchange undone: the gold is back (%d, %d)" % [a["gold"], b["gold"]])
	_ok(a["bag"] == ["x", "y"] and (b["bag"] as Array).is_empty(), "exchange undone: the items are back")
	_ok(G.roster["A"] == a and is_same(G.roster["A"], a), "exchange undone: it is still the same character")
	_ok(title.ex_undo.is_empty(), "nothing left to undo afterwards")
	G.roster = was_roster
	title.free()

	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)
