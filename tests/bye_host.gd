extends "res://tests/base.gd"
## The host goes back to the main menu with a friend in the game (Esc > Main menu).

func run() -> void:
	check("a friend joins", await until(func() -> bool: return game._ready_peers.size() == 1, 30.0) >= 0.0)
	await wait(4.0)
	var w := Node.new()          # (this test goes when the game does: the rest is done from outside it)
	w.set_script(load("res://tests/bye_leave.gd"))
	w.set("good", good)
	w.set("bad", bad)
	get_tree().root.add_child(w)
	await wait(30.0)
