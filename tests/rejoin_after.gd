extends Node
## Drops out of the game, then joins again from the menu.
func _ready() -> void:
	Net.leave()
	for i in 200:
		await get_tree().create_timer(0.1).timeout
		var s := get_tree().current_scene
		if s and s.name == "Menu":
			break
	await get_tree().create_timer(1.0).timeout
	Net.join_game("127.0.0.1")
	queue_free()
