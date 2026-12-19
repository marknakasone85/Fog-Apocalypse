extends Node
## Drops out of the game, then gets back in with the menu's "Join ... again" button (one click).
func _ready() -> void:
	Net.leave()
	var menu: Node = null
	for i in 200:
		await get_tree().create_timer(0.1).timeout
		var s := get_tree().current_scene
		if s and s.name == "Menu" and s.get("page") != null:
			menu = s
			break
	await get_tree().create_timer(1.0).timeout
	var b: Button = null
	for c: Node in (menu.find_children("*", "Button", true, false) if menu else []):
		if (c as Button).text.begins_with("Join ") and (c as Button).text.ends_with(" again"):
			b = c
	print("%s the menu offers Join again: %s" % ["ok    " if b else "FAILED", b.text if b else "no such button"])
	if b:
		b.pressed.emit()
	queue_free()
