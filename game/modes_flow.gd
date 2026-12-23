## The modes' screen flow (Phase 6, 2026-11-28), kept out of main.gd: the
## main menu's Arena button calls arena(); main is the host (its stage, game
## menu, save, Level and seed).
##
## Arena: the between-fights screen, then each fight (FightScreen) with the
## hearts carried on; a loss shows Try (the round again from fight 1) and
## Back. It never touches marks, stars, the Level or the saved run.
## (Bounce, the beaten bosses' boards, was removed 2026-12-08.)
extends RefCounted

const Content := preload("res://logic/core/content.gd")
const Book := preload("res://logic/core/book.gd")
const SeededRng := preload("res://logic/core/rng.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const ArenaRun := preload("res://logic/modes/arena_run.gd")
const SaveStore := preload("res://game/save_store.gd")
const PlayLog := preload("res://game/play_log.gd")
const ArenaScreen := preload("res://game/arena_screen.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")

var host  # main.gd


func _init(main_node) -> void:
	host = main_node


## The Arena from the main menu: a new round at the menu's Level.
func arena() -> void:
	if not host.access.full:
		host.show_map()
		return
	SaveStore.write(host.save)  # "New!" came off the button
	var run := ArenaRun.new(Book.arena_monsters(host.save), host.play_grade, host._new_seed(),
			ScrollRun.fights_setting(host.save))
	if run.monsters.is_empty():
		host.show_map()
		return
	_log_arena(run)
	PlayLog.event("arena_start", {"monsters": run.monsters.duplicate(), "try": run.tries})
	_arena_screen(run, 0)


## Between fights (and after the last one, or a loss).
func _arena_screen(run: ArenaRun, paid: int) -> void:
	var a := ArenaScreen.new()
	a.setup(run, paid)
	a.go.connect(func():
		if run.phase == ArenaRun.WON:
			arena.call_deferred()
		elif run.phase == ArenaRun.LOST:
			run.restart()
			_log_arena(run)
			PlayLog.event("arena_start", {"monsters": run.monsters.duplicate(), "try": run.tries})
			_arena_fight.call_deferred(run)
		else:
			_arena_fight.call_deferred(run))
	a.back.connect(func(): host.show_map.call_deferred())
	host._swap(a)
	host.menu.visible = false
	Music.play_menu()


## One fight of the round: the math the path asks for this monster at the
## Level, the hearts brought from the fight before.
func _arena_fight(run: ArenaRun) -> void:
	if not host.access.full:
		host.show_map()
		return
	var fg := run.fight_now()
	var mon := run.monster_now()
	_log_arena(run)
	Music.play_world(ArenaRun.world_of(mon))
	host.menu.visible = true
	var f := FightScreen.new()
	f.save = host.save
	f.setup(SeededRng.new(run.fight_seed()), int(fg["grade"]), mon, false, false, host.debug_on, run.hearts)
	f.fight.set_math(fg)
	f.done.connect(func(won: bool):
		var out := run.resolve(won, f.fight.hero_hearts)
		var paid := 0
		if out == ArenaRun.WON:
			paid = run.reward(host.save)
			SaveStore.write(host.save)
			PlayLog.event("arena_win", {"gems": paid, "hearts_left": run.hearts, "try": run.tries})
		elif out == ArenaRun.LOST:
			PlayLog.event("arena_lost", {"fight": run.at + 1, "monster": mon, "try": run.tries})
		_arena_screen.call_deferred(run, paid))
	host._swap.call_deferred(f)


## The play log's place for the Arena: area "arena", the world and level of
## the fight up next.
func _log_arena(run: ArenaRun) -> void:
	var mon := run.monster_now()
	var world := ArenaRun.world_of(mon) if mon != "" else ""
	PlayLog.set_place({"world": world, "id": "arena"}, run.level_id_now(), run.level)
	PlayLog.place["fights"] = ScrollRun.fights_setting(host.save)
