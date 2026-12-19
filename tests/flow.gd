extends Node
## Clicks through the menus: new game, pause, leave, continue, host, game over, try again.

func _ready() -> void:
	Profile.clear_save()
	var me := Node.new()
	me.set_script(load("res://tests/flow_steps.gd"))
	get_tree().root.add_child.call_deferred(me)
	get_tree().change_scene_to_file.call_deferred("res://scenes/menu.tscn")
