extends "res://tests/shots.gd"
## Pictures of version 0.9: killed by a monster. tests/shots.sh <folder> "" shots7

const HERE := Vector3(6.0, 0.05, 14.0)


func kill(kind: String, off: Vector3, more: Array = []) -> void:
	clear_foes()
	var v: Dictionary = game.my()
	if v["dead"]:
		game._raise(1)
	await wait(0.4)
	v["pack"]["medikit"] = 1
	at(HERE, HERE + off, 12.0)
	var f := foe(kind, HERE + off, Monster.HUNT)
	for e: Array in more:
		foe(e[0], HERE + e[1], Monster.HUNT)
	await wait(0.1)
	game.hurt_person(game.me, 999.0, f.global_position, "a " + str(GD.MONSTERS[kind]["name"]), 2, f.uid)


func run() -> void:
	game.me.take_gun("rifle")
	if want("stalker"):
		await kill("stalker", Vector3(0, 0, 1.7))
		await snap("d1_eyes", 1.9)
		await snap("d2_stab", 0.45)
		await snap("d3_out", 0.4)
		await snap("d4_rip", 0.5)
		await snap("d5_card", 1.3)
		await snap("d6_down", 1.6)
	if want("crawler"):
		await kill("crawler", Vector3(0, 0, 1.2), [["crawler", Vector3(2.5, 0, 1.5)], ["crawler", Vector3(-2.5, 0, 1.8)], ["howler", Vector3(1.0, 0, 4.0)]])
		await snap("c1_eyes", 1.3)
		await snap("c2_out", 1.2)
		await snap("c3_rip", 1.1)
		await snap("c4_down", 2.9)
	if want("brute"):
		await kill("brute", Vector3(0, 0, 2.2))
		await snap("b1_eyes", 0.95)
		await snap("b2_up", 0.9)
		await snap("b3_fists", 0.9)
		await snap("b4_card", 1.9)
	if want("pale"):
		await kill("shade", Vector3(0, 0, 1.7))
		game.st["hour"] = 23.0
		await snap("p1_eyes", 1.9)
		await snap("p2_out", 1.0)
