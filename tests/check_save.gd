extends SceneTree
## Save round trip. Run:
##   godot --headless --path . --script res://tests/check_save.gd
## Uses test_ ids only and deletes them again.

const ID := "test_round"

var _fails := 0

func _init() -> void:
	var save = load("res://save.gd").new()

	save.delete(ID)
	_check(save.load_save(ID).is_empty(), "a missing save loads as {}")

	var id: String = save.new_save("Test Round", "times")
	_check(id == ID, "new_save slugs the name into the id: '%s'" % id)
	_check(FileAccess.file_exists("user://saves/%s.json" % id), "json file written")

	var data: Dictionary = save.load_save(id)
	_check(data.get("name") == "Test Round", "name round trips")
	_check(data.get("preset") == "times", "preset round trips")
	_check(int(data.get("version", 0)) == 2, "version is 2")
	_check((data.get("ops", []) as Array).size() > 0, "ops filled from the preset")
	_check((data.get("glyphs", []) as Array).size() == 1, "one starting glyph")
	_check((data.get("camera", {}) as Dictionary).has("zoom"), "camera saved")

	var first_updated := int(data.get("updated", 0))
	data["name"] = "Written again"
	save.write(id, data)
	_check(FileAccess.file_exists("user://saves/%s.json.bak" % id), "old file kept as .bak")
	_check(save.load_save(id).get("name") == "Written again", "write round trips")
	_check(int(save.load_save(id).get("updated", 0)) >= first_updated, "updated moves forward")

	save.rename(id, "Test Renamed")
	_check(save.load_save(id).get("name") == "Test Renamed", "rename sticks")

	var entry: Dictionary = {}
	for e in save.list():
		if e.get("id") == id:
			entry = e
	_check(not entry.is_empty(), "list finds the save")
	_check(entry.get("name") == "Test Renamed", "list shows the new name")
	_check(entry.get("preset") == "times" and entry.get("ops").has("×"), "list shows the preset and ops")
	var prev := 1 << 62
	var sorted := true
	for e in save.list():
		if int(e.get("updated", 0)) > prev:
			sorted = false
		prev = int(e.get("updated", 0))
	_check(sorted, "list is newest first")

	# A broken json falls back to the last good copy, so the .bak must be fresh.
	save.write(id, save.load_save(id))
	var f := FileAccess.open("user://saves/%s.json" % id, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	_check(save.load_save(id).get("name") == "Test Renamed", "broken json falls back to .bak")

	var no_bak := "test_nobak"
	save.delete(no_bak)
	f = FileAccess.open("user://saves/%s.json" % no_bak, FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	_check(save.load_save(no_bak).is_empty(), "broken json with no .bak loads as {}")
	save.delete(no_bak)

	# The file is still broken here. Writing over it must not push it into .bak.
	var good: Dictionary = save.load_save(id)
	save.write(id, good)
	f = FileAccess.open("user://saves/%s.json" % id, FileAccess.WRITE)
	f.store_string("{ broken again")
	f.close()
	save.write(id, good)
	var bak := JSON.parse_string(FileAccess.get_file_as_string("user://saves/%s.json.bak" % id)) as Dictionary
	_check(bak != null and bak.get("name") == "Test Renamed", "a broken file never replaces a good .bak")

	# A crash between write()'s two renames leaves only the .bak.
	DirAccess.remove_absolute("user://saves/%s.json" % id)
	_check(save.list().any(func(e): return e.get("id") == id), "a save with only a .bak is still listed")
	var other: String = save.new_save("Test Round", "counting")
	_check(other != id, "a new save never reuses the id of a .bak-only save")
	save.delete(other)

	_check(save.load_save("../escape").is_empty(), "ids can't reach outside the saves folder")

	_check_old_saves(save)

	save.delete(id)
	_check(not FileAccess.file_exists("user://saves/%s.json" % id), "delete removes json")
	_check(not FileAccess.file_exists("user://saves/%s.json.bak" % id), "delete removes .bak")
	_check(not FileAccess.file_exists("user://saves/%s.json.tmp" % id), "delete removes .tmp")
	_check(save.load_save(id).is_empty(), "delete makes load return {}")

	save.free()
	if _fails == 0:
		print("check_save: all good")
		quit(0)
	else:
		print("check_save: %d failed" % _fails)
		quit(1)

## Version 1 saves had an "age" and no "preset".
func _check_old_saves(save) -> void:
	var id := "test_old"
	save.delete(id)
	var ops := ["+", "=", "sin"]  # hand-picked, matches no preset
	_put(id, {"version": 1, "name": "Old", "age": 4, "ops": ops})
	var data: Dictionary = save.load_save(id)
	_check(data.get("preset") == "counting" and not data.has("age"), "old age 4 loads as counting: %s" % data)
	_check(data.get("ops") == ops, "with its ops intact")
	save.write(id, data)
	data = save.load_save(id)
	_check(int(data.version) == 2 and data.preset == "counting" and data.ops == ops, "and writes back as version 2")
	for case in [[3, "counting"], [5, "counting"], [6, "times"], [8, "times"], [9, "fractions"], [11, "fractions"],
			[12, "powers"], [14, "powers"], [15, "everything"], [16, "everything"]]:
		_put(id, {"version": 1, "age": case[0]})
		data = save.load_save(id)
		_check(data.get("preset") == case[1] and data.get("ops") == Array(load("res://math.gd").preset(case[1]).ops),
			"age %d with no ops becomes %s" % case)
	save.delete(id)

func _put(id: String, data: Dictionary) -> void:
	var f := FileAccess.open("user://saves/%s.json" % id, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()

func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg)
