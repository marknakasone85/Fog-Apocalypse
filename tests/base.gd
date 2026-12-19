extends Node
## Plays the real game by script and checks the rules. Run one with tests/run.sh <name>.

const GD := preload("res://scripts/data/game_data.gd")
const Monster := preload("res://scripts/game/monster.gd")
const Raider := preload("res://scripts/game/raider.gd")
const Bunker := preload("res://scripts/game/bunker.gd")

var game: Node
var good := 0
var bad := 0


func _ready() -> void:
	while game.host and not game.world.nav_ready:
		await get_tree().physics_frame
	await wait(0.5)
	await run()
	print("RESULT %s: %d ok, %d FAILED" % [Settings.arg("test"), good, bad])
	Settings.quit_game()


func run() -> void:
	pass


func check(what: String, ok: bool, more: Variant = "") -> void:
	if ok:
		good += 1
	else:
		bad += 1
	print("%s %s %s" % ["ok    " if ok else "FAILED", what, str(more)])


func wait(sec: float) -> void:
	for i in int(sec * 60.0):
		await get_tree().physics_frame


## Wait until f() is true, at most `sec` seconds. Returns how long it took (-1 = never).
func until(f: Callable, sec: float) -> float:
	for i in int(sec * 60.0):
		if f.call():
			return i / 60.0
		await get_tree().physics_frame
	return -1.0


func clear_foes() -> void:
	for uid: int in game.foes.keys():
		game.remove_foe(game.foes[uid])


func put(at: Vector3) -> void:
	game.me.global_position = at
	game.me.velocity = Vector3.ZERO


func look_at(at: Vector3) -> void:
	var d: Vector3 = at - (game.me.global_position + Vector3(0, 1.62, 0))
	game.me.yaw = atan2(-d.x, -d.z)
	game.me.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func fresh() -> void:
	var v: Dictionary = game.my()
	v["hp"] = 100.0
	v["armor"] = 0.0
	v["food"] = 80.0
	v["water"] = 80.0
	v["dead"] = false
