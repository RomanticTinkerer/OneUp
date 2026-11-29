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

	var id: String = save.new_save("Test Round", 7)
	_check(id == ID, "new_save slugs the name into the id: '%s'" % id)
	_check(FileAccess.file_exists("user://saves/%s.json" % id), "json file written")

	var data: Dictionary = save.load_save(id)
	_check(data.get("name") == "Test Round", "name round trips")
	_check(int(data.get("age", 0)) == 7, "age round trips")
	_check(int(data.get("version", 0)) == 1, "version is 1")
	_check((data.get("ops", []) as Array).size() > 0, "ops filled from the age group")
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
	_check(int(entry.get("age", 0)) == 7, "list shows the age")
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
	var other: String = save.new_save("Test Round", 5)
	_check(other != id, "a new save never reuses the id of a .bak-only save")
	save.delete(other)

	_check(save.load_save("../escape").is_empty(), "ids can't reach outside the saves folder")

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

func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg)
