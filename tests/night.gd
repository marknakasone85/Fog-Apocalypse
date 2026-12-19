extends "res://tests/base.gd"
## Night: they hunt, they go for the door, and morning sends them home.

func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	v["has"] = true
	v["on"] = true
	clear_foes()
	put(Vector3(1.0, 0.05, 1.0))
	st["hour"] = 19.98
	var calm: Node3D = game.spawn_foe("stalker", Vector3(0, 0, 40))
	calm.role = 0
	await wait(3.0)
	check("at nightfall a calm one turns hostile", game.is_night() and calm.mode == Monster.HUNT, calm.mode)
	st["hour"] = 21.0
	var hit: float = await until(func() -> bool: return st["door_hp"] < GD.DOOR_HP, 30.0)
	check("it comes for the bunker and bashes the door", hit > 0.0, "%.1f s" % hit)
	var hp: float = v["hp"]
	await wait(4.0)
	check("behind a shut door you're safe", v["hp"] >= hp and not inside_foe(), v["hp"])
	await wait(10.0)
	check("more of them come in the night", game.foes.size() >= 2, game.foes.size())
	st["door_hp"] = 1.0
	var down: float = await until(func() -> bool: return st["broken"], 25.0)
	check("they can break the door down", down >= 0.0)
	var dead: float = await until(func() -> bool: return v["dead"], 40.0)
	check("and then they get in and kill you", dead >= 0.0, "%.1f s" % dead)
	st["over"] = false
	fresh()
	v["pack"]["medikit"] = 1             # (so the game isn't over while we wait for morning)
	v["hp"] = 0.0
	v["dead"] = true
	st["hour"] = 5.97
	var day: int = st["day"]
	await wait(4.0)
	check("morning comes", st["day"] == day + 1 and not game.is_night(), st["hour"])
	check("if you were down, you're back up in the bunker", not v["dead"] and game.me.inside() and game.me.global_position.y > 3.0, game.me.global_position)
	var hunting := 0
	for uid: int in game.foes:
		if game.foes[uid].mode == Monster.HUNT:
			hunting += 1
	check("the monsters calm down", hunting == 0, hunting)
	check("the game saved itself", Profile.has_save() and Profile.read_save()["st"]["day"] == day + 1)


func inside_foe() -> bool:
	for uid: int in game.foes:
		if game.foes[uid].inside():
			return true
	return false
