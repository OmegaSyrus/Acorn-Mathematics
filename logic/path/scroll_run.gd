## One run along a scroll area: a row of spaces crossed left to right, with
## chests and monsters on some of them. Spec: spec/logic-spec.md section 6.
## Reference: tools/ref/scroll_run.py. No timers and no nodes: the game calls
## roll/choose/resolve_fight on input and animates the returned outcome.
extends RefCounted

const BuildInfo := preload("res://logic/core/build_info.gd")
const Rng := preload("res://logic/core/rng.gd")
const Monsters := preload("res://logic/fight/monsters.gd")
const MoveGen := preload("res://logic/core/move_gen.gd")
const Content := preload("res://logic/core/content.gd")
const LevelGen := preload("res://logic/core/level_gen.gd")

const AWAIT_ROLL := "await_roll"
const AWAIT_CHOICE := "await_choice"
const AWAIT_FIGHT := "await_fight"
const CLEARED := "cleared"
## The hero's hearts on the crossing: 3 lives (Terrence, 2026-11-07). A wrong
## stone costs one and the same guess is rolled again; the last one lost starts
## the crossing over. They carry into each fight and back out of it; a heart
## space adds one, up to MAX_HEARTS. A restart gives the 3 back.
const HERO_HEARTS := 3
const MAX_HEARTS := 5

var area: Dictionary
var grade: Dictionary
var run_seed: int
var rng: Rng
var attempt := 1
var pos := 0
var target := 0   # where the current walk ends; > pos while a fight on the way is pending
var looted := []  # chest spaces already opened; they stay empty after a restart
var gems := 0
var hearts := HERO_HEARTS
var hearts_taken := []  # heart spaces (by step) picked up this attempt; back after a restart
## A heart was lost on this crossing (a wrong stone, a fight, a restart). A
## crossing cleared without one earns the level's star (SaveData.add_star).
var hurt := false
var rolls := 0    # rolls this attempt (the area's "rolls" [min, max] bounds a clean run)
## An area with "guesses" (Terrence 2026-11-07: a run is 9 guesses) draws this
## attempt's right answers up front, one per guess; the crossing is as long as
## their sum and its "steps" land on the spaces those answers reach.
var answers := []
var _layout_cv := 4
var _legacy_level := {}
var _length := 0
var problem := {}
var phase := AWAIT_ROLL
var events := []
var _spaces := {}
## What monster fights ask (a Debug switch, Phase 2 of the ship plan):
## FIGHTS_LEVEL (the default since 2026-12-08, Terrence: "update the mini
## bosses to match the update to the crossing difficulty") asks the level's
## own fight, the same math as the crossing's own stones and the miniboss
## duel, from the first monster on. FIGHTS_OWN asks the ramp stage's own
## fight (the warm-up's for a monster met in the warm-up). FIGHTS_STEP_BEFORE
## (the default 2026-11-12 to 2026-12-08) asks the step before's fight, so
## new math showed up only on the stones: Crystal 1's monsters counted one
## die while its stones added two. The miniboss duel always asks the level's
## own. Not saved with the run: main.gd sets it from the save on every start
## and resume.
const FIGHTS_LEVEL := "level"
const FIGHTS_STEP_BEFORE := "step_before"
const FIGHTS_OWN := "own"
const FIGHTS_ALL := [FIGHTS_LEVEL, FIGHTS_OWN, FIGHTS_STEP_BEFORE]
## The save key of the switch. A new key (was "fight_math"), so a save that
## had "step before" picked keeps no old pick and gets the new default.
const FIGHTS_KEY := "monster_math"
var fight_math := FIGHTS_LEVEL


func _init(area_data: Dictionary, grade_data: Dictionary, seed_value: int) -> void:
	area = area_data
	grade = grade_data
	run_seed = seed_value & Rng.MASK
	rng = Rng.new(run_seed)
	if is_guessed():
		_new_answers()
	else:
		_length = int(area["length"])
		for s in area["spaces"]:
			_spaces[int(s["at"])] = s


## True for an area whose length comes from its guesses.
func is_guessed() -> bool:
	return area.has("guesses")


