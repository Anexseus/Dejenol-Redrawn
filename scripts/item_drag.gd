class_name ItemDrag
## Drag and drop of items: from a character's bag to another character's name in Party Information
## (give) or to the store (sell). The drag itself starts in Sheets (Objects & Spells).


static func payload(c: Dictionary, k: int) -> Dictionary:
	return {"mordor_item": true, "char": String(c.get("name", "")), "k": k, "id": String(c["bag"][k])}


## An item the character is wearing (for example a cursed item for Uncurse).
static func slot_payload(c: Dictionary, slot: String) -> Dictionary:
	return {"mordor_item": true, "char": String(c.get("name", "")), "k": -1, "slot": slot, "id": String(c.get(slot, ""))}


static func is_worn(data: Variant) -> bool:
	return is_item(data) and String((data as Dictionary).get("slot", "")) != ""


static func is_item(data: Variant) -> bool:
	return data is Dictionary and bool((data as Dictionary).get("mordor_item", false))


## The character and the slot behind a drag, or {} if the bag has changed in the meantime.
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


## Make `target` (a button with a character's name) a place where an item can be dropped.
## `allowed` can say no (for example during combat) and return a message.
static func make_give_target(target: Control, to: Dictionary, say: Callable, done: Callable, allowed: Callable = Callable()) -> void:
	target.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool:
			return is_item(data) and not is_worn(data) and String(data["char"]) != String(to["name"]),
		func(_at: Vector2, data: Variant) -> void:
			say.call(give(data, to, allowed))
			done.call())


## Make `target` (the name button in Party Information for the party's character no. `i`) both
## a place where an item can be dropped (give), and something that can be dragged up or down to
## change the party order. `allowed` can say no to both (for example during combat).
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


## Give the item from the drag to `to`. Returns the message to the player.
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
