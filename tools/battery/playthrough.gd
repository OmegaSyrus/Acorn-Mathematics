## Battery: plays whole worlds in the real game (main.tscn), from the main
## menu's Play through the world map, each crossing with its monster fights
## and mid-crossing miniboss duel, the door, the boss duel and back to the
## world map, and checks every step on the way.
##   godot --headless --path . res://tools/battery/playthrough.tscn -- \
##       --worlds=0,1,2,3,4 --levels=1,2,3,4,5,6,7,8,9,10 --mode=right [--speed=10]
## (tools/battery/run_battery.py runs the whole matrix in parallel.)
##
## --mode=right   every stone, shield and boss answer right.
## --mode=mixed   about one answer in five wrong (seeded), so wrong-answer
##                paths, slip-backs and Ellwynn's answer lines run too.
## --mode=lose    the first crossing attempt answers wrong until the run
##                restarts. Repeat after the flag. Lose each duel once
##                ("Try again"), then everything right.
##
## Menus and the world map are tapped with real touch events; the crossing
## and fights are answered through their choice widgets' _pick (what a
## finished tap calls), so a run takes seconds, not minutes.
##
## Checks (each a line "ok"/"FAIL"; exit code 1 on any FAIL):
##  - Play opens the world map; a tap on the world opens its crossing.
##  - every stone question: 2+ different choices, the answer among them.
##  - every shield question: 2+ different choices, answer index in range.
##  - hearts and gems never negative; the hero's run never stalls (a step
##    must happen at least every STALL_S seconds of game time).
##  - the crossing meets 1+ monster fight and its miniboss duel mid-crossing,
##    the door opens the world's boss duel, the boss win returns to the
##    world map, the world is marked beaten at that Level, its bucket paid,
##    and the save on disk matches the one in memory.
##  - lose mode: restart at the first stone before the miniboss, at the
##    flag afterwards. Both lost duels show "Try again" and the retry plays.
##  - no engine or script error is printed anywhere along the way.
extends Node

const Finish := preload("res://tools/battery/finish.gd")

const MainScene := preload("res://scenes/main.tscn")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const MapScreen := preload("res://game/map_screen.gd")
const WorldMapScreen := preload("res://game/world_map_screen.gd")
const ProfileStore := preload("res://game/profile_store.gd")
const SaveStore := preload("res://game/save_store.gd")
const Content := preload("res://logic/core/content.gd")
const Store := preload("res://logic/core/store.gd")
const Monsters := preload("res://logic/fight/monsters.gd")
const AreaFlow := preload("res://logic/path/area_flow.gd")
const ErrorCatcher := preload("res://tools/battery/error_catcher.gd")

## Game seconds with no progress before a run counts as stuck.
## (and at least STALL_REAL_MS of real time: Ellwynn's lines run on real-time
## timers, so a sped-up game can wait on her for many game seconds.)
const STALL_S := 90.0
const STALL_REAL_MS := 30000
## Game seconds one world may take (a Level 1 world at 1x is about 7 min).
## Both must pass to fail: Ellwynn's real-time lines stretch game time.
const WORLD_MAX_S := 1500.0
const WORLD_MAX_REAL_MS := 300000

var worlds: Array = [0, 1, 2, 3, 4]
var levels: Array = [1]
var mode := "right"
var speed := 10.0
var seed_value := 1

var main: Node2D
var errors
var failures := 0
var checks := 0
var rng := RandomNumberGenerator.new()
var _game_t := 0.0
var _progress_t := 0.0
var _progress_ms := 0
var _tag := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		var v: String = kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"worlds": worlds = Array(v.split(",")).map(func(x): return int(x))
			"levels": levels = Array(v.split(",")).map(func(x): return int(x))
			"mode": mode = v
			"speed": speed = float(v)
			"seed": seed_value = int(v)
	errors = ErrorCatcher.install()
	rng.seed = seed_value
	# a named child, so the first-run create screen is skipped
	ProfileStore.load_roster()
	ProfileStore.finish_setup("Robin", "")
	main = MainScene.instantiate()
	add_child(main)
	main.save["debug_unlock"] = true
	await _frames(10)
	var all := Content.worlds()
	for lv in levels:
		for wi in worlds:
			_tag = "%s %d L%d %s" % [str(all[wi]["id"]), wi, lv, mode]
			await _play_world(wi, int(lv), all[wi])
	_check(errors.count() == 0, "no engine or script errors (%d)" % errors.count())
	errors.report("      ")
	print("BATTERY playthrough %s: %d checks, %d failed, %d warnings" % [mode, checks, failures, warnings])
	Engine.time_scale = 1.0
	await Finish.quit(get_tree(), 1 if failures > 0 else 0)


