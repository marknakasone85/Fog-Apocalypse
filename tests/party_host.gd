extends "res://tests/base.gd"
## Four players: the host's side. The fourth joins late, in the middle of the night. Then the host quits.

func run() -> void:
	clear_foes()
	var st: Dictionary = game.st
	st["hour"] = 12.0
	check("three friends are in", await until(func() -> bool: return game._ready_peers.size() == 3, 45.0) >= 0.0, game._ready_peers.size())
	var masks: int = st["masks"]
	for id: int in game.vit:
		masks += 1 if game.vit[id]["has"] else 0
	check("a gas mask for each of the four", masks == 4, masks)
	var names := {}
	for id: int in Net.players:
		names[Net.player_name(id)] = true
	check("four different names on screen", names.size() == 4, names.keys())
	check("four people, four healths, four names", game.people_nodes.size() == 4 and game.vit.size() == 4 and Net.players.size() == 4)
	var spots := {}
	for id: int in game.people_nodes:
		spots[game.people_nodes[id].global_position.snapped(Vector3.ONE * 0.4)] = true
	check("nobody starts inside anybody else", spots.size() == 4, spots.keys())
	st["hour"] = 21.0
	for i in 14:
		game.spawn_foe(["stalker", "crawler"][i % 2], Vector3(-20 + i * 3, 0, 40))
	await wait(6.0)
	var still: int = game.people_nodes.size()
	check("a night with 14 monsters and nobody drops out", still == 4 and game._ready_peers.size() == 3, still)
	st["food"] = 7
	await wait(8.0)
	print("HOST QUITS")


