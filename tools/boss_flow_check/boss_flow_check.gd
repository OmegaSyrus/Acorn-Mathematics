## The crossing's end in the real game (2026-12-08): a Debug jump to each
## world's boss opens the boss duel (FightScreen, the boss's art), playing it
## right pays the world's bucket and leads to the world map, and a save that
## stopped at the old miniboss duel opens the boss. Then (2026-12-08, later)
## each world's Level 1 crossing played right: its miniboss duel comes up
## mid-crossing with no boss door, the crossing goes on, and its door opens
## the boss duel.
##   xvfb-run godot --path . --rendering-driver opengl3 res://tools/boss_flow_check/boss_flow_check.tscn
extends Node2D

const Finish := preload("res://tools/battery/finish.gd")

const MainScene := preload("res://scenes/main.tscn")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const Monsters := preload("res://logic/fight/monsters.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const WorldMapScreen := preload("res://game/world_map_screen.gd")
const Content := preload("res://logic/core/content.gd")
const Store := preload("res://logic/core/store.gd")

var main: Node2D
var failures := 0
## -- --shots=/dir saves a still of each miniboss on its crossing stone, and
## (2026-12-13, the Level 1 skill ramp) of each boss's shields, a crossing
## roll after the warm-up and a monster fight's shields.
var shot_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.substr(8)
	Engine.time_scale = 4.0
	main = MainScene.instantiate()
	var free := "--free-only" in OS.get_cmdline_user_args()
	if free:
		main.access.bind_store(null, "Offline")
	add_child(main)
	await _frames(30)
	if free:
		var lava := Content.area("lava_scroll")
		await _play_crossing("lava_caves", lava, true)
		await _play_boss("lava_caves", str(lava.boss))
		_check(main.screen is WorldMapScreen and main.screen._open(0) and not main.screen._open(1),
				"free boss clear keeps Crystal locked")
		main._enter_area()
		await _frames(20)
		_check(main.screen is ScrollScreen, "free Lava replay")
		print("free Lava flow: %d failures" % failures)
		await Finish.quit(get_tree(), 1 if failures > 0 else 0)
		return
	for w in Content.worlds():
		var area := Content.area(w["area"])
		main._debug_jump(str(area["id"]), 1, "boss")
		await _play_boss(str(w["id"]), str(area["boss"]))
	# an old save: the run stopped at the miniboss duel
	main.save["run"] = {"area": "lava_scroll", "grade": 1, "stage": "duel"}
	main.area_id = "lava_scroll"
	main._on_start(1, true)
	await _frames(20)
	var s = main.screen
	_check(s is FightScreen and s.is_boss and s.fight.monster_id == "skeleton_dragon", "an old saved duel opens the boss")
	for w in Content.worlds():
		await _play_crossing(str(w["id"]), Content.area(w["area"]))
	print("boss flow check: %d failures" % failures)
	await Finish.quit(get_tree(), 1 if failures > 0 else 0)


func _play_boss(world: String, boss: String) -> void:
	await _frames(20)
	var f = main.screen
	_check(f is FightScreen and f.is_boss and f.fight.monster_id == boss, "%s: the boss duel opened (%s)" % [world, f.get_script().resource_path])
	if not (f is FightScreen):
		return
	var cur := Store.currency_of_world(Store.catalog(), world)
	var before := Store.balance(main.save, cur)
	var t := 0
	var boss_shot := false
	while is_instance_valid(f) and main.screen == f and t < 20000:
		await get_tree().process_frame
		t += 1
		if shot_dir != "" and not boss_shot and is_instance_valid(f) and f.choice.active and f.door_alpha < 0.0:
			boss_shot = true
			await _frames(30)
			get_viewport().get_texture().get_image().save_png(shot_dir.path_join(world + "-boss.png"))
		if is_instance_valid(f) and f.choice.active and not f.retry_shown:
			if f.door_alpha >= 0.0:
				f.choice.picked.emit(0)
			else:
				f.choice.picked.emit(f.fight.attack.answer_index)
	_check(main.screen is WorldMapScreen, "%s: the won boss led to the world map" % world)
	_check(AreaFlowRef.world_beaten(main.save, world), "%s: beaten" % world)
	if before >= 0:
		_check(Store.balance(main.save, cur) > before, "%s: the bucket paid %s" % [world, cur])
	print("%s: %s beaten, %s now %d" % [world, boss, cur, Store.balance(main.save, cur)])


## One Level 1 crossing, every answer right, up to the boss duel.
func _play_crossing(world: String, area: Dictionary, normal_entry := false) -> void:
	if normal_entry:
		main.area_id = str(area["id"])
		main._enter_area()
	else:
		main._debug_jump(str(area["id"]), 1, "")
	await _frames(20)
	var mid := ""
	var door_seen := false
	var shot_taken := false
	var fight_shot := false
	var roll_shot := false
	var t := 0
	while t < 60000:
		await get_tree().process_frame
		t += 1
		var s = main.screen
		if s is FightScreen and s.is_boss:
			break
		if not (s is ScrollScreen):
			continue
		var f: FightScreen = null
		for c in s.get_children():
			if c is FightScreen:
				f = c
		if f != null:
			if f.is_duel and mid == "":
				mid = f.fight.monster_id
				_check(f.in_crossing, "%s: the duel knows it is mid-crossing" % world)
				if f.door_alpha >= 0.0:
					door_seen = true
			if f.choice.active and not f.retry_shown:
				if shot_dir != "" and not fight_shot and not f.is_duel:
					fight_shot = true
					await _frames(30)
					get_viewport().get_texture().get_image().save_png(shot_dir.path_join(world + "-fight.png"))
				f.choice.picked.emit(f.fight.attack.answer_index)
			continue
		if shot_dir != "" and not roll_shot and s.run.rolls > 3 and s.choice.active and s.run.problem.has("answer_index"):
			roll_shot = true
			await _frames(30)
			get_viewport().get_texture().get_image().save_png(shot_dir.path_join(world + "-crossing.png"))
		if shot_dir != "" and not shot_taken and s.run.phase == "await_fight" and Monsters.is_miniboss(s.run.current_monster()):
			shot_taken = true
			await _frames(8)
			get_viewport().get_texture().get_image().save_png(shot_dir.path_join(world + "-miniboss-on-crossing.png"))
		if s.tray_waiting:
			s.rolled.emit()
		elif s.choice.active and s.run.problem.has("answer_index"):
			s.choice.picked.emit(int(s.run.problem["answer_index"]))
		elif s.hud_choice.active:
			s.hud_choice.picked.emit(0)
	_check(Monsters.is_miniboss(mid), "%s: a miniboss duel mid-crossing (%s)" % [world, mid])
	_check(not door_seen, "%s: no boss door after the mid-crossing duel" % world)
	var b = main.screen
	_check(b is FightScreen and b.is_boss and b.fight.monster_id == str(area["boss"]), "%s: the crossing's door opened the boss duel" % world)


const AreaFlowRef := preload("res://logic/path/area_flow.gd")


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
