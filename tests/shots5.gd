extends "res://tests/shots.gd"
## Pictures of version 0.5: dead monsters, the Plasma Rifle, the lines at the door.

func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	clear_foes()
	v["has"] = true
	v["on"] = true
	st["plasma"] = true
	st["flamer"] = true
	if want("wall"):
		at(Vector3(-2.3, 0.05, 1.3), Vector3(-5, 1.4, 1.5), 10.0)
		await snap("wall", 1.2)
	game.me.take_gun("rifle")
	if want("bodies"):
		at(Vector3(3.0, 0.05, 27.5), Vector3(3.0, 0.3, 21.0), 12.0)
		var list: Array = [["stalker", Vector3(-0.5, 0, 22.0), 175.0], ["stalker", Vector3(2.6, 0, 21.4), 600.0], ["crawler", Vector3(5.2, 0, 23.2), 80.0], ["brute", Vector3(7.5, 0, 19.5), 2000.0]]
		for e: Array in list:
			var f := foe(e[0], e[1], Monster.HUNT)
			await wait(0.1)
			f.take_hit(e[2], 0.0, game.me.global_position, 1)
		await snap("bodies", 3.0)
		at(Vector3(1.4, 0.05, 23.6), Vector3(2.4, 0.2, 21.6), 12.0)
		await snap("bodies2", 0.5)
	if want("plasma"):
		game.me.take_gun("plasma")
		at(Vector3(12.0, 0.05, 30.0), Vector3(12.0, 1.3, 22.0), 19.2)
		var m := foe("stalker", Vector3(12.0, 0, 23.0), Monster.HUNT)
		m.hp = 50.0
		await wait(0.9)
		Input.action_press("fire")
		await wait(0.06)
		Input.action_release("fire")
		await snap("plasma", 0.45)
		clear_foes()
	if want("door"):
		game.me.guns[0] = ""
		game.me._make_gun()
		at(Vector3(4.5, 0.05, 15.0), Vector3(0, 0.4, 6.0), 12.0)
		await snap("door", 1.0)
