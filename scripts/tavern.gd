class_name Tavern
extends RefCounted
## The tavern from Mordor II (0.98b): news and bounties. An addition to the first game
## that can be turned off under Game Options. The bounties use the first game's own monsters and items:
##  - "Kill X on lev N": kill the monster (anyone in the party), and collect the reward here.
##  - "Return with X on lev N": catch the monster as a companion and hand it in here.
## The state is in Game.tavern and saved with the world.

const MAX_BOUNTIES := 5
const MAX_NEWS := 14

const PATRONS := ["The city", "The city archmage", "A wealthy merchant", "The %s's Guild",
	"The captain of the city guard", "A travelling scholar"]


static func enabled() -> bool:
	Display.load_settings()
	return Display.tavern


static func data() -> Dictionary:
	var t: Dictionary = Game.tavern
	if not t.has("bounties"):
		t["bounties"] = []
	if not t.has("news"):
		t["news"] = []
	if not t.has("next_id"):
		t["next_id"] = 1
	if not t.has("last_day"):
		t["last_day"] = -99
	return t


## When you come in: new bounties if there is room and time has passed (at most one per day).
static func refresh() -> void:
	var t := data()
	var b: Array = t["bounties"]
	# Older bounties (from before they were raised) get the new price, also in the news.
	if int(t.get("gold_v", 1)) < 2:
		t["gold_v"] = 2
		for ob in b:
			if not ob.has("gold") or bool(ob.get("done", false)):
				continue
			var m := _monster_by_ref(int(ob["ref"]))
			if m.is_empty():
				continue
			var old := "offering %s gold" % Game.fmt(int(ob["gold"]))
			ob["gold"] = _bounty_gold(m, String(ob["kind"]), int(ob["level"]))
			var nw := "offering %s gold" % Game.fmt(int(ob["gold"]))
			var news: Array = t.get("news", [])
			for i in news.size():
				var e = news[i]
				if e is Dictionary and String(e.get("text", "")).contains(String(ob["name"])):
					e["text"] = String(e["text"]).replace(old, nw)
	# Bounty names follow the current language.
	for ob in b:
		var bm := _monster_by_ref(int(ob.get("ref", -1)))
		if not bm.is_empty():
			ob["name"] = String(bm["name"])
	var want := 2 if b.size() < 2 else (1 if b.size() < MAX_BOUNTIES and Game.day - int(t["last_day"]) >= 2 else 0)
	for i in want:
		var nb := _make_bounty()
		if nb.is_empty():
			break
		b.append(nb)
		t["last_day"] = Game.day
		add_news("A new bounty has been posted: %s." % short_text(nb))


static func _monster_by_ref(ref: int) -> Dictionary:
	for m in Game.monster_table():
		if int(m.get("ref", -1)) == ref:
			return m
	return {}


static func _deepest() -> int:
	var d := 1
	for c in Game.party:
		d = maxi(d, int(c.get("deepest", 1)))
	return d


static func _make_bounty() -> Dictionary:
	var deep := _deepest()
	var cands := []
	for m in Game.monster_table():
		var f := int(m.get("found", 1))
		if f < maxi(1, deep - 3) or f > deep + 2 or int(m.get("xp", 0)) <= 0:
			continue
		if String(m.get("name", "")) == "":
			continue
		cands.append(m)
	if cands.is_empty():
		return {}
	var used := {}
	for ob in data()["bounties"]:
		used[int(ob["ref"])] = true
	var m: Dictionary = {}
	for tries in 12:
		m = cands[Game.rng.randi_range(0, cands.size() - 1)]
		if not used.has(int(m.get("ref", -1))):
			break
	var kind := "kill"
	# Only monsters that can be charmed (property 3) can be brought back alive.
	if (int(m.get("pflags", 0)) & 8) == 0 and Game.rng.randf() < 0.35:
		kind = "return"
	var t := data()
	var b := {"id": int(t["next_id"]), "kind": kind, "ref": int(m.get("ref", 0)), "name": String(m["name"]),
		"level": int(m.get("found", 1)), "day": Game.day, "done": false, "by": ""}
	t["next_id"] = int(t["next_id"]) + 1
	var patron: String = PATRONS[Game.rng.randi_range(0, PATRONS.size() - 1)]
	if patron.contains("%s"):
		var gid: String = DB.GUILD_ORDER[Game.rng.randi_range(0, DB.GUILD_ORDER.size() - 1)]
		patron = patron % DB.GUILDS[gid]["name"]
	b["patron"] = patron
	var item := _reward_item(int(b["level"]) + (2 if kind == "return" else 0))
	if item != "" and Game.rng.randf() < 0.5:
		b["item"] = item
	else:
		b["gold"] = _bounty_gold(m, kind, int(b["level"]))
	return b


