## The crossing's end in the real game (2026-12-08): a Debug jump to each
## world's boss opens the boss duel (FightScreen, the boss's art), playing it
## right pays the world's bucket and leads to the world map, and a save that
## stopped at the old miniboss duel opens the boss.
##   xvfb-run godot --path . --rendering-driver opengl3 res://tools/boss_flow_check/boss_flow_check.tscn
extends Node2D

const MainScene := preload("res://scenes/main.tscn")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const WorldMapScreen := preload("res://game/world_map_screen.gd")
const Content := preload("res://logic/core/content.gd")
const Store := preload("res://logic/core/store.gd")

var main: Node2D
var failures := 0


func _ready() -> void:
	Engine.time_scale = 4.0
	main = MainScene.instantiate()
	add_child(main)
	await _frames(30)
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
	print("boss flow check: %d failures" % failures)
	get_tree().quit(1 if failures > 0 else 0)


func _play_boss(world: String, boss: String) -> void:
	await _frames(20)
	var f = main.screen
	_check(f is FightScreen and f.is_boss and f.fight.monster_id == boss, "%s: the boss duel opened (%s)" % [world, f.get_script().resource_path])
	if not (f is FightScreen):
		return
	var cur := Store.currency_of_world(Store.catalog(), world)
	var before := Store.balance(main.save, cur)
	var t := 0
	while is_instance_valid(f) and main.screen == f and t < 20000:
		await get_tree().process_frame
		t += 1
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


const AreaFlowRef := preload("res://logic/path/area_flow.gd")


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
