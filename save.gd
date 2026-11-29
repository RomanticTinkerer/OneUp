extends Node
## One JSON file per save in user://saves/. Autoloaded as Save.
##
## A save is {version, name, updated, preset, ops, camera, glyphs}.
## Writes go tmp -> bak -> json, so a crash never leaves the user with no good file.

const Maths := preload("res://math.gd")
const DIR := "user://saves"
const VERSION := 2

var current_id := ""
var current: Dictionary = {}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)

## Newest first: [{id, name, preset, ops, updated}]
func list() -> Array:
	var out: Array = []
	for file in _files():
		var id := file.get_basename()
		var data := load_save(id)
		if data.is_empty():
			continue
		out.append({
			"id": id,
			"name": str(data.get("name", id)),
			"preset": str(data.get("preset", "")),
			"ops": data["ops"] if data.get("ops") is Array else [],
			"updated": int(data.get("updated", 0)),
		})
	out.sort_custom(func(a, b): return a["updated"] > b["updated"])
	return out

## Empty dictionary when missing. A broken json falls back to the .bak copy.
func load_save(id: String) -> Dictionary:
	if not _safe(id):
		return {}
	var data := _read(_path(id))
	if data.is_empty():
		data = _read(_path(id) + ".bak")
	_migrate(data)
	return data

func write(id: String, data: Dictionary) -> void:
	if not _safe(id):
		push_error("Save: refusing id '%s'" % id)
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	data["version"] = VERSION
	data["updated"] = int(Time.get_unix_time_from_system())
	var path := _path(id)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Save: can't write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return
	var stored := f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if not stored or _read(tmp).is_empty():  # full disk: keep the old files
		push_error("Save: %s was not written fully" % tmp)
		return
	# Only a readable file may replace the .bak, which may be the last good copy.
	if not _read(path).is_empty():
		DirAccess.rename_absolute(path, path + ".bak")
	DirAccess.rename_absolute(tmp, path)

func new_save(name: String, preset: String) -> String:
	var id := _unique(name)
	write(id, {
		"version": VERSION,
		"name": name,
		"preset": preset,
		"ops": Maths.preset(preset)["ops"].duplicate(),
		"camera": {"x": 0.0, "y": 0.0, "zoom": 1.0},
		"glyphs": [{"text": "1", "x": 0.0, "y": 0.0}],
	})
	return id

func rename(id: String, new_name: String) -> void:
	var data := load_save(id)
	if data.is_empty():
		return
	data["name"] = new_name
	write(id, data)

func delete(id: String) -> void:
	if not _safe(id):
		return
	var path := _path(id)
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	if current_id == id:
		current_id = ""
		current = {}

## Version 1 saves stored an age. It becomes the preset with the same operators.
## Ops already in the file are never touched.
func _migrate(data: Dictionary) -> void:
	if not data.has("age"):
		return
	var age = data["age"]
	data.erase("age")
	if data.has("preset") or not (age is float or age is int):
		return
	var n := int(age)
	var id := "counting" if n <= 5 else "times" if n <= 8 else "fractions" if n <= 11 else "powers" if n <= 14 else "everything"
	data["preset"] = id
	if not (data.get("ops") is Array):
		data["ops"] = Maths.preset(id)["ops"].duplicate()

func _path(id: String) -> String:
	return "%s/%s.json" % [DIR, id]

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	return json.data if json.data is Dictionary else {}

func _files() -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(DIR)
	if d == null:
		return out
	# A crash between the two renames in write() leaves only the .bak.
	for f in d.get_files():
		var file := f.trim_suffix(".bak")
		if file.ends_with(".json") and not out.has(file):
			out.append(file)
	return out

## ids become file names, so only letters, digits and _ are allowed.
func _safe(id: String) -> bool:
	if id.is_empty():
		return false
	for ch in id:
		if not ((ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true

func _slug(text: String) -> String:
	var s := ""
	for ch in text.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			s += ch
		elif ch == " " or ch == "-":
			s += "_"
	s = s.strip_edges().lstrip("_").substr(0, 40)
	return s if not s.is_empty() else "canvas"

func _unique(name: String) -> String:
	var base := _slug(name)
	var id := base
	var n := 2
	while FileAccess.file_exists(_path(id)) or FileAccess.file_exists(_path(id) + ".bak"):
		id = "%s_%d" % [base, n]
		n += 1
	return id