## The bounty must be noticeable: a share of what the items on that level are worth
## (about 6 % of the median price to kill, 15 % to bring it back alive),
## and at least ten times the gold a group of the monster usually carries.
static func _bounty_gold(m: Dictionary, kind: String, level: int) -> int:
	var share := 0.06 if kind == "kill" else 0.15
	var g := maxf(_band_price(level) * share, Game._group_gold(m, 3) * 10.0)
	g = maxf(g, float(m.get("xp", 10)) * 40.0)
	return _nice(maxi(100, int(g)))


static var _band_cache := {}


## The median price of items that belong around `level` (the same band as item bounties).
static func _band_price(level: int) -> float:
	if _band_cache.has(level):
		return float(_band_cache[level])
	var prices := []
	for id in DB.ITEMS:
		var it: Dictionary = DB.ITEMS[id]
		if it.get("variant", false) or not it.get("mordor", false):
			continue
		var l := int(it.get("level", 0))
		if l >= maxi(1, level - 1) and l <= level + 2 and int(it.get("price", 0)) > 0 and not Game.is_cursed(id):
			prices.append(int(it["price"]))
	prices.sort()
	var med := float(prices[prices.size() / 2]) if not prices.is_empty() else 1000.0
	_band_cache[level] = med
	return med


## An item from about that level, not cursed and not for one alignment only.
static func _reward_item(level: int) -> String:
	var pool := []
	for id in DB.ITEMS:
		var it: Dictionary = DB.ITEMS[id]
		if it.get("variant", false) or not it.get("mordor", false):
			continue
		var l := int(it.get("level", 0))
		if l < maxi(1, level - 1) or l > level + 2 or Game.is_cursed(id) or int(it.get("price", 0)) <= 0:
			continue
		pool.append(id)
	return "" if pool.is_empty() else String(pool[Game.rng.randi_range(0, pool.size() - 1)])


static func _nice(v: int) -> int:
	var mag := int(pow(10.0, floor(log(float(v)) / log(10.0)) - 1))
	return maxi(mag, (v / mag) * mag)


static func reward_text(b: Dictionary) -> String:
	if b.has("item") and DB.ITEMS.has(String(b["item"])):
		var nm := String(DB.ITEMS[b["item"]]["name"])
		return ("an " if "AEIOU".contains(nm.left(1)) else "a ") + nm
	return "%s gold" % Game.fmt(int(b.get("gold", 0)))


## The line in the list, as in Mordor II.
static func short_text(b: Dictionary) -> String:
	var verb := "Kill" if String(b["kind"]) == "kill" else "Return with"
	var s := "%s %s on lev %d, offering %s" % [verb, b["name"], int(b["level"]), reward_text(b)]
	if bool(b.get("done", false)):
		s += "  [DONE]"
	return s