## Draws a fresh set of answers (one rng draw each, 1..max_answer) and lays
## the crossing out from them: step n sits on the space the first n answers reach.
func _new_answers() -> void:
	_layout_cv = 4
	_legacy_level = {}
	answers = []
	var top: int = grade["move"]["max_answer"]
	var total := int(area["guesses"])
	for k in total:
		if is_level():
			answers.append(LevelGen.draw_answer(stage(k)["move"], rng, k == total - 1))
		else:
			answers.append(rng.randi_range(1, top))
	_lay_out()


## A level after Lava 1 (content/levels.json): generator v1.2 draws its rolls.
func is_level() -> bool:
	return grade.get("move", {}).get("draw", "op_first") != "op_first"


## The ramp stage for guess k (0 = the first): a level with "ramp" steps
## its math up along the crossing, each stage {guesses, move, fight, rails,
## track} covering that many guesses; the last stage runs to the end. Every
## level on the path has two: 3 warm-up guesses at the step before's math,
## then its own (Content.levels()). A level without one is a single stage.
func stage(k: int) -> Dictionary:
	return stage_of(grade if _legacy_level.is_empty() else _legacy_level, k)


## stage() for any level: the ramp stage that covers guess k (0 = the first).
static func stage_of(lv: Dictionary, k: int) -> Dictionary:
	var r: Array = lv.get("ramp", [])
	if r.is_empty():
		var st := {"move": lv.get("move", {}), "fight": lv.get("fight", {"grade": lv["id"], "top": 0}),
				"rails": bool(lv.get("rails", false)), "track": bool(lv.get("track", false))}
		if lv.has("monster_fight"):
			st["monster_fight"] = lv["monster_fight"]
		return st
	var left := k
	for s in r:
		if left < int(s["guesses"]):
			return s
		left -= int(s["guesses"])
	return r[r.size() - 1]


## The stage of the guess being rolled now (or the next one to roll).
func stage_now() -> Dictionary:
	var k := rolls - 1 if phase == AWAIT_CHOICE else rolls
	return stage(maxi(0, k))


## The most stones the current guess can offer.
func max_answer_now() -> int:
	return int(stage_now()["move"]["max_answer"])


## The fight for a monster met now: the stage of the guess that walked
## into it, as the fight switch says (fight_at).
func fight_now() -> Dictionary:
	return fight_at(grade, maxi(0, rolls - 1), fight_math)


## The fight a miniboss duel asks mid-crossing: the level's own (its last
## stage's), as the duel at the door asked before 2026-12-08 (main.gd
## _fight_of), whatever the Debug fight switch says.
## A level's "miniboss" entry sets its own (the Level 1 ramp sheet).
func duel_fight() -> Dictionary:
	var own: Dictionary = grade.get("fight", stage_of(grade, 999)["fight"])
	return grade.get("miniboss", {}).get("fight", own)


## The fight a monster asks in level lv when guess k walked into it:
## FIGHTS_LEVEL the level's own (its last ramp stage, the duel's math),
## else fight_of the stage of guess k.
static func fight_at(lv: Dictionary, k: int, math: String) -> Dictionary:
	if math == FIGHTS_LEVEL:
		return stage_of(lv, 999)["fight"]
	return fight_of(stage_of(lv, k), math)


## The fight a monster asks in ramp stage st: the step before's
## ("monster_fight"), or the stage's own when the switch says FIGHTS_OWN
## (or FIGHTS_LEVEL, for a stage that is already the level's last).
static func fight_of(st: Dictionary, math: String) -> Dictionary:
	if math == FIGHTS_OWN or math == FIGHTS_LEVEL:
		return st["fight"]
	return st.get("monster_fight", st["fight"])


## The fight a monster asks where the path meets it: the area step that
## holds the monster (its "after" n is walked into by guess n, so stage
## n - 1), at this level. A monster the area doesn't hold asks the level's
## last stage. The Arena asks this, so its fights match the path's
## (logic/modes/arena_run.gd).
static func monster_fight(area_data: Dictionary, grade_data: Dictionary, monster_id: String, math: String) -> Dictionary:
	var k := 99
	for st in area_data.get("steps", []):
		if str(st.get("type", "")) == "monster" and str(st.get("monster", "")) == monster_id:
			k = int(st["after"]) - 1
			break
	return fight_at(grade_data, maxi(0, k), math)


