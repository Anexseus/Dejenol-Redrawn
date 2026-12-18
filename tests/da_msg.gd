extends SceneTree
func _initialize() -> void:
	Lang.set_language("da")
	for t in ["[color=#b00000]Ann has fallen into a pit for 3 hits.[/color]", "(Today) A new bounty has been posted: Kill Cave Bear on lev 2, offering a Potion of Leadership.", "Crashland (Level 64)", "Black Bear  (Lvl 2)", "1  Hands", "Bronze Dagger", "You have a total of 1.500 Gold.\nYou need 34 more experience for level 2.", "Ann – Gold: 1.500   Bank: 0", "Att/Def 34/34   [1.0]"]:
		print("DA| ", Lang.msg(t))
	Lang.set_language("en")
	quit()
