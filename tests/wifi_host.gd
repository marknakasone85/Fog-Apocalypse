extends "res://tests/base.gd"
## Bad Wi-Fi, the host's side: a night with monsters about, and how big the messages are.

func run() -> void:
	game.st["hour"] = 21.0
	game.st["day"] = 5
	await until(func() -> bool: return game._ready_peers.size() == 1, 30.0)
	for i in 9:
		await wait(5.0)
		var moves: int = 4 * (game.people_nodes.size() * 10 + game.foes.size() * 9 + game.cars.size() * 7)
		print("HOST t=%d people=%d friends=%d monsters=%d | state message %d bytes, movement message %d bytes" % [(i + 1) * 5, game.people_nodes.size(), game._ready_peers.size(),
			game.foes.size(), var_to_bytes(game.st).size() + var_to_bytes(game.vit).size(), moves])