## The Debug fight switch's setting kept in a save, checked (no setting or
## an unknown value reads as the default, FIGHTS_LEVEL).
static func fights_setting(save: Dictionary) -> String:
	if not BuildInfo.test_tools():
		return FIGHTS_LEVEL
	var v := String(save.get(FIGHTS_KEY, FIGHTS_LEVEL))
	return v if FIGHTS_ALL.has(v) else FIGHTS_LEVEL


## The switch's next setting, for the Debug button: level, own, step before.
static func next_fights_setting(v: String) -> String:
	var i := FIGHTS_ALL.find(v)
	return FIGHTS_ALL[(i + 1) % FIGHTS_ALL.size()]


func _lay_out() -> void:
	_spaces = {}
	var at := 0
	var landing := {}
	for k in answers.size():
		at += int(answers[k])
		landing[k + 1] = at
	_length = at
	for st in area.get("steps", []):
		var n := int(st["after"])
		if landing.has(n) and n < answers.size():
			var sp: Dictionary = st.duplicate()
			sp["at"] = landing[n]
			_spaces[int(landing[n])] = sp


# --- save and resume -------------------------------------------------------

func to_save() -> Dictionary:
	var d := {
		"area": area["id"],
		"grade": grade["id"],
		"seed": run_seed,
		"attempt": attempt,
		"pos": pos,
		"target": target,
		"looted": looted.duplicate(),
		"gems": gems,
		"hearts": hearts,
		"hearts_taken": hearts_taken.duplicate(),
		"hurt": hurt,
		"rolls": rolls,
		"phase": phase,
		"rng_state": rng.get_state(),
	}
	if is_guessed():
		d["answers"] = answers.duplicate()
		if is_level():
			d["layout_cv"] = _layout_cv
			if stage(999).move.draw == "fact":
				d["fact_rolls"] = true
	return d


## A run saved mid-choice resumes at the roll; the same rng state rolls the
## same problem again.
func restore(data: Dictionary) -> void:
	attempt = data["attempt"]
	pos = data["pos"]
	target = maxi(pos, int(data.get("target", pos)))
	looted = data["looted"].duplicate()
	gems = data["gems"]
	hearts = clampi(int(data.get("hearts", HERO_HEARTS)), 1, MAX_HEARTS)
	hearts_taken = data.get("hearts_taken", []).duplicate()
	# a save from before the star: a restart already cost hearts
	hurt = bool(data.get("hurt", int(data["attempt"]) > 1))
	rolls = int(data.get("rolls", 0))
	if data["phase"] == AWAIT_CHOICE:
		rolls = maxi(0, rolls - 1)  # that roll is rolled again
	phase = AWAIT_ROLL if data["phase"] == AWAIT_CHOICE else data["phase"]
	rng.set_state(data["rng_state"])
	if is_guessed():
		_legacy_level = {}
		if data.has("answers"):
			_layout_cv = int(data.get("layout_cv", 3 if data.get("fact_rolls", false) else 2))
			if _layout_cv < 4 and grade.get("num", 0) in [4, 5, 6]:
				_legacy_level = Content.levels(_layout_cv < 3, _layout_cv == 3)[grade.id]
			answers = data["answers"].duplicate()
			_lay_out()
		else:
			# a save from before the guesses (fixed 40 stones): a fresh
			# crossing from the start, gems and attempt kept
			pos = 0
			target = 0
			rolls = 0
			looted = []
			hearts = HERO_HEARTS
			hearts_taken = []
			problem = {}
			phase = AWAIT_ROLL
			_new_answers()


# --- queries ---------------------------------------------------------------

func length() -> int:
	return _length


## A heart space already picked up this attempt.
func is_heart_taken(i: int) -> bool:
	return hearts_taken.has(_loot_key(i))


## A chest space already opened. With guesses a chest is known by its step,
## so it stays empty when a restart lays out a new crossing.
func is_looted(i: int) -> bool:
	return looted.has(_loot_key(i))


func _loot_key(i: int) -> int:
	return int(space_at(i).get("after", i))


