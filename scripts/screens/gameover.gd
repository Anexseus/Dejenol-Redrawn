extends Control
## Død som i originalen: der er intet gemt spil at gå tilbage til. Ligene ligger
## i dybet. Man kan vente på redning, få en anden karakter til at hente dem,
## eller betale morguen for at sende redningsfolk ud.

var names: Array = []
var info: Label
var wait_btn: Button


func setup(args: Dictionary) -> void:
	names = args.get("names", [])


func _ready() -> void:
	add_child(UI.desktop())
	var win := UI.window("You are Dead")
	win.anchor_left = 0.5
	win.anchor_right = 0.5
	win.anchor_top = 0.25
	win.offset_left = -280
	win.offset_right = 280
	add_child(win)
	var box := UI.vbox(12)
	UI.window_body(win).add_child(box)
	var who := ", ".join(names) if not names.is_empty() else Lang.t("Gruppen")
	box.add_child(UI.label(Lang.t("%s er død.") % who, 24, UI.BAD))
	for nm in names:
		if Game.roster.has(nm):
			box.add_child(UI.label("%s: %s" % [nm, Game.death_text(Game.roster[nm])], 16))
	box.add_child(UI.wrap_label(
		Lang.t("You are Dead. Du kan genoplives af morguen eller af en anden karakter, vente på ")
		+ Lang.t("redning, eller spille en anden karakter. En anden karakter kan finde liget i dybet ")
		+ Lang.t("(tryk Y for at samle op) og bære det til morguen." if UI.pad_ui
			else "(tryk P for at samle op) og bære det til morguen."), 16))
	info = UI.wrap_label("", 16, UI.GOOD)
	box.add_child(info)
	var row := UI.hbox(8)
	box.add_child(row)
	wait_btn = UI.button("Wait for Rescue", _wait)
	wait_btn.disabled = names.is_empty()
	row.add_child(wait_btn)
	row.add_child(UI.button(Lang.t("Til hovedmenuen"), func(): Game.goto("title", {})))


func _wait() -> void:
	var lines := []
	for nm in names:
		if Game.roster.has(nm) and not Game.roster[nm]["alive"]:
			var days := Game.wait_for_rescue(String(nm))
			lines.append(Lang.t("%s blev fundet efter %d dag(e) og bragt til morguen. %s") % [nm, days,
				Game.roster[nm].get("last_age_msg", "")])
	info.text = "\n".join(lines) + Lang.t("\nIndlæs karakteren fra hovedmenuen og besøg morguen.")
	wait_btn.disabled = true
