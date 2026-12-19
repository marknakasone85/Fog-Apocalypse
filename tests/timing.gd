extends Node
## How long each part of the world takes to build.
func _ready() -> void:
	var W := load("res://scripts/game/world.gd") as GDScript
	var w: Node3D = W.new()
	add_child(w)
	w.rng.seed = 7
	var t := Time.get_ticks_msec()
	var lap := func(n: String) -> void:
		print("TIME %s %d ms" % [n, Time.get_ticks_msec() - t])
		t = Time.get_ticks_msec()
	var mark := [t]
	var go := func(n: String, f: Callable) -> void:
		mark[0] = Time.get_ticks_msec()
		f.call()
		print("TIME %-12s %d ms" % [n, Time.get_ticks_msec() - mark[0]])
	go.call("environment", w._environment)
	go.call("ground", w._ground)
	w.bunker = (load("res://scripts/game/bunker.gd") as GDScript).new()
	w.add_child(w.bunker)
	go.call("bunker", w.bunker.build)
	for p: Dictionary in w.GD.PLACES:
		go.call(p["id"], w._place.bind(p))
	go.call("cars", w._cars)
	go.call("poles", w._poles)
	go.call("trees", w._trees)
	go.call("grass", w._grass)
	go.call("bake start", w._bake)
	var m := load("res://scripts/game/monster_model.gd") as GDScript
	for k: String in ["stalker", "crawler", "brute"]:
		go.call(k, func() -> void: m.build(k).free())
	go.call("person", func() -> void: (load("res://scripts/game/people.gd") as GDScript).build("assault", 0, "woodland").free())
	while not w.nav_ready:
		await get_tree().process_frame
	print("TIME bake done %d ms after start" % (Time.get_ticks_msec() - mark[0]))
	Settings.quit_game()
