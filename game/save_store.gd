## Writes the active profile's save to user:// after every task. Writes go to
## a temp file first, then replace the save, so closing mid-write can't
## corrupt it. One file per profile: user://profile_<profile id>.json
## (game/profile_store.gd keeps the roster and picks the profile).
extends RefCounted

const SaveData := preload("res://logic/core/save_data.gd")
const Store := preload("res://logic/core/store.gd")
const Content := preload("res://logic/core/content.gd")

## The version 1 profile id (one save, user://profile_1.json).
const LEGACY_PROFILE := "1"

## The profile whose save read() and write() use (ProfileStore sets it).
static var profile := LEGACY_PROFILE
## Where saves live; tests point it at a temp folder.
static var dir := "user://"
## Called with the profile id after each write (main.gd hands it to the
## family add-on, which backs the save up a little later). Empty in tests.
static var written := Callable()


static func path_for(profile_id: String) -> String:
	return dir.path_join("profile_%s.json" % profile_id)


static func path() -> String:
	return path_for(profile)


static func read() -> Dictionary:
	return read_profile(profile)


static func read_profile(profile_id: String) -> Dictionary:
	var text := read_text(path_for(profile_id))
	var save := SaveData.from_text(text, profile_id)
	# a save that beat a Level before its hero came in gets the hero now
	Store.grant_level_rewards(Store.catalog(), save, Content.worlds())
	return save


## A file written by write_to, as text ("" when there is none). write_to
## removes the old file before renaming the temp file over it, so if the game
## was closed between the two the whole file is still in the temp file.
static func read_text(p: String) -> String:
	var text := FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""
	if not _is_save_text(text) and FileAccess.file_exists(p + ".tmp"):
		var tmp := FileAccess.get_file_as_string(p + ".tmp")
		if _is_save_text(tmp):
			return tmp
	return text


static func _is_save_text(text: String) -> bool:
	if text.is_empty():
		return false
	var json := JSON.new()
	return json.parse(text) == OK and typeof(json.data) == TYPE_DICTIONARY


static func write(save: Dictionary) -> void:
	var id := str(save.get("profile", profile))
	write_to(path_for(id), SaveData.to_text(save))
	if written.is_valid():
		written.call(id)


## Text to a file through a temp file, so a crash never leaves half a file.
static func write_to(p: String, text: String) -> void:
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("save failed: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)
	DirAccess.rename_absolute(tmp, p)


static func remove_profile(profile_id: String) -> void:
	clear_parked(profile_id)
	var p := path_for(profile_id)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)


## A revoked/refunded game or a temporarily unverified installation still lets
## a child replay Lava 1. Preserve the existing paid checkpoint on this device.
static func park_if_needed(save: Dictionary, area: String, grade: int) -> bool:
	var run = save.get("run")
	if not run is Dictionary or (run.get("area") == area and int(run.get("grade", 0)) == grade):
		return true
	var p := path_for(str(save["profile"])) + ".parked"
	var text := JSON.stringify(run, "", true)
	write_to(p, text)
	if read_text(p) != text:
		return false
	save["run"] = null
	return true


static func resume_parked(save: Dictionary, area: String, grade: int) -> bool:
	var id := str(save["profile"])
	var p := path_for(id) + ".parked"
	var text := read_text(p)
	if not _is_save_text(text):
		return false
	var run: Dictionary = preload("res://logic/core/json_util.gd").normalize(JSON.parse_string(text))
	if run.get("area") != area or int(run.get("grade", 0)) != grade:
		return false
	save["run"] = run
	write(save)
	if read_text(path_for(id)) == SaveData.to_text(save):
		clear_parked(id)
	return true


static func clear_parked(id: String) -> void:
	for suffix in [".parked", ".parked.tmp"]:
		var p := path_for(id) + str(suffix)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