## The space's entry from the area file, or {} for a plain rock.
func space_at(i: int) -> Dictionary:
	return _spaces.get(i, {})


func has_problem() -> bool:
	return not problem.is_empty()


## Monsters beaten on this attempt of the crossing (Ellwynn's counting help,
## logic/core/count_help.gd): every monster space the hero is past or
## standing on after its fight. A restart starts again from the first
## stone, so the count is 0 again; a heart lost on a stone keeps it. Worked
## out from where the hero is, so a resumed crossing knows it too.
func monsters_beaten() -> int:
	var n := 0
	for at in _spaces:
		if str(_spaces[at].get("type", "")) != "monster":
			continue
		if int(at) < pos or (int(at) == pos and phase != AWAIT_FIGHT):
			n += 1
	return n


func current_monster() -> String:
	if phase != AWAIT_FIGHT:
		return ""
	return str(space_at(pos).get("monster", ""))


# --- inputs ----------------------------------------------------------------

func roll() -> Dictionary:
	assert(phase == AWAIT_ROLL)
	var b := answer_bounds()
	if is_guessed():
		var a: int = answers[mini(rolls, answers.size() - 1)]
		b = [a, a]
	if is_level():
		var st := stage(rolls)
		var m := mini(int(st["move"]["max_answer"]), length() - pos)
		var lv := grade
		if grade.has("ramp"):
			lv = grade.duplicate()
			lv["move"] = st["move"]
		problem = LevelGen.generate_for(lv, rng, b[0], m)
	else:
		problem = MoveGen.generate_move(grade, rng, length() - pos, b[0], b[1])
	rolls += 1
	phase = AWAIT_CHOICE
	return problem


## The answers this roll may have so a clean crossing takes the area's
## "rolls" [min, max] (Terrence 2026-11-07: 10 to 12): never so short that
## the goal comes before the min-th roll, never so long that the goal is out
## of reach by the max-th. [1, 0] (no limit) when the area sets none.
func answer_bounds() -> Array:
	if not area.has("rolls"):
		return [1, 0]
	var lo_rolls: int = area["rolls"][0]
	var hi_rolls: int = area["rolls"][1]
	var top: int = grade["move"]["max_answer"]
	var room := length() - pos
	var left := hi_rolls - rolls - 1        # rolls after this one, at most
	var lo := maxi(1, room - top * left)
	var hi := mini(top, room - maxi(0, lo_rolls - rolls - 1))
	return [lo, maxi(lo, hi)]


## A wrong space costs a heart: the hero hops back ("miss") and the same
## guess is rolled again with new dice. With no hearts left it sinks ("sink")
## and the run starts again from space 0. A right one
## walks there space by space, and everything walked onto triggers: an
## unopened chest gives gems on the way, a monster stops the walk for a fight
## (the rest of the walk follows a win), the last space clears the area.
func choose(index: int) -> Dictionary:
	assert(phase == AWAIT_CHOICE)
	assert(index >= 0 and index < problem["choices"].size())
	var dist: int = problem["choices"][index]
	var right: bool = index == problem["answer_index"]
	var out := {"result": "", "right": right, "pick": index, "from": pos, "to": pos + dist, "restarted": false}
	if not right:
		hurt = true
		hearts -= 1
		if hearts > 0:
			out["result"] = "miss"
			_log(out)
			rolls = maxi(0, rolls - 1)  # this guess again
			problem = {}
			phase = AWAIT_ROLL
			out["hearts_left"] = hearts
			return out
		out["result"] = "sink"
		_log(out)
		_fail()
		out["restarted"] = true
		return out
	target = pos + dist
	_walk(out)
	_log(out)
	problem = {}
	return out


## The fight layer reports the result. A lost fight restarts like a sink. A
## won fight met on the way finishes the walk: its outcome is under "walk".
## hearts_left: the hero's hearts when the fight ended (-1 = unchanged); they
## carry on along the crossing.
func resolve_fight(won: bool, hearts_left := -1, took_damage := false) -> Dictionary:
	assert(phase == AWAIT_FIGHT)
	var out := {"result": "fight_won" if won else "fight_lost", "restarted": false}
	_log(out)
	if not won:
		_fail()
		out["restarted"] = true
		return out
	if hearts_left > 0:
		if took_damage or hearts_left < hearts:
			hurt = true
		hearts = mini(hearts_left, MAX_HEARTS)
	phase = AWAIT_ROLL
	if target > pos:
		var w := {"result": "", "from": pos, "to": target}
		_walk(w)
		_log(w)
		out["walk"] = w
	return out


