extends Node
## Compiles every script in the project, and says which ones don't. godot --headless --path . res://tests/boot.tscn
func _ready() -> void:
	var bad := 0
	for d: String in ["autoload", "scripts/audio", "scripts/battle", "scripts/data", "scripts/game", "scripts/menu"]:
		for f: String in DirAccess.get_files_at("res://" + d):
			if f.ends_with(".gd"):
				var s: GDScript = load("res://%s/%s" % [d, f])
				if s == null or not s.can_instantiate():
					print("BAD ", d, "/", f)
					bad += 1
	print("COMPILE bad=", bad)
	Settings.quit_game()
