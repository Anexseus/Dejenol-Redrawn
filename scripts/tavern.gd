class_name Tavern
extends RefCounted
## Tavernaen fra Mordor II (0.98b): nyheder og dusører (bounties). En tilføjelse til 1'eren,
## som kan slås fra under Game Options. Dusørerne bruger 1'erens egne monstre og genstande:
##  - "Kill X on lev N": dræb monstret (hvem som helst i gruppen), og hent belønningen her.
##  - "Return with X on lev N": fang monstret som ledsager og aflever det her.
## Tilstanden ligger i Game.tavern og gemmes med verdenen.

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


## Når man kommer ind: nye dusører, hvis der er plads og tid er gået (højst én pr. dag).
static func refresh() -> void:
	var t := data()
	var b: Array = t["bounties"]
	# Ældre dusører (fra før de blev hævet) får den nye pris – også i nyhederne.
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
	# Kun monstre, der kan charmes (egenskab 3), kan bringes levende tilbage.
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


## Dusøren skal kunne mærkes: en andel af, hvad tingene på det niveau er værd
## (ca. 6 % af medianprisen for at dræbe, 15 % for at bringe det levende tilbage),
## og mindst ti gange det guld, en gruppe af monstret plejer at have på sig.
static func _bounty_gold(m: Dictionary, kind: String, level: int) -> int:
	var share := 0.06 if kind == "kill" else 0.15
	var g := maxf(_band_price(level) * share, Game._group_gold(m, 3) * 10.0)
	g = maxf(g, float(m.get("xp", 10)) * 40.0)
	return _nice(maxi(100, int(g)))


static var _band_cache := {}


## Medianprisen på ting, der hører til omkring `level` (samme bånd som genstandsdusører).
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


## En genstand fra omtrent det niveau, ikke forbandet og ikke kun til ét alignment.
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


## Linjen i listen, som i Mordor II.
static func short_text(b: Dictionary) -> String:
	var verb := "Kill" if String(b["kind"]) == "kill" else "Return with"
	var s := "%s %s on lev %d, offering %s" % [verb, b["name"], int(b["level"]), reward_text(b)]
	if bool(b.get("done", false)):
		s += "  [DONE]"
	return s


## Den længere tekst til "Additional Information".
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


## Kaldes, når et monster dør i kamp.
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


## Aflevér dusøren: belønningen går til den aktive karakter. Returnerer en besked.
static func turn_in(b: Dictionary) -> String:
	var c := Game.active_char()
	if not c.has("name"):
		return ""
	var item_reward: bool = b.has("item") and DB.ITEMS.has(String(b["item"]))
	if String(b["kind"]) == "kill":
		if not bool(b["done"]):
			return "The %s still lives. Come back when the deed is done." % b["name"]
		# Er belønningen en ting, skal der være plads til den (før blev tasken overfyldt).
		if item_reward and Game.pack_full(c):
			return "%s has no free slot for the reward. Make room and come back." % c["name"]
	else:
		# En levende ledsager: en falden, der bæres med til Morguen (hp 0), tæller ikke.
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
		# Først når der er plads til belønningen, gives ledsageren fra sig.
		if item_reward and Game.pack_full(c):
			return "%s has no free slot for the reward. Make room and come back." % c["name"]
		(owner["companions"] as Array).remove_at(at)
	var got := ""
	if item_reward:
		var id := String(b["item"])
		# Ladninger og identifikation skrives FØR tingen lægges i tasken (ellers fik den en
		# standardpost, og belønningen kunne stå som uidentificeret).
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
