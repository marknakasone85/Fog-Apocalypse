extends "res://tests/shots.gd"
## Pictures of the gore, the cave, the Mother, the lab and the ending.
const Cave := preload("res://scripts/game/cave.gd")


func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	clear_foes()
	v["has"] = true
	v["on"] = true
	v["pack"]["medikit"] = 1
	st["hour"] = 12.0
	game.me.take_gun("rifle")
	if want("guts"):
		at(Vector3(3.2, 0.05, 23.4), Vector3(3.0, 0.2, 20.6), 12.0)
		for e: Array in [[Vector3(2.0, 0, 20.4), 1], [Vector3(4.4, 0, 20.2), 2]]:
			var r := foe("raider", e[0], 0)
			r.take_hit(400.0, 0.0, e[0] + Vector3(0, 0, -2), 0, e[1])
		game.me.blood = 0.8
		await snap("guts", 2.6)
		clear_foes()
	if want("corpse"):
		at(Vector3(27 - 5.2, 0.05, 35 - 3.6), Vector3(27 - 3.2, 0.1, 35 - 1.4), 12.0)
		await snap("corpse", 1.2)
	if want("torn"):
		at(Vector3(6, 0.05, 14), Vector3(0, 1, 5), 12.0)
		game.hurt_person(game.me, 900.0, Vector3(6, 0, 12), "a Brute", 2)
		await snap("torn", 2.6)
		game.do("selfrevive")
		fresh()
	st["intel"] = 9
	if want("mouth"):
		at(Vector3(-64, 0.05, -64.5), Vector3(-75, 2.4, -75), 12.0)
		await snap("mouth", 1.4)
	st["cave"] = true
	await get_tree().create_timer(0.5).timeout
	if want("nest"):
		at(Vector3(-82.2, 0.05, -97.5), Vector3(-79.5, 0.8, -104), 12.0)
		game.me.light_on = true
		await snap("nest", 1.0)
	if want("mother"):
		at(Vector3(-105.5, 0.05, -106.5), Vector3(-115.5, 2.6, -115.5), 12.0)
		await get_tree().create_timer(1.0).timeout
		game._mother.scream_t = 99.0
		game._mother.slam_t = 0.1
		await snap("mother", 0.8)
		game._mother.scream_t = 0.0
		fresh()
		await snap("heart", 1.5)
		fresh()
	st["mother"] = false
	st["log"] = true
	for uid: int in game.foes.keys():
		game.remove_foe(game.foes[uid])
	game._mother = null
	if want("lab"):
		at(Vector3(-117.2, 0.05, -90.2), Vector3(-121.8, 1.5, -85.4), 12.0)
		fresh()
		v["on"] = true
		game.hud.story(game.Story.LAST_LOG.slice(5))
		await snap("lab", 2.4)
		game.hud.telling = []
	if want("intel"):
		at(Vector3(3.4, 0.05, 1.8), Vector3(4.0, 1.7, 4), 12.0)
		await snap("board", 0.8)
		game.hud.open_intel()
		await snap("intel", 0.4)
		game.hud.close_panel()
	if want("end"):
		game.win()
		await get_tree().create_timer(6.0).timeout
		for n: String in ["end1", "end2", "end3"]:
			await snap(n, 1.0 if n == "end1" else (5.5 if n == "end2" else 11.0))
		await snap("end4", 5.0)