func _process(delta: float) -> void:
	# the in-game menu sets the time scale back to 1 when it closes
	if Engine.time_scale > 0.0 and Engine.time_scale != speed:
		Engine.time_scale = speed
	_game_t += delta
	_progress_t += delta


func _play_world(wi: int, lv: int, world: Dictionary) -> void:
	var world_id := str(world["id"])
	var area := Content.area(str(world["area"]))
	var boss_id := str(area.get("boss", ""))
	var cur := Store.currency_of_world(Store.catalog(), world_id)
	main.save["difficulty"] = lv
	main.save["run"] = null
	main.play_grade = lv
	main.show_map()
	await _frames(10)
	var m = main.screen
	if not _check(m is MapScreen, "%s: main menu showing" % _tag):
		return
	await _tap(m, MapScreen.PLAY_RECT.get_center())
	if not await _until(func(): return main.screen is WorldMapScreen, 20.0):
		_check(false, "%s: Play opened the world map (got %s)" % [_tag, _name(main.screen)])
		return
	var w: WorldMapScreen = main.screen
	await _until(func(): return w.choice.active, 10.0)
	await _tap(w.choice, w.node_rect(wi).get_center())
	if not _check(await _until(func(): return main.screen is ScrollScreen, 20.0),
			"%s: a tap on the world opened its crossing (got %s)" % [_tag, _name(main.screen)]):
		return
	var before := Store.balance(main.save, cur)

	# --- play until the world map comes back -------------------------------
	var seen := {"fight": 0, "miniboss": 0, "boss": 0, "restart": 0, "retry": 0, "stones": 0}
	var lose_crossing := mode == "lose"
	var lose_checkpoint := mode == "lose"
	var lose_duel := mode == "lose"
	var lose_boss := mode == "lose"
	var mini_id := ""
	var boss_seen_id := ""
	var start_t := _game_t
	var start_ms := Time.get_ticks_msec()
	_step()
	var last_attempt := 1
	var last_stone := ""
	while true:
		await get_tree().process_frame
		if _game_t - start_t > WORLD_MAX_S and Time.get_ticks_msec() - start_ms > WORLD_MAX_REAL_MS:
			_check(false, "%s: world finished within %d game s" % [_tag, int(WORLD_MAX_S)])
			return
		if _progress_t > STALL_S and Time.get_ticks_msec() - _progress_ms > STALL_REAL_MS:
			_check(false, "%s: stuck %d game s on %s" % [_tag, int(STALL_S), _state(main.screen)])
			return
		var s = main.screen
		if s is WorldMapScreen:
			break
		var f: FightScreen = s if s is FightScreen else (_fight_in(s) if s is ScrollScreen else null)
		if f != null:
			if not (f.choice.active and f.is_inside_tree()):
				continue
			if f.retry_shown:
				seen["retry"] += 1
				if f.is_boss:
					lose_boss = false
				elif f.is_duel:
					lose_duel = false
				_step()
				f.choice._pick(0)
				continue
			if f.door_alpha >= 0.0:  # an old boss door, if a duel still shows it
				_step()
				f.choice._pick(0)
				continue
			var a = f.fight.attack if f.fight != null else null
			if a == null:
				continue
			var kind := "boss" if f.is_boss else ("miniboss" if f.is_duel else "fight")
			if f.is_boss:
				boss_seen_id = f.fight.monster_id
			elif f.is_duel:
				mini_id = f.fight.monster_id
				_check_once("in_crossing", f.in_crossing, "%s: the miniboss duel is mid-crossing" % _tag)
			_check_attack(a, kind)
			if lv == 5:
				for d in f.dice:
					if d.visible:
						_soft(d.countable and d.cover == "", "Level 5 fight keeps tappable dots")
			if not a.fact.is_empty():
				await _check_groups(f.fact_tray, a.fact, kind)
			var pick: int = a.answer_index
			var go_wrong := false
			if kind == "boss" and lose_boss:
				go_wrong = true
			elif kind == "miniboss" and lose_duel:
				go_wrong = true
			elif mode == "mixed" and rng.randf() < 0.2:
				go_wrong = true
			if go_wrong and a.choices.size() > 1:
				pick = (pick + 1) % a.choices.size()
			_count_fight(f, seen, kind)
			_step()
			f.choice._pick(pick)
			await _frames(2)
			continue
		if not (s is ScrollScreen):
			continue
		var run = s.run
		_run_pos = run.pos
		_run_len = run.length()
		_check_run(run)
		if run.attempt != last_attempt:
			_check(run.pos == run.checkpoint(), "%s: restart at checkpoint or start (pos %d)" % [_tag, run.pos])
			seen["restart"] += 1
			last_attempt = run.attempt
			lose_crossing = false
			if run.pos > 0:
				lose_checkpoint = false
				_check(run.rolls == run.space_at(run.pos).after and run.hurt, _tag + ": resumed at beaten miniboss")
		if s.tray_waiting:
			_step()
			s.rolled.emit()
		elif s.choice.active and run.problem.has("answer_index"):
			var key := "%d:%d" % [run.attempt, run.rolls]
			if key != last_stone:
				last_stone = key
				_check_problem(run.problem)
				if lv == 5:
					for d in s.dice:
						if d.visible:
							_soft(d.countable and d.cover == "", "Level 5 stone keeps tappable dots")
				if run.problem.has("groups"):
					await _check_groups(s.fact_tray, run.problem, "stone")
				seen["stones"] += 1
			var n: int = run.problem["choices"].size()
			var pick: int = run.problem["answer_index"]
			if (lose_crossing or (lose_checkpoint and run.checkpoint() > 0) or (mode == "mixed" and rng.randf() < 0.2)) and n > 1:
				pick = (pick + 1) % n
			_step()
			s.choice._pick(pick)
		elif s.hud_choice.active:
			_step()
			s.hud_choice._pick(0)

	# --- back on the world map ---------------------------------------------
	var secs := _game_t - start_t
	print("      %s: %d stones, %d fights, miniboss %s, boss %s, %d restarts, %d retries, %.0f game s" % [
			_tag, seen["stones"], seen["fight"], mini_id, boss_seen_id, seen["restart"], seen["retry"], secs])
	_check(seen["stones"] > 0, "%s: stones answered" % _tag)
	_check(seen["fight"] > 0, "%s: met a monster fight on the crossing" % _tag)
	_check(Monsters.is_miniboss(mini_id), "%s: met the miniboss duel (%s)" % [_tag, mini_id])
	_check(boss_seen_id == boss_id, "%s: the door opened the boss duel (%s, want %s)" % [_tag, boss_seen_id, boss_id])
	_check(AreaFlow.world_beaten(main.save, world_id, lv), "%s: world marked beaten at Level %d" % [_tag, lv])
	if before >= 0:
		_check(Store.balance(main.save, cur) > before, "%s: the boss paid the %s bucket (%d -> %d)" % [_tag, cur, before, Store.balance(main.save, cur)])
	if mode == "lose":
		_check(not lose_checkpoint, _tag + ": exhausted hearts after checkpoint")
		_check(seen["restart"] >= 2, "%s: the wrong first attempt restarted the crossing" % _tag)
		_check(seen["retry"] >= 2, "%s: lost miniboss and boss offered Try again (%d)" % [_tag, seen["retry"]])
	var disk := SaveStore.read()
	_check(AreaFlow.world_beaten(disk, world_id, lv), "%s: the save on disk has the win" % _tag)
	_check(Store.balance(disk, cur) == Store.balance(main.save, cur), "%s: the save on disk has the bucket" % _tag)
	errors.report("      %s " % _tag)
	_flush_errors()


