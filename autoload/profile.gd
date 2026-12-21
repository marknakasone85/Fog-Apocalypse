extends Node
## This computer's player: name and best run. Saved in user://profile.json.
## (Test runs with --profile=X use profile_X.json, so they never touch the real one.)

var path := "user://profile.json"
var data := {}


func _ready() -> void:
	if Settings.has_arg("profile"):
		path = "user://profile_%s.json" % Settings.arg("profile").validate_filename()
	# "rejoin": the game this computer was last in (Net.rejoin); "host_code": the join code this computer last gave out; "ask_code": this host asks friends for one
	data = {"name": "Survivor", "best_nights": 0, "last_ip": "", "id": "", "rejoin": {}, "host_code": {}, "ask_code": false}
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text()) if f else null
		if typeof(d) == TYPE_DICTIONARY:
			for k: String in data:
				if typeof(d.get(k)) == typeof(data[k]):
					data[k] = d[k]
				elif typeof(data[k]) == TYPE_INT and typeof(d.get(k)) == TYPE_FLOAT:
					data[k] = int(d[k])          # JSON brings every number back as a float
	if str(data["id"]).length() < 8:          # who this computer's player is, so a host can give them their things back
		data["id"] = "%08x%08x" % [randi(), randi()]
		save()
	if Settings.has_arg("name"):
		data["name"] = Settings.arg("name").substr(0, 16)


func save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func player_id() -> String:
	return str(data["id"])


func player_name() -> String:
	var n := str(data["name"]).strip_edges().substr(0, 16)
	return n if n != "" else "Survivor"


func nights(n: int) -> bool:
	if n > int(data["best_nights"]):
		data["best_nights"] = n
		save()
		return true
	return false


# ---------------------------------------------------------------- the saved game (the host's, written every morning)
func save_path() -> String:
	return path.replace("profile", "bunker").replace(".json", ".save")


func has_save() -> bool:
	return FileAccess.file_exists(save_path())


func write_save(d: Dictionary) -> void:
	var tmp := save_path() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f:
		f.store_var(d)
		f.close()
		DirAccess.rename_absolute(tmp, save_path())      # written whole, then swapped in


func read_save() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(save_path(), FileAccess.READ)
	if f == null or f.get_length() < 8:
		return {}
	var d: Variant = f.get_var()
	return d if typeof(d) == TYPE_DICTIONARY else {}


func clear_save() -> void:
	if has_save():
		DirAccess.remove_absolute(save_path())
