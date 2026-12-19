extends Node
## Times how long after the host's last word this computer is back in the menu, and what it's told.
func _ready() -> void:
	var last := Time.get_ticks_msec()
	for i in 4000:
		await get_tree().process_frame
		if Net.in_game and Net.silence() < 0.2:
			last = Time.get_ticks_msec()
		var s := get_tree().current_scene
		if s and s.name == "Menu" and s.get("_status") != null and s._status != null:
			var took := (Time.get_ticks_msec() - last) / 1000.0
			await get_tree().create_timer(0.3).timeout
			var ok: bool = s._status.text == "The host closed the game." and took < 3.0
			print("%s told at once that the host closed the game: \"%s\" after %.1f s" % ["ok    " if ok else "FAILED", s._status.text, took])
			print("RESULT bye_friend: %d ok, %d FAILED" % [1 if ok else 0, 0 if ok else 1])
			Settings.quit_game()
			return
