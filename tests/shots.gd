extends "res://tests/base.gd"
## Takes pictures of the game: tests/shots.sh <folder> [names]

func snap(n: String, settle := 0.7, keep := false) -> void:
	await get_tree().create_timer(settle).timeout
	if not keep:          # (messages are left out of pictures unless the picture is about them)
		game.hud._msgs.clear()
		game.hud._note[2] = 0.0
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/%s.jpg" % n, 0.88)
	print("SHOT %s fps=%d draws=%d tris=%dk" % [n, Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func at(p: Vector3, look: Vector3, hour: float) -> void:
	put(p)
	look_at(look)
	game.st["hour"] = hour


func foe(kind: String, p: Vector3, mode: int) -> Node3D:
	var f: Node3D = game.spawn_foe(kind, p)
	f.mode = mode
	f.set("rest", 99.0)
	f.set("angry_t", 99.0)
	var d: Vector3 = game.me.global_position - p
	f.yaw = atan2(-d.x, -d.z)
	return f


func want(n: String) -> bool:
	var w := Settings.arg("only")
	return w == "" or n in w.split(",")


func run() -> void:
	var v: Dictionary = game.my()
	var st: Dictionary = game.st
	clear_foes()
	game.process_mode = Node.PROCESS_MODE_INHERIT
	st["food"] = 26
	st["water"] = 18
	st["scrap"] = 15
	if want("inside"):
		at(Vector3(2.6, 0.05, 2.0), Vector3(-3.6, 1.3, 0.2), 9.0)
		await snap("inside", 1.5)
	if want("bench"):
		at(Vector3(0.6, 0.05, 0.6), Vector3(4.4, 1.2, -2.2), 9.0)
		await snap("bench")
	if want("door"):
		at(Vector3(0.4, 0.05, -1.6), Vector3(0.2, 1.4, 4.2), 9.0)
		await snap("door")
	if want("upstairs"):
		at(Vector3(-2.6, 3.25, 2.4), Vector3(4.2, 4.0, -1.6), 9.0)
		await snap("upstairs")
	v["has"] = true
	game.me.take_gun("rifle")
	if want("out"):
		at(Vector3(5.0, 0.05, 15.0), Vector3(0, 2.6, 0), 12.0)
		await snap("out", 1.2)
	v["on"] = true
	if want("mask"):
		at(Vector3(-6, 0.05, 22.0), Vector3(-20, 1.8, 34), 12.0)
		foe("stalker", Vector3(-13.5, 0, 25.5), Monster.CALM)
		await snap("mask", 1.6)
		clear_foes()
	if want("house"):
		at(Vector3(-18.2, 0.05, 32.4), Vector3(-23.5, 1.0, 37.5), 12.0)
		await snap("house", 1.2)
	if want("dusk"):
		at(Vector3(10, 0.05, 22.0), Vector3(40, 2.0, 24), 19.4)
		for i in 2:
			foe("raider", Vector3(22 + i * 3, 0, 22.5 - i * 2), 0)
		await snap("dusk", 1.4)
		clear_foes()
	if want("attack"):
		at(Vector3(3, 0.05, 14.0), Vector3(6, 1.4, 20), 21.5)
		game.me.light_on = true
		var m := foe("stalker", Vector3(5.4, 0, 18.6), Monster.HUNT)
		foe("crawler", Vector3(3.0, 0, 19.0), Monster.HUNT)
		foe("brute", Vector3(9.0, 0, 21.5), Monster.HUNT)
		await snap("attack", 0.45)
		fresh()
		m.run_away(Vector3.ZERO, 1.0)
		clear_foes()
		game.me.light_on = false
	v["on"] = false
	st["door_open"] = false
	for e: Array in [["window", 0], ["nightvision", 1], ["thermal", 2]]:
		if want(e[0]):
			fresh()
			at(Vector3(-3.0, 0.05, 3.3), Vector3(-2.0, 1.2, 16), 22.5)
			game.me.vision = e[1]
			foe("stalker", Vector3(-3.6, 0, 11.0), Monster.STUN).stun_t = 99.0
			foe("crawler", Vector3(-0.6, 0, 12.0), Monster.STUN).stun_t = 99.0
			foe("brute", Vector3(0.6, 0, 21.0), Monster.STUN).stun_t = 99.0
			foe("stalker", Vector3(-8.0, 0, 26.0), Monster.STUN).stun_t = 99.0
			await snap(e[0], 1.2)
			clear_foes()
	game.me.vision = 0
	if want("raider"):
		v["on"] = true
		at(Vector3(0, 0.05, 22.0), Vector3(4, 1.3, 22), 12.0)
		var r := foe("raider", Vector3(3.6, 0, 21.4), 0)
		r.target = null
		game.st["door_open"] = true
		await snap("raider", 0.3)
		clear_foes()
	if want("fire"):
		v["on"] = true
		at(Vector3(3, 0.05, 14.0), Vector3(5, 1.4, 20), 21.0)
		game.me.light_on = true
		foe("stalker", Vector3(5.0, 0, 21.0), Monster.STUN).stun_t = 99.0
		Input.action_press("fire")
		await snap("fire", 0.9)
		Input.action_release("fire")
		game.me.light_on = false
		clear_foes()
	if want("traps"):
		v["on"] = true
		at(Vector3(4.5, 0.05, 11.5), Vector3(0.5, 0.7, 7.6), 17.0)
		for e: Array in [["lure", Vector3(2.6, 0, 8.6)], ["turret", Vector3(0.9, 0, 8.4)], ["shock", Vector3(1.2, 0, 9.9)]]:
			game.add_trap(e[0], e[1], 0.0)
		await snap("traps", 1.0)
		for id: int in game.traps:
			game.traps[id]["on"] = 0.0
	v["on"] = false
	if want("benchmenu"):
		at(Vector3(3.2, 0.05, -1.5), Vector3(4.9, 1.2, -1.5), 12.0)
		game.hud.open_bench()
		await snap("benchmenu")
		game.hud.close_panel()
	if want("odd"):          # the three newer monsters: by day, in the torch, on thermal, spitting
		clear_foes()
		game.my()["has"] = true
		game.my()["on"] = true
		game.st["met"] = {"shade": true, "howler": true, "spitter": true}
		at(Vector3(20, 0.05, 60), Vector3(20, 1.3, 68), 13.0)
		var sh: Node3D = foe("shade", Vector3(17.6, 0, 66.5), 0)
		var ho: Node3D = foe("howler", Vector3(20, 0, 67), 0)
		var sp: Node3D = foe("spitter", Vector3(22.8, 0, 66.3), 0)
		for f: Node3D in [sh, ho, sp]:
			f.rest = 99.0
			f.yaw = PI
		await snap("oddday", 1.0)
		ho.mode = 2
		ho.angry_t = 99.0
		ho.howl_t = 0.0
		await snap("oddhowl", 1.3)
		clear_foes()
		at(Vector3(20, 0.05, 60), Vector3(20, 1.0, 72), 13.0)
		sp = foe("spitter", Vector3(20, 0, 73), 2)
		sp.angry_t = 99.0
		sp.spit_t = 0.0
		await snap("oddspit", 1.05)
		clear_foes()
		# night: a pale one caught in the torch, and a stalker beside it
		at(Vector3(20, 0.05, 60), Vector3(20, 1.5, 68), 23.5)
		game.me.light_on = true
		game.me.battery = 100.0
		sh = foe("shade", Vector3(19.2, 0, 72), 2)
		await snap("oddtorch", 1.6)
		var was: int = game.st["vision"]
		game.st["vision"] = GD.VISION.size() - 1
		var st2: Node3D = foe("stalker", Vector3(23.5, 0, 74), 6)          # (melting: it stands still for the picture)
		st2.melt = -30.0
		game.me.vision = 2
		await snap("oddthermal", 0.8)
		game.me.vision = 1
		await snap("oddnight", 0.8)
		game.me.vision = 0
		game.st["vision"] = was
		game.me.light_on = false
		clear_foes()
		fresh()
	if want("level"):          # the level bar, a kill and a new level
		clear_foes()
		game.my()["has"] = true
		game.my()["on"] = true
		game.my()["xp"] = 280
		at(Vector3(20, 0.05, 22), Vector3(27, 1.4, 35), 13.0)
		var beast: Node3D = game.spawn_foe("stalker", Vector3(25, 0, 31))
		beast.rest = 99.0
		await wait(0.4)
		beast.take_hit(900.0, 0.0, Vector3(20, 1, 22), game.multiplayer.get_unique_id())
		await snap("level", 0.5, true)
		game.my()["xp"] = 0
		clear_foes()
	if want("goal"):          # the yellow marker: ahead of you, and behind you
		clear_foes()
		game.my()["has"] = true
		game.my()["on"] = true
		at(Vector3(20, 0.05, 22), Vector3(27, 1.4, 35), 13.0)
		await snap("goal", 0.6)
		game.hud.map_on = true
		await snap("goalmap", 0.3)
		game.hud.map_on = false
		at(Vector3(20, 0.05, 22), Vector3(-10, 1.4, 5), 19.0)
		await snap("goalhome", 0.6)
		at(Vector3(0.6, 0.05, 1.0), Vector3(3, 1.2, 4), 9.0)
		game.my()["pack"]["intel"] = 1
		await snap("goalin", 0.6)
		game.my()["pack"]["intel"] = 0
	if want("scan"):          # the map on the screen and its scanner: by day in the street, by night at the door
		clear_foes()
		at(Vector3(20, 0.05, 22), Vector3(27, 1.4, 35), 13.0)
		game.st["seen"]["shop"] = true
		foe("stalker", Vector3(34, 0, 16), Monster.CALM)
		foe("crawler", Vector3(8, 0, 34), Monster.CALM)
		foe("stalker", Vector3(38, 0, 44), Monster.HUNT)
		await snap("scan", 0.5)
		game.hud.map_on = true
		await snap("scanmap", 0.3)
		game.hud.map_on = false
		clear_foes()
		at(Vector3(0.6, 0.05, 4.0), Vector3(0.6, 1.4, 9), 23.0)
		for e: Array in [["stalker", Vector3(-6, 0, 16)], ["stalker", Vector3(7, 0, 20)], ["brute", Vector3(1, 0, 30)], ["crawler", Vector3(-14, 0, 6)]]:
			foe(e[0], e[1], Monster.HUNT)
		await snap("scannight", 0.5)
		clear_foes()
	if want("keys"):
		at(Vector3(3.2, 0.05, -1.5), Vector3(4.9, 1.2, -1.5), 12.0)
		Settings.show_help = false
		await snap("keyshint", 0.4)
		Settings.show_help = true
		game.hud.open_pause()
		await snap("pause", 0.4)
		game.hud.open_keys()
		await snap("keys", 0.4)
		game.hud.close_panel()
	if want("fogin"):
		at(Vector3(0.4, 0.05, -1.6), Vector3(0.2, 1.4, 4.2), 12.0)
		st["door_open"] = true
		st["door_t"] = 16.0
		st["fog"] = 0.7
		await snap("fogin", 1.6)
