extends Node
## Waits to land back in the menu after the host has gone.
func _ready() -> void:
	for i in 400:
		await get_tree().create_timer(0.1).timeout
		var s := get_tree().current_scene
		if s and s.name == "Menu" and s.get("_status") != null:
			await get_tree().create_timer(0.3).timeout
			print("%s back in the menu: \"%s\"" % ["ok    " if s._status.text != "" else "FAILED", s._status.text])
			Settings.quit_game()
			return
	print("FAILED never got back to the menu")
	Settings.quit_game()
