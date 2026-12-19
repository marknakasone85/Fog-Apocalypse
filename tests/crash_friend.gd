extends "res://tests/base.gd"
## A friend who's busy: moving, driving and shooting every frame.

func _process(_d: float) -> void:
	if game.me and Net.is_online():
		game._c_move.rpc_id(1, game.me.to_net())
		game._c_do.rpc_id(1, "mask", null)


func run() -> void:
	await wait(16.0)
