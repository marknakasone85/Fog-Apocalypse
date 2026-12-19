extends Node
## Leaves the game as the host, then checks the connection log says so.
var good := 0
var bad := 0

func _ready() -> void:
	Net.leave()
	await get_tree().create_timer(1.0).timeout
	var t := FileAccess.get_file_as_string(Net.log_path())
	var ok := t.substr(maxi(0, t.rfind("---- Fog Apocalypse"))).contains("Closed my bunker (friends in it: 1).")
	print("%s the host's log says so" % ("ok    " if ok else "FAILED"))
	print("RESULT bye_host: %d ok, %d FAILED" % [good + (1 if ok else 0), bad + (0 if ok else 1)])
	Settings.quit_game()