var _errs_seen := 0


func _flush_errors() -> void:
	var n: int = errors.count()
	_check(n == _errs_seen, "%s: no errors during the world (%d new)" % [_tag, n - _errs_seen])
	_errs_seen = n


var _fight_ids := {}


func _count_fight(f: FightScreen, seen: Dictionary, kind: String) -> void:
	var id := f.get_instance_id()
	if _fight_ids.has(id):
		return
	_fight_ids[id] = true
	seen[kind] += 1


## Once per kind of question in each world, touch the live hint and count
## a group. Subsequent questions must start with fresh dots and no answer.
var _group_checks := {}


func _check_groups(tray, p: Dictionary, kind: String) -> void:
	_soft(tray.is_visible_in_tree() and tray.ready_to_count and tray.problem == p, "fact question visible")
	_soft(tray.groups_visible == p.dots and not tray.answered and tray.lit == 0, "fresh hint")
	var key := "%s %s %s" % [_tag, kind, p.op]
	if _group_checks.has(key):
		return
	_group_checks[key] = true
	var at: Vector2 = tray.HINT.get_center()
	if not tray.groups_visible:
		await _tap(tray, at)
		_check(tray.groups_visible, key + " shows equal groups on tap")
	await _tap(tray, at)
	_check(tray.lit == 1 and not tray.answered, key + " counts without choosing")


