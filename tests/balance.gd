extends "res://tests/base.gd"
## How long does the bunker hold if nobody lifts a finger? One whole night, hiding upstairs. (--day=N)

func run() -> void:
	var st: Dictionary = game.st
	var v: Dictionary = game.my()
	st["hour"] = 19.9
	put(Vector3(-2.0, 3.3, 1.5))
	var broke := -1.0
	var most := 0
	var t := 0.0
	while t < 225.0 and (game.is_night() or t < 10.0):
		await wait(0.5)
		t += 0.5
		v["food"] = 80.0
		v["water"] = 80.0
		most = maxi(most, game.foes.size())
		if broke < 0.0 and st["broken"]:
			broke = t
			break
	print("BALANCE night %d %s: door %s, %d%% left, up to %d monsters" % [st["day"], Net.cfg["difficulty"], "broke after %d s" % int(broke) if broke >= 0.0 else "held all night", st["door_hp"], most])