# --- internals -------------------------------------------------------------

## Steps from pos toward target. Fills out: result (where it stopped: goal,
## monster, chest, heart or hop), to (that space), chests ([{at, gems}] opened
## on the way, in order), gems (their total, when any) and hearts (the heart
## spaces picked up on the way).
func _walk(out: Dictionary) -> void:
	var chests := []
	var got_hearts := []
	var total := 0
	phase = AWAIT_ROLL
	out["result"] = "hop"
	while pos < target:
		pos += 1
		var space := space_at(pos)
		if pos >= length():
			out["result"] = "goal"
			phase = CLEARED
			break
		if space.get("type") == "monster":
			out["result"] = "monster"
			out["monster"] = space["monster"]
			phase = AWAIT_FIGHT
			break
		if space.get("type") == "chest" and not is_looted(pos):
			var g := chest_draw(area["chest_gems"], rng)
			looted.append(_loot_key(pos))
			gems += g
			total += g
			chests.append({"at": pos, "gems": g})
			if pos == target:
				out["result"] = "chest"
		if space.get("type") == "heart" and not is_heart_taken(pos):
			hearts_taken.append(_loot_key(pos))
			hearts = mini(hearts + 1, MAX_HEARTS)
			got_hearts.append(pos)
			if pos == target:
				out["result"] = "heart"
	if phase != AWAIT_FIGHT:
		target = pos
	out["to"] = pos
	out["chests"] = chests
	out["hearts"] = got_hearts
	if not chests.is_empty():
		out["gems"] = total


## One chest's gems (2026-11-06, Terrence: "normally 1, rare 2"): one draw.
## {common, rare, rare_in}: rare when randi_range(1, rare_in) == rare_in.
## An [lo, hi] pair (the old form) draws randi_range(lo, hi).
static func chest_draw(cfg, r: Rng) -> int:
	if cfg is Array:
		return r.randi_range(int(cfg[0]), int(cfg[1]))
	var n := int(cfg["rare_in"])
	return int(cfg["rare"]) if r.randi_range(1, n) == n else int(cfg["common"])


## The fewest and most gems one chest can give.
static func chest_range(cfg) -> Array:
	if cfg is Array:
		return [int(cfg[0]), int(cfg[1])]
	return [mini(int(cfg["common"]), int(cfg["rare"])), maxi(int(cfg["common"]), int(cfg["rare"]))]


## The average gems of one chest.
static func chest_mean(cfg) -> float:
	if cfg is Array:
		return (float(cfg[0]) + float(cfg[1])) / 2.0
	var n := float(cfg["rare_in"])
	return (float(cfg["common"]) * (n - 1.0) + float(cfg["rare"])) / n


## A defeated miniboss can be inferred from the layout and position,
## including saves written before checkpoints. A pending duel is not a win.
func checkpoint() -> int:
	if is_guessed():
		for at in _spaces:
			if at > pos or (at == pos and phase == AWAIT_FIGHT):
				continue
			if Monsters.is_miniboss(str(_spaces[at].get("monster", ""))):
				return at
	return 0


func _fail() -> void:
	var back := checkpoint()
	hurt = true
	attempt += 1
	pos = back
	target = back
	rolls = _loot_key(back) if back else 0
	hearts = HERO_HEARTS
	hearts_taken = hearts_taken.filter(func(step): return step <= rolls)
	problem = {}
	phase = AWAIT_ROLL
	if is_guessed() and not back:
		_new_answers()


func _log(out: Dictionary) -> void:
	var e := {"attempt": attempt, "pos": pos, "result": out["result"]}
	if has_problem():
		e["op"] = problem["op"]
		e["dice"] = problem["dice"].duplicate()
		e["pick"] = out["pick"]
	if out.has("gems"):
		e["gems"] = out["gems"]
	events.append(e)
