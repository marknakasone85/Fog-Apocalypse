extends "res://tests/base.gd"
## Hard mode: the filters. And how long the Mother takes somebody who aims so-so. (run with --difficulty=hard)

const Cave := preload("res://scripts/game/cave.gd")
const Mother := preload("res://scripts/game/mother.gd")


func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	var pack: Dictionary = v["pack"]
	clear_foes()
	st["hour"] = 10.0
	v["has"] = true
	v["on"] = true
	if game.counts_filters():
		await filters(v, st, pack)
	await boss(v, st)


func filters(v: Dictionary, st: Dictionary, pack: Dictionary) -> void:
	check("Hard counts filters", game.counts_filters() and v["filter"] == GD.FILTER_LIFE)
	put(Vector3(1, 0.05, 1))
	await wait(2.0)
	check("inside, the filter isn't used up", v["filter"] == GD.FILTER_LIFE)
	put(Vector3(0, 0.05, 14))
	await wait(3.0)
	check("outside it is", v["filter"] < GD.FILTER_LIFE - 2.5 and v["hp"] > 99.0, v["filter"])
	pack["filter"] = 1
	v["filter"] = 0.5
	await wait(1.5)
	check("a spare goes in by itself", pack["filter"] == 0 and v["filter"] > 290.0)
	v["filter"] = 0.3
	await wait(3.0)
	check("with none left you can't breathe", v["filter"] == 0.0 and v["hp"] < 95.0, v["hp"])
	fresh()
	put(Vector3(2.2, 0.05, 2.6))
	game.do("masks")
	check("the bunker always has a fresh one, and a spare", v["filter"] == GD.FILTER_LIFE and pack["filter"] == 1)
	pack["filter"] = 0
	st["scrap"] = 10
	put(Vector3(3.2, 0.05, -1.5))
	game.do("make", "filter")
	check("and you can make them", pack["filter"] == 1)


func boss(v: Dictionary, st: Dictionary) -> void:
	# the Mother, shot by somebody who hits about half the time and runs from the rings
	st["intel"] = 12
	st["cave"] = true
	await wait(1.0)
	for uid: int in game.foes.keys():
		if game.foes[uid].kind != "mother":
			game.remove_foe(game.foes[uid])
	var ma: Mother = game._mother
	var t := 0.0
	var deaths := 0
	v["armor"] = 100.0
	put(Vector3(-104, 0.05, -108))
	while st["mother"] and t < 240.0:
		await wait(0.25)
		t += 0.25
		if not is_instance_valid(ma):
			break
		v["food"] = 80.0
		v["water"] = 80.0
		v["filter"] = 200.0
		if fmod(t, 8.0) < 6.2 and ma.mode != Mother.DYING:       # shooting, then reloading
			for i in 2:
				if randf() < 0.5:
					if ma.mode == Mother.OPEN:
						ma.hit_heart(27.0)
					else:
						ma.take_hit(27.0, 0.0, Vector3.ZERO, 1)
		if game._dangers.size() > 0 and randf() < 0.28:             # most rings are dodged
			put(Vector3(-104 + randf_range(-3, 3), 0.05, -108 + randf_range(-3, 3)))
		if v["dead"]:
			deaths += 1
			fresh()
			v["armor"] = 100.0
		for uid: int in game.foes.keys():
			if game.foes[uid].kind != "mother" and randf() < 0.05:
				game.foes[uid].take_hit(200.0, 0.0, Vector3.ZERO, 1)
	print("BOSS %s, one player: %d s, down %d times" % [Net.cfg["difficulty"], int(t), deaths])
	check("the Mother can be beaten alone", not st["mother"], "%d of %d left" % [maxf(ma.hp, 0.0) if is_instance_valid(ma) else 0, ma.max_hp if is_instance_valid(ma) else 0])
