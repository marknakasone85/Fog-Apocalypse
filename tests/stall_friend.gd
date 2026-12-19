extends "res://tests/base.gd"
## The Wi-Fi goes dead for some seconds (tests/badwifi.py) and comes back: the screen says so, nobody is thrown out,
## and the connection log has it. Real seconds.

func run() -> void:
	var said := false
	var longest := 0.0
	var t0 := Time.get_ticks_msec()
	var back := -1
	var first := -1          # how many of the host's updates (15 a second) came in the first 5 seconds
	var n0: int = Net._heard[1][1] if Net._heard.has(1) else 0
	while Time.get_ticks_msec() - t0 < 40000 and Net.is_online():
		await get_tree().process_frame
		if first < 0 and Time.get_ticks_msec() - t0 >= 5000:
			first = int(Net._heard[1][1]) - n0
		var quiet: float = Net.silence()
		longest = maxf(longest, quiet)
		if game.hud._advice(game.my(), game.me)[0] == "NO WORD FROM THE HOST":
			said = true
		elif said and quiet < 0.5:
			if back < 0:
				back = Time.get_ticks_msec()
			elif Time.get_ticks_msec() - back > 2000:
				break
	# (ENet used to hold these back for seconds after a new friend's computer had been busy loading)
	check("the host's updates come from the first second", first >= 60, "%d of about 75 in the first 5 s" % first)
	check("the screen says there's no word from the host", said, "longest silence %.1f s" % longest)
	check("and stops saying it when the host is back", back >= 0 and game.hud._advice(game.my(), game.me)[0] != "NO WORD FROM THE HOST")
	check("still in the game, both of you", Net.is_online() and game.people_nodes.size() == 2, game.people_nodes.size())
	var miss := log_has(["Nothing from the host for 1.5 s...", "Heard from the host again after"])
	check("the connection log has the silence", miss == "", miss)
