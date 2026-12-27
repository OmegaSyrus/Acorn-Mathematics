## A short film of the fight reactions (2026-12-21): attack clips, weapons
## and their shots, hurt clips, the low-health phase, the gloat and the
## answer streak. Each fight plays a wrong block, then right answers.
##   xvfb-run godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     --write-movie /tmp/fight.avi res://tools/stills/fight_anim_demo.tscn -- --only=pixie,craggy
extends Node2D

const SeededRng := preload("res://logic/core/rng.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const FightFx := preload("res://game/fight/fight_fx.gd")
const InputSetup := preload("res://game/input_setup.gd")

## [fighter, duel]
var plan := [["pixie", false], ["mushroom_miniboss", true], ["craggy", false], ["nixie", false],
		["bog_miniboss", true], ["skeleton_dragon", true]]
var stage: Node2D


func _ready() -> void:
	InputSetup.register()
	RenderingServer.set_default_clear_color(Color(0.05, 0.03, 0.03))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			var keep := arg.substr(7).split(",")
			plan = plan.filter(func(p) -> bool: return keep.has(p[0]))
		if arg.begins_with("--ids="):
			# any fighters, as plain fights (2026-12-27: film the PixelLab effects)
			plan = []
			for id in arg.substr(6).split(","):
				plan.append([id, false])
	stage = Node2D.new()
	add_child(stage)
	stage.position = ((get_viewport_rect().size - Vector2(960, 540)) / 2.0).round()
	for p in plan:
		await _fight(str(p[0]), bool(p[1]))
	get_tree().quit()


func _fight(id: String, duel: bool) -> void:
	FightFx.streak_count = 0
	var f := FightScreen.new()
	f.persist = false
	f.save = {"gems": 0, "currencies": {}, "owned": [], "taught": {"T9": true, "T10": true, "T13": true}}
	f.setup(SeededRng.new(11), 2, id, false, duel)
	f.in_crossing = true  # a miniboss win hands back, no boss door to tap
	stage.add_child(f)
	var wrong_done := false
	var ended := [false]
	f.done.connect(func(_w: bool) -> void: ended[0] = true)
	var t0 := Time.get_ticks_msec()
	while not ended[0] and f.is_inside_tree() and Time.get_ticks_msec() - t0 < 120000:
		if f.choice.active and f.shields_shown:
			await get_tree().create_timer(0.7).timeout
			var ans: int = f.fight.attack.answer_index
			var pick := ans
			if not wrong_done and f.fight.phase == 0:
				pick = (ans + 1) % 4
				wrong_done = true
			f.choice.active = false
			f.choice.picked.emit(pick)
		elif f.retry_shown:
			break
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	f.queue_free()
	await get_tree().process_frame
