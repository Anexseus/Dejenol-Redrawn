extends SceneTree
## Giftgas og sygdomssporer: høj modstand skal beskytte (rettet originalfejl).
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _rate(G, res: int, idx: int) -> float:
	var v := {"race": "", "ail": {"res%d" % idx: res}}
	var hits := 0
	for i in 4000:
		if G.trap_ailment_hits(v, idx):
			hits += 1
	return hits / 4000.0
func _run() -> void:
	var G = root.get_node("Game")
	G.rng.seed = 12345
	for idx in [4, 5]:
		var name := "sygdom" if idx == 4 else "gift"
		_ok(_rate(G, 0, idx) == 1.0, "%s: 0 %% modstand rammes altid" % name)
		var r50 := _rate(G, 50, idx)
		_ok(r50 > 0.45 and r50 < 0.55, "%s: 50 %% modstand rammes ca. halvdelen (%.3f)" % [name, r50])
		var r90 := _rate(G, 90, idx)
		_ok(r90 > 0.07 and r90 < 0.13, "%s: 90 %% modstand rammes ca. hver tiende (%.3f)" % [name, r90])
		_ok(_rate(G, 100, idx) == 0.0, "%s: 100 %% modstand rammes aldrig" % name)
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)