## The longer text for "Additional Information".
static func long_text(b: Dictionary) -> String:
	var p := String(b.get("patron", "The city"))
	var r := reward_text(b)
	var s := ""
	if String(b["kind"]) == "kill":
		s = "%s has put a price on the head of the %s, which was last seen around level %d of the dungeon. Whoever slays it will be given %s." % [p, b["name"], int(b["level"]), r]
	else:
		s = "%s would like a live %s, preferably unharmed. They are said to roam around level %d. Bring one back as a companion and you will receive %s." % [p, b["name"], int(b["level"]), r]
	if bool(b.get("done", false)):
		s += "\n\nThe deed has been done by %s. Turn in the bounty to collect the reward." % b.get("by", "your party")
	elif String(b["kind"]) == "return":
		s += "\n\nBind the creature as a companion (for example with a Charm spell) and have it with you when you turn in the bounty."
	return s


## Called when a monster dies in combat.
static func on_kill(m: Dictionary, by: Dictionary) -> Array:
	var out := []
	if not enabled():
		return out
	for b in data()["bounties"]:
		if String(b["kind"]) == "kill" and not bool(b["done"]) and int(b["ref"]) == int(m.get("ref", -1)):
			b["done"] = true
			b["by"] = String(by.get("name", "your party"))
			out.append("Bounty fulfilled: the %s is dead! Return to the Tavern for your reward." % b["name"])
	return out


## Hand in the bounty: the reward goes to the active character. Returns a message.
static func turn_in(b: Dictionary) -> String:
	var c := Game.active_char()
	if not c.has("name"):
		return ""
	var item_reward: bool = b.has("item") and DB.ITEMS.has(String(b["item"]))
	if String(b["kind"]) == "kill":
		if not bool(b["done"]):
			return "The %s still lives. Come back when the deed is done." % b["name"]
		# If the reward is an item, there must be room for it (before, the bag got overfilled).
		if item_reward and Game.pack_full(c):
			return "%s has no free slot for the reward. Make room and come back." % c["name"]
	else:
		# A living companion: a fallen one being carried to the Morgue (hp 0) does not count.
		var owner: Dictionary = {}
		var at := -1
		for p in Game.party:
			var comps: Array = p.get("companions", [])
			for i in comps.size():
				var comp: Dictionary = comps[i]
				if int(comp.get("ref", -1)) == int(b["ref"]) and int(comp.get("hp", 1)) > 0:
					owner = p
					at = i
					break
			if at >= 0:
				break
		if at < 0:
			return "You must bring a live %s with you to claim this bounty." % b["name"]
		# Only when there is room for the reward is the companion handed over.
		if item_reward and Game.pack_full(c):
			return "%s has no free slot for the reward. Make room and come back." % c["name"]
		(owner["companions"] as Array).remove_at(at)
	var got := ""
	if item_reward:
		var id := String(b["item"])
		# Charges and identification are written BEFORE the item is put in the bag (otherwise it got a
		# default record, and the reward could show as unidentified).
		Game.add_charges(c, id, Game.full_charges(id), 3)
		c["bag"].append(id)
		Game.learn_item(id, 3)
		Game.lib_file_item(c, id, 3)
		got = DB.ITEMS[id]["name"]
	else:
		c["gold"] = int(c["gold"]) + int(b.get("gold", 0))
		got = "%s gold" % Game.fmt(int(b.get("gold", 0)))
	Sound.play("MAKELEV")
	data()["bounties"].erase(b)
	add_news("%s claimed the bounty on the %s and was rewarded with %s." % [c["name"], b["name"], got])
	Game.save_game()
	return "%s receives %s!" % [c["name"], got]


static func delete(b: Dictionary) -> void:
	data()["bounties"].erase(b)
	Game.save_game()


static func add_news(text: String) -> void:
	var n: Array = data()["news"]
	n.push_front({"day": Game.day, "text": text})
	while n.size() > MAX_NEWS:
		n.pop_back()


static func when(day: int) -> String:
	var d := Game.day - day
	if d <= 0:
		return "(Today)"
	if d == 1:
		return "(Yesterday)"
	return "(%d days ago)" % d
