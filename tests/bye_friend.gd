extends "res://tests/base.gd"
## The friend of a host who leaves: told at once, and why (not after 20 seconds of nothing).

func run() -> void:
	var w := Node.new()
	w.set_script(load("res://tests/bye_after.gd"))
	get_tree().root.add_child(w)
	await wait(40.0)
