## Content checks (plan section 16): every JSON file parses and areas are
## well formed.
extends "res://tests/support/test_case.gd"

const Content := preload("res://logic/core/content.gd")

const TASK_TYPES := ["path", "door", "chest", "fight"]


func test_every_content_json_parses() -> bool:
	for path in _json_files("res://content"):
		check(JsonUtil.load_file(path) != null, "bad JSON " + path)
	return true


func test_grades() -> bool:
	var grades := Content.grades()
	for gid in [1, 2, 3, 4]:
		check(grades.has(gid), "missing grade %d" % gid)
	for gid in grades:
		var g: Dictionary = grades[gid]
		for key in ["key", "name", "available", "rule", "dice", "choices", "min_choice", "max_choice"]:
			check(g.has(key), "grade %d missing %s" % [gid, key])
		if g["available"]:
			check(Content.IMPLEMENTED_RULES.has(g["rule"]), "grade %d available but rule not implemented" % gid)
	return true


func test_areas_have_6_to_10_tasks() -> bool:
	var ids := Content.area_ids()
	check(ids.has("lava_1"), "lava_1 missing")
	for id in ids:
		var a := Content.area(id)
		check(a.get("id") == id, "area id must match file name: " + id)
		if a.get("type") == "scroll":
			_check_scroll(a)
			continue
		var n: int = a["tasks"].size()
		check(n >= 6 and n <= 10, "area %s has %d tasks" % [id, n])
		for t in a["tasks"]:
			check(TASK_TYPES.has(t["type"]), "area %s unknown task %s" % [id, str(t["type"])])
			if t["type"] == "fight":
				check(str(t.get("monster", "")) != "", "area %s fight task without a monster id" % id)
			if t.has("mimic"):
				check(t["type"] == "chest" and t["mimic"] is bool, "area %s: mimic is a true/false flag on chests" % id)
	return true


## Scroll areas: a row of spaces, chests and monsters on some of them, only
## grades that have a "move" config.
func _check_scroll(a: Dictionary) -> void:
	var id: String = a["id"]
	var levels := Content.levels()
	for gid in a["grades"]:
		var g: Dictionary = levels.get(int(gid), Content.grades().get(int(gid), {}))
		check(g.has("move"), "scroll %s grade %d has no move config" % [id, gid])
		if levels.has(int(gid)) and a.has("world"):
			check(levels[int(gid)]["world"] == a["world"], "scroll %s level %d is another world's" % [id, gid])
	var entries: Array
	var key: String
	var top: int
	if a.has("guesses"):
		# a run of guesses: the steps land on the stones the answers reach
		top = int(a["guesses"])
		check(top >= 3, "scroll %s too few guesses" % id)
		entries = a["steps"]
		key = "after"
	else:
		top = int(a["length"])
		check(top >= 10, "scroll %s too short" % id)
		entries = a["spaces"]
		key = "at"
	var seen := {}
	for s in entries:
		var at: int = s[key]
		check(at > 0 and at < top and not seen.has(at), "scroll %s bad %s %d" % [id, key, at])
		seen[at] = true
		check(["chest", "monster", "heart"].has(s["type"]), "scroll %s unknown space type" % id)
		if s["type"] == "monster":
			check(str(s.get("monster", "")) != "", "scroll %s monster space without an id" % id)


func test_stickers() -> bool:
	check(Content.stickers().size() > 0, "no stickers")
	return true


func _json_files(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_json_files(dir.path_join(d)))
	return out


## The mini map's worlds: the five in order, every playable one points at a
## real area, and that area ends with its boss duel (2026-12-08: no miniboss
## step, the boss is a duel fighter with its own art).
func test_worlds() -> bool:
	const Monsters := preload("res://logic/fight/monsters.gd")
	const WorldTheme := preload("res://game/ui/world_theme.gd")
	var worlds := Content.worlds()
	var ids := []
	for w in worlds:
		ids.append(w["id"])
	check(ids == ["lava_caves", "crystal_mines", "bog", "mushroom_forest", "space"], "worlds in order: %s" % [ids])
	for w in worlds:
		if w.has("area"):
			var a := Content.area(w["area"])
			check(not a.is_empty(), "world %s area %s missing" % [w["id"], w["area"]])
			check(a.get("world") == w["id"], "area %s is not in world %s" % [w["area"], w["id"]])
			check(not a.has("miniboss"), "area %s has no miniboss step" % w["area"])
			var boss := str(a.get("boss", ""))
			check(Monsters.ROSTER.has(boss) and Monsters.ROSTER[boss]["role"] == "boss",
					"area %s boss %s is a duel fighter" % [w["area"], boss])
			var th: Dictionary = WorldTheme.get_theme(str(w["id"]))
			check(th.get("boss", "") == boss and ResourceLoader.exists(str(th["boss_head"])),
					"world %s draws boss %s" % [w["id"], boss])
			check(WorldTheme.world_of_monster(boss) == str(w["id"]), "boss %s fights in its own world" % boss)
			# a whole body, not a floating head (Terrence 2026-12-21), small enough
			# that its head stays right of the dice row and under the top edge
			var body: Texture2D = load(str(th.get("boss_body", ""))) if ResourceLoader.exists(str(th.get("boss_body", ""))) else null
			check(body != null, "world %s has a full-body boss" % w["id"])
			if body != null:
				check(body.get_width() <= 320 and body.get_height() <= 340,
						"boss %s body %s fits beside the dice" % [boss, body.get_size()])
	return true


## Ellwynn says the right answer after a wrong guess (Terrence 2026-11-08: she
## went quiet above 6). Every answer from 0 up to the Mushroom Forest's 20 has a voice.
func test_ellwynn_says_every_answer() -> bool:
	var lines = JsonUtil.load_file("res://content/ellwynn_lines.json")
	var answers: Dictionary = lines.get("answers", {})
	for n in range(0, 21):
		var file: String = answers.get(str(n), "")
		check(file != "" and ResourceLoader.exists(file), "no Ellwynn voice for %d" % n)
	return true
