class_name ItemDrag
## Træk og slip af ting: fra en karakters taske til en anden karakters navn i Party Information
## (giv) eller til butikken (sælg). Selve trækket starter i Sheets (Objects & Spells).


static func payload(c: Dictionary, k: int) -> Dictionary:
	return {"mordor_item": true, "char": String(c.get("name", "")), "k": k, "id": String(c["bag"][k])}


## En ting, karakteren har på (fx en forbandet ting til Uncurse).
static func slot_payload(c: Dictionary, slot: String) -> Dictionary:
	return {"mordor_item": true, "char": String(c.get("name", "")), "k": -1, "slot": slot, "id": String(c.get(slot, ""))}


static func is_worn(data: Variant) -> bool:
	return is_item(data) and String((data as Dictionary).get("slot", "")) != ""


static func is_item(data: Variant) -> bool:
	return data is Dictionary and bool((data as Dictionary).get("mordor_item", false))


## Karakteren og pladsen bag et træk, eller {} hvis tasken har ændret sig imens.
static func source(data: Dictionary) -> Dictionary:
	var nm := String(data.get("char", ""))
	for c in Game.party:
		if String(c["name"]) == nm:
			if is_worn(data):
				return c if String(c.get(String(data["slot"]), "")) == String(data.get("id", "")) else {}
			var k := int(data.get("k", -1))
			var bag: Array = c["bag"]
			if k >= 0 and k < bag.size() and String(bag[k]) == String(data.get("id", "")):
				return c
	return {}


## Gør `target` (en knap med en karakters navn) til et sted, man kan slippe en ting.
## `allowed` kan sige nej (fx under kamp) og returnere en besked.
static func make_give_target(target: Control, to: Dictionary, say: Callable, done: Callable, allowed: Callable = Callable()) -> void:
	target.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool:
			return is_item(data) and not is_worn(data) and String(data["char"]) != String(to["name"]),
		func(_at: Vector2, data: Variant) -> void:
			say.call(give(data, to, allowed))
			done.call())


## Gør `target` (navneknappen i Party Information for gruppens karakter nr. `i`) til både
## et sted, man kan slippe en ting (giv), og noget, man kan trække op eller ned for at
## ændre gruppens rækkefølge. `allowed` kan sige nej til begge (fx under kamp).
static func make_party_name(target: Control, i: int, say: Callable, done: Callable, allowed: Callable = Callable()) -> void:
	var to: Dictionary = Game.party[i]
	target.set_drag_forwarding(
		func(_at: Vector2) -> Variant:
			if i >= Game.party.size() or Game.party.size() < 2:
				return null
			var pv := Label.new()
			pv.text = String(to["name"])
			pv.add_theme_color_override("font_color", UI.GOOD)
			target.set_drag_preview(pv)
			return {"mordor_member": true, "char": String(to["name"])},
		func(_at: Vector2, data: Variant) -> bool:
			if is_member(data):
				return String(data["char"]) != String(to["name"])
			return is_item(data) and not is_worn(data) and String(data["char"]) != String(to["name"]),
		func(_at: Vector2, data: Variant) -> void:
			if is_member(data):
				var why := String(allowed.call()) if allowed.is_valid() else ""
				if why != "":
					say.call(why.replace("trade items", "change the party order"))
				else:
					Game.move_member(String(data["char"]), String(to["name"]))
			else:
				say.call(give(data, to, allowed))
			done.call())


static func is_member(data: Variant) -> bool:
	return data is Dictionary and bool((data as Dictionary).get("mordor_member", false))


## Giv tingen fra trækket til `to`. Returnerer beskeden til spilleren.
static func give(data: Dictionary, to: Dictionary, allowed: Callable = Callable()) -> String:
	if allowed.is_valid():
		var why := String(allowed.call())
		if why != "":
			return why
	if is_worn(data):
		return "Unequip the item before giving it away."
	var from := source(data)
	if from.is_empty():
		return "That item is no longer there."
	if Game.pack_full(to):
		return '"%s" has no free slots!' % to["name"]
	var id := String(data["id"])
	var label := Game.label_for_level(id, Game.id_level_at(from, int(data["k"])))
	Game.move_item(from, "bag", int(data["k"]), to, "bag")
	Game.save_game()
	return "%s gives %s to %s." % [from["name"], label, to["name"]]