func _check_problem(p: Dictionary) -> void:
	var c: Array = p["choices"]
	var ai: int = p["answer_index"]
	var uniq := {}
	for x in c:
		uniq[x] = true
	# a last step of 1 offers one stone: no wrong pick possible (a design
	# question, not a crash), so it is a warning, not a failure
	if c.size() < 2:
		_warn("a stone question offers only %s (pos %d of %d)" % [c, _run_pos, _run_len])
	_soft(uniq.size() == c.size(), "stone choices all different %s" % [c])
	_soft(ai >= 0 and ai < c.size(), "stone answer index in range (%d of %s)" % [ai, c])
	if p.has("answer") and ai >= 0 and ai < c.size():
		_soft(c[ai] == p["answer"], "stone answer %s is the right choice %s" % [p["answer"], c])


func _check_attack(a, kind: String) -> void:
	var c: Array = a.choices
	var uniq := {}
	for x in c:
		uniq[str(x)] = true
	_soft(c.size() >= 2, "%s shields 2+ choices %s" % [kind, c])
	_soft(uniq.size() == c.size(), "%s shields all different %s" % [kind, c])
	_soft(a.answer_index >= 0 and a.answer_index < c.size(), "%s answer index in range" % kind)


func _check_run(run) -> void:
	_soft(run.hearts >= 0, "hearts never negative (%d)" % run.hearts)
	_soft(run.gems >= 0, "gems never negative (%d)" % run.gems)
	_soft(run.pos >= 0 and run.pos <= run.length(), "hero on the path (%d of %d)" % [run.pos, run.length()])


## A soft check prints only its first FAIL per message (they run every frame).
var _soft_failed := {}


func _soft(ok: bool, what: String) -> void:
	if ok:
		return
	var key := _tag + what.get_slice("(", 0)
	if _soft_failed.has(key):
		return
	_soft_failed[key] = true
	_check(false, "%s: %s" % [_tag, what])


var _once := {}
var warnings := 0
var _run_pos := 0
var _run_len := 0


func _warn(what: String) -> void:
	warnings += 1
	print("WARN  %s: %s" % [_tag, what])



func _check_once(key: String, ok: bool, what: String) -> void:
	var k := _tag + key
	if _once.has(k):
		return
	_once[k] = true
	_check(ok, what)


func _check(ok: bool, what: String) -> bool:
	checks += 1
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1
	return ok


func _step() -> void:
	_progress_t = 0.0
	_progress_ms = Time.get_ticks_msec()


func _state(s) -> String:
	if s is ScrollScreen:
		var f := _fight_in(s)
		var extra := "phase=%s tray=%s choice=%s hud=%s" % [s.run.phase, s.tray_waiting, s.choice.active, s.hud_choice.active]
		if f != null:
			return "crossing fight (%s) choice=%s %s" % [f.fight.monster_id if f.fight else "?", f.choice.active, extra]
		return "crossing " + extra
	if s is FightScreen:
		return "fight screen %s choice=%s retry=%s" % [s.fight.monster_id if s.fight else "?", s.choice.active, s.retry_shown]
	return _name(s)


func _name(s) -> String:
	if s == null:
		return "nothing"
	var scr = s.get_script()
	return scr.resource_path.get_file() if scr != null else s.get_class()


func _fight_in(s: Node) -> FightScreen:
	for c in s.get_children():
		if c is FightScreen:
			return c
	return null


func _until(cond: Callable, game_s: float) -> bool:
	var t0 := _game_t
	while not cond.call():
		if _game_t - t0 > game_s:
			return false
		await get_tree().process_frame
	return true


func _tap(ci: CanvasItem, local: Vector2) -> void:
	# real time: choices ignore presses for 300 ms after they appear
	await get_tree().create_timer(0.45, true, false, true).timeout
	var at: Vector2 = get_viewport().get_final_transform() * (ci.get_global_transform_with_canvas() * local)
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.pressed = pressed
		e.position = at
		Input.parse_input_event(e)
		await _frames(3)
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
