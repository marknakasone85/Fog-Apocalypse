extends "res://tests/shots.gd"
## Pictures of the vehicles, the new places and the map.
const V := preload("res://scripts/data/vehicles.gd")


func the(kind: String) -> int:
	for id: int in game.st["cars"]:
		if game.st["cars"][id]["kind"] == kind:
			return id
	return 0


func park(kind: String, p: Vector3, yaw: float, ups: Array, pid := 0) -> int:
	var id := the(kind)
	var i: Dictionary = game.st["cars"][id]
	i["run"] = true
	i["hp"] = V.stat(kind, ups)["hp"]
	i["fuel"] = 72.0
	i["ups"] = ups
	i["ammo"] = 200
	i["pos"] = p
	i["seats"].fill(0)
	i["seen"] = true
	if pid != 0:
		i["seats"][0] = pid
	var c: Node3D = game.cars[id]
	c.global_position = p
	c.yaw = yaw
	c.speed = 0.0
	return id


func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	clear_foes()
	v["has"] = true
	v["on"] = true
	st["scrap"] = 70
	game.me.take_gun("rifle")
	if want("lineup"):
		park("golf", Vector3(-5.2, 0.05, 12.5), 2.5, ["ram", "mount"])
		park("atv", Vector3(-1.6, 0.05, 12.3), 2.6, ["ram", "mount", "lights"])
		park("car", Vector3(2.6, 0.05, 12.0), 2.7, ["ram", "plates", "mount", "lights", "tank"])
		park("humvee", Vector3(7.4, 0.05, 12.0), 2.8, ["ram", "plates", "lights"])
		park("truck", Vector3(13.6, 0.05, 12.0), 2.9, ["ram", "nade", "lights", "engine"])
		at(Vector3(3.4, 0.05, 22.6), Vector3(3.6, 1.0, 12), 13.0)
		game.hud.visible = false
		game.hud.post.visible = false
		game.me.guns[0] = ""
		game.me._make_gun()
		game.me.cam.fov = 75.0
		st["hour"] = 13.0
		v["hp"] = 100.0
		await snap("lineup", 1.8)
		game.hud.visible = true
		game.hud.post.visible = true
		game.me.take_gun("rifle")
	if want("plain"):
		park("golf", Vector3(-3.4, 0.05, 13.5), 2.4, [])
		park("atv", Vector3(-0.4, 0.05, 13.5), 2.4, [])
		park("car", Vector3(3.4, 0.05, 13.2), 2.4, [])
		park("humvee", Vector3(8.0, 0.05, 13.0), 2.4, [])
		park("truck", Vector3(60, 0.05, 130), 2.9, [])
		at(Vector3(2.4, 0.05, 22.0), Vector3(2.2, 0.6, 13), 13.0)
		game.hud.visible = false
		await snap("plain", 1.6)
		game.hud.visible = true
	if want("drive"):
		for k: String in ["golf", "atv", "humvee", "truck"]:
			park(k, Vector3(60 + 6 * V.ORDER.find(k), 0.05, 130), 0.0, [])
		var id := park("car", Vector3(-88, 0.05, 19), PI * 0.5, ["ram", "lights", "mount"], 1)
		st["cars"][id]["lights"] = true
		st["hour"] = 19.6
		await get_tree().create_timer(0.3).timeout
		Input.action_press("forward")
		for q in [Vector3(-124, 0, 18.4), Vector3(-131, 0, 21.0), Vector3(-138, 0, 17.6)]:
			foe("stalker", q, Monster.HUNT)
		await snap("drive", 2.4)
		Input.action_release("forward")
		clear_foes()
		game.me.chase = false
		await snap("driver", 0.8)
		game.me.chase = true
		st["cars"][id]["seats"].fill(0)
	if want("gunner"):
		var id := park("humvee", Vector3(30, 0.05, 19), -PI * 0.5, ["ram", "lights"])
		st["cars"][id]["seats"][1] = 1
		st["cars"][id]["lights"] = true
		st["hour"] = 21.5
		await get_tree().create_timer(0.4).timeout
		game.me.yaw = -PI * 0.5
		game.me.pitch = -0.06
		for q in [Vector3(44, 0, 21), Vector3(47, 0, 17), Vector3(52, 0, 20)]:
			foe("stalker", q, Monster.STUN).stun_t = 99.0
		Input.action_press("fire")
		await snap("gunner", 0.8)
		Input.action_release("fire")
		clear_foes()
		st["cars"][id]["seats"].fill(0)
	if want("map"):
		for q: String in ["oldhouse", "shop", "garage", "farm", "gas", "clinic", "golf", "checkpoint"]:
			st["seen"][q] = true
		st["intel"] = 7
		at(Vector3(-40, 0.05, 25), Vector3(-60, 1, 25), 13.0)
		game.hud.map_on = true
		await snap("map", 0.8)
		game.hud.map_on = false
	if want("bench4"):
		park("car", Vector3(0, 0.05, 14), 0.0, ["ram"])
		at(Vector3(3.2, 0.05, -1.5), Vector3(4.9, 1.2, -1.5), 12.0)
		game.hud.open_bench("Vehicles")
		await snap("bench4", 0.5)
		game.hud.close_panel()
	if want("places"):
		for e: Array in [["church", Vector3(-70, 0.05, 168), Vector3(-58, 5, 186)], ["station", Vector3(48, 0.05, -183), Vector3(62, 2, -203)], ["checkpoint", Vector3(152, 0.05, -58), Vector3(168, 2, -70)], ["junkyard", Vector3(189, 0.05, 88), Vector3(204, 1.5, 100)]]:
			at(e[1], e[2], 13.0)
			await snap("p_" + e[0], 1.0)
