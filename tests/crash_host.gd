extends Node
## The host presses "Try again" (a click comes before the network is read) while a busy friend is sending.
## In 0.4.0 the friend's messages then ran on the old game, out of the tree: an error here, a crash in the built app.
var game: Node

func _ready() -> void:
	if Settings.has_arg("did"):
		await get_tree().create_timer(6.0).timeout
		var ok: bool = game.people_nodes.size() == 2 and game._ready_peers.size() == 1
		print("%s the new game has both players in it" % ("ok    " if ok else "FAILED"))
		print("RESULT crash_host: %d ok, %d FAILED" % [int(ok), int(not ok)])
		await get_tree().create_timer(2.0).timeout
		Settings.quit_game()
		return
	while game._ready_peers.size() < 1:
		await get_tree().physics_frame
	await get_tree().create_timer(2.0).timeout
	Settings.args["did"] = "1"
	await get_tree().physics_frame
	Net.restart({"difficulty": "normal", "seed": 11, "load": false})
