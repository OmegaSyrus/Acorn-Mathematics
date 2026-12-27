## The lava crossing: a long row of rocks in the lava, crossed left to right.
## Each turn the child rolls two dice (add or subtract, answer 1 to 5) and taps
## the rock that many spaces ahead. Drives ScrollRun (all rules live there)
## and only animates what it returns. The world scrolls under a fixed HUD;
## both are drawn in the 960x540 design space.
extends Node2D

signal finished
signal rolled

const BuildInfo := preload("res://logic/core/build_info.gd")
const AreaFlow := preload("res://logic/path/area_flow.gd")
const ContentPack := preload("res://game/content_pack.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const InputGate := preload("res://logic/core/input_gate.gd")
const SaveStore := preload("res://game/save_store.gd")
const PlayLog := preload("res://game/play_log.gd")
const DieView := preload("res://game/ui/die_view.gd")
const FactTray := preload("res://game/ui/fact_tray.gd")
const DiceDraw := preload("res://game/ui/dice_draw.gd")
const RoundBox := preload("res://game/ui/round_box.gd")
const WorldFrame := preload("res://game/ui/world_frame.gd")
const ChoiceWidget := preload("res://game/ui/choice_widget.gd")
const Pointer := preload("res://game/ui/pointer.gd")
const Look := preload("res://game/ui/look.gd")
const DiceSkins := preload("res://game/ui/dice_skins.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const LevelLook := preload("res://logic/fight/level_look.gd")
const HeroFlair := preload("res://game/ui/hero_flair.gd")
const HeadTopper := preload("res://game/ui/head_topper.gd")
const GoldenMonster := preload("res://game/ui/golden_monster.gd")
const Monsters := preload("res://logic/fight/monsters.gd")
const ResultDice := preload("res://game/ui/result_dice.gd")
const GameMenu := preload("res://game/ui/game_menu.gd")
const WorldTheme := preload("res://game/ui/world_theme.gd")
const Ambient := preload("res://game/ui/ambient.gd")
const Store := preload("res://logic/core/store.gd")
const CurrencyIcon := preload("res://game/ui/currency_icon.gd")
const HalfArt := preload("res://game/ui/half_art.gd")
const CountHelp := preload("res://logic/core/count_help.gd")
const Book := preload("res://logic/core/book.gd")
const Tutor := preload("res://game/ui/tutor.gd")
const FirstTurn := preload("res://logic/core/first_turn.gd")

const ART := "res://art/lava/"
## Backdrops fill the 540-unit height, so their scale comes from the file:
## 180 tall = 3x (old art), 270 tall = 2x (art grid plan 2026-11-24).
static func bg_scale(t: Texture2D) -> float:
	return 540.0 / float(t.get_height())


## At half size each sprite draws its half-size twin (HalfArt) so it stays on
## the 1-unit pixel grid on screen; elsewhere the sprite itself.
func _small() -> bool:
	return is_equal_approx(zoom, 0.5)


func _art(t: Texture2D) -> Texture2D:
	return HalfArt.of(t) if _small() else t


## The size a sprite takes in world units: its own size, or twice its twin's.
func _art_size(t: Texture2D) -> Vector2:
	return HalfArt.of(t).get_size() * 2.0 if _small() else t.get_size()
## The crossing's world is 1920 art pixels wide at 3x in every world.
const WORLD_W := 5760.0
const SPACE0_X := 190.0
const STEP := 120.0
const WATER_Y := 452.0      # where the rocks meet the lava
const ROCK_WATERLINE := 64.0  # the waterline row inside a rock sprite
const FEET_Y := WATER_Y - 34.0
const HERO_SCREEN_X := 220.0
const CHEST_SCALE := 1.0  # 68x68 chests drawn 1:1 (art grid plan P3)
## The dice box: die, sign, die, "=", the answer, each die with its numeral
## under it. Its right edge stays left of the gems beside the menu button on
## a 4:3 tablet (2026-11-05). The picked answer goes after the "=", green when
## right and red when wrong (Terrence, 2026-11-07).
## It sits under the talk box (Terrence 2026-11-12).
const TRAY := Rect2(292, 58, 404, 160)
## The talk box: a long thin box above the dice box (Terrence 2026-11-12; it
## was a small box to its left). The question, and the count when a die's pips
## are tapped; tap it to hear the question again.
const BUBBLE := Rect2(292, 6, 404, 46)
const BUBBLE_FONT := 30
const BUBBLE_FONT_SMALL := 22
const DICE_Y := 114.0
const DICE_XS := [350.0, 494.0]
const OP_X := 422.0
const EQ_X := 568.0
const ANSWER_X := 640.0
const RIGHT_GREEN := Color(0.35, 0.95, 0.4)
const WRONG_RED := Color(1.0, 0.3, 0.25)
## A right answer: the dragon jumps for joy this many times (it was 2).
const HAPPY_JUMPS := 4
## The hero's hearts (3 lives) in the upper left (Terrence 2026-11-12);
## Ellwynn's answer pop-in sits just below them. Up to 5 fit left of the boxes.
## Drawn 1.2x (Terrence 2026-12-13: treasure, enemy and heart symbols about
## 20% larger in every crossing); five still end left of the boxes at x 292.
const HEARTS_AT := Vector2(138, 30)
const HEART_GAP := 35.0
const HUD_HEART_SCALE := 1.2
const GEMS_Y := 26.0
const GEMS_FONT := 30
## The chest gems' animation, in seconds per gem (see _draw_chest_gems).
const GEM_HANG := 0.45
const GEM_SWOOP := 0.8
const GEM_LAND := 1.3
const GEM_STAGGER := 0.22
const BAR := Rect2(140, 516, 680, 10)
const DEBUG_CORNER := Rect2(120, 0, 90, 60)
const FLICK_PX := 24.0
const HOP_S := 0.34
const INK := Color(0.96, 0.94, 0.9)
const DARK := Color(0.07, 0.04, 0.08)
const PALE := Color(0.82, 0.9, 1.05)  # the worried dragon goes a little pale
## Monster art on the crossing comes from game/ui/world_theme.gd, drawn on
## the one character grid (Look.CHAR_PX). So do the backdrop, the stones and
## (in the Crystal Mines) the stalactite ceiling: the area file names its world.
## The hero is the robot dragon (2026-10-29: it replaced the slime). It has
## one sprite; the hop is squash, stretch and tilt done here, per frame
## name: [scale x, scale y, tilt in radians].
const HERO_POSE := {
	"idle-0": [1.0, 1.0, 0.0],
	"idle-1": [1.015, 0.985, 0.0],
	"blink": [1.0, 1.0, 0.0],
	"hop-squash": [1.16, 0.82, 0.0],
	"hop-stretch": [0.9, 1.12, -0.08],
	"hop-air": [1.0, 1.04, -0.14],
}
## The rocks ahead carry how far away they are (1 to 5), in the shields' look,
## so the answer is the number on the rock.
const STONE_NUM_Y := WATER_Y - 30.0
## Monster names under the monster on the crossing.
const NAME_Y := WATER_Y + 22.0
## Event rocks wear a marker (yellow treasure, red enemy) from the start; what
## is on them stays hidden until the dragon lands there. false hides the
## markers too, so every rock looks the same until it is reached.
const MARKERS_AHEAD := true
const MARKER_Y := WATER_Y - 104.0  # above the rock, clear of its number
## 60x60 markers were drawn 1:1 (art grid plan P3); Terrence 2026-12-13 asked
## for treasure, enemy and heart symbols about 20% larger in every crossing.
const MARKER_SCALE := 1.2
## The heart over a heart stone: 2x was the old size, now 20% more.
const STONE_HEART_SCALE := 2.4
## The way out on the far shore, this far past the last space.
const GOAL_DX := 200.0
## About an inch on the tablet, in design units. The game always shows 540
## units top to bottom, and a 10 inch tablet held sideways is about 5.4 inches
## tall, so 100 units is about 1 inch (a smaller 8 inch tablet makes it about
## 0.8 inch). The exit door's tap area is the door plus this all round.
const INCH := 100.0
const HEART_TEX := preload("res://art/ui/heart.png")
const HEART_EMPTY_TEX := preload("res://art/ui/heart-empty.png")

var run: ScrollRun
var save: Dictionary
var debug_on := false:
	set(value):
		debug_on = BuildInfo.test_tools() and value
		if overlay != null:
			overlay.queue_redraw()
var debug_jump := false  # true when launched from Debug screen; does not add cards to the scrapbook

## The world's backdrop, behind the stones: always drawn at its own 2x art
## grid over the whole 960x540 screen, top to bottom, even on the half-size
## crossing (Terrence 2026-12-13: no dark band above it; the dice and talk
## boxes are see-through panels over it, like the boss duels).
var back: Node2D
var world: Node2D
var hud: Node2D
var overlay: Node2D
var _combat: FightScreen
var choice: ChoiceWidget
var hud_choice: ChoiceWidget
var dice: Array = []
var fact_tray: FactTray
var tex := {}
var theme: Dictionary
var world_id := WorldTheme.DEFAULT  # picks the name boxes' frame
var stone_tex: Array = []
var ceiling_tex: Array = []
var backdrop_tex: Texture2D  # a 320x180 tile at 3x, or null for the Lava strip
var stone_word := "stone"   # what the hero hops on here: "Which rock is safe?"

var cam_x := 0.0
## The level's view (docs/difficulty-plan.md 3.2): 1 at Lava 1, else half size,
## smoothed, with the stones spread to fill the screen (step per level).
var zoom := 1.0
var step := STEP
var hero_screen_x := HERO_SCREEN_X
var world_y := 0.0      # the world's screen y (226 at half size)
var rails := false      # Crystal Mines: only 1, 5, 10, 15 and the far shore numbered
## Drag to scroll (3.3): while the stones are offered, a drag moves the
## camera; it never picks. drag_off is in world units on top of the follow.
var drag_off := 0.0
var dragged := false    # a drag happened this crossing (the edge arrow fades)
var offering := false   # the stones are offered (choice active)
var offered := 0        # how many stones are offered
var stone_rects_world: Array = []
var hidden_place := -1  # the face-down die (Bog), -1 = none
var hidden_total := 0
var signs := ""
## A Level 2 roll (the ramp sheet, Terrence 2026-12-14): green-pip dice
## added, red-pip dice taken away and the black result die after the "="
## (game/ui/result_dice.gd), which follows the pips the child taps.
var signed := false
var result: ResultDice
var _signed_lay := {}
## Ellwynn's count-on after a wrong stone (CountHelp): the dice it lights
## belong to this roll; a new roll or hidden dice bump it, so a late step
## finds stale dice and the count stops.
var _count_gen := 0
var _shown_problem := {}
var hero_x := SPACE0_X
var hero_lift := 0.0
var hero_frame := "idle-0"
var _big_roll_at := -10.0
var hero_sink := 0.0
var worried := 0.0     # 0..1 the worried face while sinking
var stone_from := -1   # the space the rock numbers count from, -1 hides them
var sink_space := -1
var rock_sink := 0.0
var beaten := {}       # monster spaces beaten this attempt
var revealed := -1     # the event space the dragon is on, its contents shown
var reveal := 0.0      # 0..1 pop-in of the revealed chest or monster
var _gold_portrait: Texture2D
var lid_open := false
var opening := -1      # chest space whose gems are flying
var currency := "gems"  # what this world's chests give (Store.currency_of_world)
var gem_scale := 1.0     # the currency's art drawn as big as the 40 px gem
var gems_unshown := 0  # gems already banked in the save whose chest hasn't opened on screen yet
var gem_fly := 0.0     # seconds since the open chest's gems burst out
var gem_count := 0
var gems_landed := 0   # of the open chest's gems, how many reached the counter
var gem_pop := 0.0     # the counter's little jump when a gem lands, 0..1
var gem_icon := Vector2(800, 46)  # where the counter's gem is drawn (HUD), set by _draw_gems
var answer_shown := -1   # the picked answer after the "=", -1 = "?"
var answer_right := false
var hearts_unshown := 0  # hearts picked up on this walk that haven't flown to the row yet
var heart_fly := -1.0    # 0..1 a picked-up heart flying up to the row, -1 = none
var heart_from := Vector2.ZERO
var hearts_owed := 0     # hearts already lost in the run but still drawn full until they break
var heart_break := -1.0  # 0..1 the lost heart swelling and falling away, -1 = none
var op_sign := ""
var op_alpha := 0.0
var bubble := ""
var question := ""
var fade := 0.0:
	set(value):
		fade = value
		if overlay != null:
			overlay.queue_redraw()
var cleared_banner := false
var tray_gate := InputGate.new()
var tray_waiting := false
var _tray_down := false
var _tray_down_at := Vector2.ZERO
var _corner_down_ms := -1
var _blink_at := 2.0
var _t := 0.0
## Ellwynn's prompts and the taught first turn (Phase 3, game/ui/tutor.gd).
var tutor: Tutor
var _again := false     # a heart was just lost: "Roll again!" instead of "Roll!"
var _w6_said := false   # the warm-up is done (said once a crossing)


func setup(scroll_run: ScrollRun, profile: Dictionary, show_debug: bool) -> void:
	run = scroll_run
	save = profile
	debug_on = show_debug


## The family's approved art (game/content_pack.gd), or the shipped art again.
func _refresh_content() -> void:
	_monster_cache.clear()
	tex["hero"] = ContentPack.fitted("character", Look.hero_id, Look.hero_texture())  # the robot dragon or the store hero in use
	tex["hero-half"] = ContentPack.fitted("character", Look.hero_id, Look.hero_texture_half())
	if _gold_portrait != null and revealed >= 0:
		_gold_portrait = GoldenMonster.portrait(_art(_monster_tex(str(run.space_at(revealed)["monster"]))))
	queue_redraw()


func _ready() -> void:
	add_to_group(&"pad_focus")
	add_to_group(&"pad_repeat")
	ContentPack.commit()
	for f in ["marker-treasure", "marker-enemy", "tile-wall-basalt", "chest-closed", "chest-open"]:
		tex[f] = load(ART + f + ".png")
	world_id = str(run.area.get("world", WorldTheme.DEFAULT))
	theme = WorldTheme.get_theme(world_id)
	# the world's own currency in its chests and on the counter (Phase 0):
	# gems in the Lava Caves, crystals, brooches, leaves and feathers after
	currency = Store.currency_of_world(Store.catalog(), str(run.area.get("world", WorldTheme.DEFAULT)))
	var icon := CurrencyIcon.texture(currency)
	tex["gem"] = icon if icon != null else load(ART + "gem.png")
	gem_scale = 40.0 / maxf(tex["gem"].get_width(), tex["gem"].get_height())
	for p in theme["stones"]:
		stone_tex.append(load(p))
	for p in theme["ceiling"]:
		ceiling_tex.append(load(p))
	if theme["backdrop"] != "strip":
		backdrop_tex = load(theme["backdrop"])
	else:
		tex["strip"] = load(ART + "strip.png")
	stone_word = WorldTheme.stone_word(str(run.area.get("world", WorldTheme.DEFAULT)))
	Ellwynn.stone_word = stone_word
	ContentPack.updates.changed.connect(_refresh_content)
	_refresh_content()
	zoom = float(run.grade.get("zoom", 0.5 if run.is_level() else 1.0))
	rails = bool(run.grade.get("rails", false))
	if zoom < 1.0:
		var most := mini(int(run.grade["move"]["max_answer"]), 11)
		var screen_step := clampf(floorf(660.0 / most), 60.0, 110.0)
		step = screen_step / zoom
		hero_screen_x = 150.0
		# the stones meet the water at screen y 452 at any zoom, where the
		# full-size backdrop behind them has its water line (226 at half size)
		world_y = roundf(WATER_Y - WATER_Y * zoom)
	back = Node2D.new()
	back.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(back)
	back.draw.connect(_draw_back)
	world = Node2D.new()
	world.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	world.scale = Vector2(zoom, zoom)
	world.position.y = world_y
	if zoom < 1.0:
		# half size is smoothed (Terrence 2026-11-06)
		world.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(world)
	world.draw.connect(_draw_world)
	choice = ChoiceWidget.new()
	choice.show_highlight = false
	# select a stone, then tap Go (Terrence 2026-11-05)
	choice.confirm = true
	choice.world_id = world_id  # Go wears the world's frame (Terrence 2026-12-22)
	choice.selected.connect(_on_stone_selected)
	add_child(choice)
	hud = Node2D.new()
	hud.z_index = 2
	add_child(hud)
	hud.draw.connect(_draw_hud)
	for i in 4:
		var d := DieView.new()
		d.visible = false
		hud.add_child(d)
		d.can_take_away = func() -> bool: return DieView.lit_signed(dice) > 0
		d.pip_tapped.connect(_on_pip_tapped)
		dice.append(d)
	fact_tray = FactTray.new()
	fact_tray.dice = dice
	hud.add_child(fact_tray)
	fact_tray.position = Vector2(TRAY.get_center().x, 105)
	fact_tray.counted.connect(func(value: int):
		Ellwynn.say_count(value)
		tutor.numbers(0.0, 1.0))
	result = ResultDice.new()
	hud.add_child(result)
	hud_choice = ChoiceWidget.new()
	hud.add_child(hud_choice)
	overlay = Node2D.new()
	overlay.z_index = 10
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	# the pointing hand and glow: over the HUD and the Go button, under the fade
	tutor = Tutor.new()
	tutor.save = save
	tutor.z_index = 9
	add_child(tutor)
	tutor.step_done.connect(_on_step_done)
	if not save.is_empty():
		Ellwynn.use_save(save)
	Ellwynn.clear_prompt()
	# the crossing opens: the world's arrival line, then (once) the job
	tutor.event(FirstTurn.world_number_cue("W", str(run.area.get("world", WorldTheme.DEFAULT))))
	if tutor.taught("T5"):
		# a child from before TURN_STEPS were marked together
		tutor.close(FirstTurn.TURN_STEPS)
	tutor.teach("T1", func() -> bool: return tray_waiting, true)
	_resume_position()
	if run.phase == ScrollRun.AWAIT_FIGHT:
		revealed = run.pos
		reveal = 1.0
	_loop()


# --- the turn loop ---------------------------------------------------------

func _loop() -> void:
	while true:
		if run.phase == ScrollRun.CLEARED:
			await _cleared()
			finished.emit()
			return
		if run.phase == ScrollRun.AWAIT_FIGHT:
			await _fight()
			_save_progress()
			continue
		stone_from = run.pos
		_ask("Roll!")
		_tray_voice()
		await _wait_for_roll()
		tutor.finish("T2")
		# no small "Roll!" box while the dice tumble; it comes back with the question
		question = ""
		_say("")
		var p := run.roll()
		await _roll_dice(p)
		if int(p["answer"]) >= 15:
			_big_roll_at = _t
		_ask("Which %s\nis safe?" % stone_word)
		stone_rects_world = []
		for d in p["choices"]:
			stone_rects_world.append(run.pos + d)
		offered = p["choices"].size()
		drag_off = 0.0
		# keep the Go button inside what a 4:3 tablet shows (x 120..840)
		choice.go_area = Rect2(132, 0, 690, 540)
		offering = true
		choice.present(_stone_rects(), 0)
		# the first turn: count the dots first (the die glows), then the
		# stones; everyone else hears the question (or a first-time line)
		if p.has("groups") or "-" in signs or hidden_place >= 0 or str(run.grade.get("dice", "")) == "first" or not tutor.begin("T3", _die_rect, "up", FirstTurn.T3_MOVE_ON_S, true, Vector2(30, 0)):
			_stones_voice(p)
		var asked_ms := Time.get_ticks_msec()
		var pick: int = await choice.picked
		offering = false
		tutor.close(FirstTurn.TURN_STEPS)
		drag_off = 0.0
		var out := run.choose(pick)
		PlayLog.answer("stone", PlayLog.stone_shown(p), int(p["answer"]), int(p["choices"][pick]),
				(Time.get_ticks_msec() - asked_ms) / 1000.0)
		if out["result"] == "miss":
			PlayLog.event("heart_lost", {"where": "stone", "hearts_left": run.hearts})
		elif out["result"] == "sink":
			PlayLog.event("restart", {"why": "fall", "attempt": run.attempt})
		if p.has("groups"):
			fact_tray.reveal()
		if hidden_place >= 0:
			# the face-down die turns over: its face is the stone picked right
			var hd: DieView = dice[hidden_place]
			hd.visible = true
			hd.show_still(int(p["answer"]))
			hd.show_numeral()
		# the answer goes after the "=": green when right, red when wrong
		answer_shown = int(p["choices"][pick])
		answer_right = out["right"]
		if out["right"]:
			if signed:
				# the black die ends on the answer
				result.show_value(int(p["answer"]), 1)
			# Say the answer as the dragon moves on, with an occasional cheer.
			Ellwynn.say_right(int(p["answer"]))
			tutor.numbers(0.0, 2.2)
			tutor.teach("T6", _walking, true)
			await _happy(HAPPY_JUMPS)
			stone_from = -1
			await _play_walk(out)
		elif out["result"] == "miss":
			# 3 lives (Terrence 2026-11-08): hop to the wrong rock, start to
			# sink, hop back, lose a heart, and roll the same guess again
			stone_from = -1
			hearts_owed = 1
			await _hop_along(out["from"], out["to"])
			await _slip_back(out["to"], out["from"], int(p["answer"]))
			# after her count: what hearts are (once), the last heart, and
			# the same guess again
			_again = true
			var hearts_now := run.hearts
			if not run.checkpoint():
				tutor.teach("T7", func() -> bool: return run.hearts == hearts_now)
			if run.hearts == 1:
				tutor.event("R2", func() -> bool: return run.hearts == 1)
		else:
			stone_from = -1
			await _hop_along(out["from"], out["to"])
			await _sink(out["to"], int(p["answer"]))
			await _count_settle()
			await _restart()
		await _count_settle()
		_hide_dice()
		_save_progress()


## A right answer's walk, rock by rock. Chests walked onto open on the way;
## the walk ends at the target, the goal, or a monster (fight, then the rest
## of the walk).
func _play_walk(w: Dictionary) -> void:
	var chest_gems := {}
	for c in w["chests"]:
		chest_gems[int(c["at"])] = int(c["gems"])
	# Bank the walk's gems and the run (chests now looted) in one write before
	# the walk plays, so leaving through the menu mid-walk can't open the same
	# chest twice on resume. The counter still climbs as each chest opens.
	if not chest_gems.is_empty():
		var total := int(w.get("gems", 0))
		Store.add(save, currency, total)
		gems_unshown += total
		_save_progress()
	var heart_spaces: Array = w.get("hearts", [])
	hearts_unshown = heart_spaces.size()
	revealed = -1
	var from: int = w["from"]
	for i in range(from + 1, int(w["to"]) + 1):
		revealed = -1
		await _hop(_space_x(i - 1), _space_x(i))
		Beeper.count(i - from)
		_say(str(i - from))
		if chest_gems.has(i):
			await _bounce()
			await _reveal(i)
			await _open_chest(i, chest_gems[i])
		if heart_spaces.has(i):
			await _bounce()
			# a heart stone: what it is (once), else her line for it
			if tutor.taught("T11"):
				tutor.event("R1")
			else:
				tutor.teach("T11", _walking)
			await _take_heart(i)
	await _bounce()
	match w["result"]:
		"monster":
			await _reveal(int(w["to"]))
			_say("Fight!")
			await _wait(0.5)
			await _fight()
		"hop":
			_cheer("Yes!")
			await _wait(0.3)


func _wait_for_roll() -> void:
	tray_waiting = true
	tray_gate.present(Time.get_ticks_msec())
	await rolled
	tray_waiting = false
	tray_gate.close()


## Add: two wood dice. Subtract: the first die wood, the one taken away red.
## Once they land each shows its numeral underneath, then the sign and "=".
func _roll_dice(p: Dictionary) -> void:
	Beeper.roll()
	_count_gen += 1
	_shown_problem = p
	if p.has("groups"):
		signed = false
		await fact_tray.roll(p)
		return
	op_sign = "+" if p["op"] == "add" else "-"
	op_alpha = 0.0
	var n: int = p["dice"].size()
	signs = str(p.get("signs", "+" + ("-" if p["op"] == "sub" else "+")))
	hidden_place = int(p.get("hidden", -1))
	hidden_total = int(p.get("total", 0))
	signed = bool(p.get("signed", false)) and hidden_place < 0
	result.clear()
	if signed:
		var green := 0
		for i in n:
			if signs[i] == "+":
				green += int(p["dice"][i])
		_signed_lay = ResultDice.row_layout(n, ResultDice.slots(green), TRAY.position.x, TRAY.end.x)
		result.position = Vector2(_signed_lay["res"], DICE_Y)
		result.place(_signed_lay["scale"], _signed_lay["gap"])
	var lay := tray_layout(n)
	for i in dice.size():
		var d: DieView = dice[i]
		d.visible = false
		if i >= n:
			continue
		d.slip = signs[i] == "-"
		d.pips = ("red" if d.slip else "green") if signed else ""
		d.position = Vector2(lay["xs"][i], DICE_Y)
		d.scale = Vector2(lay["scale"], lay["scale"])
		if i == hidden_place:
			continue  # face down: drawn as a "?" die by the HUD
		d.roll_to(p["dice"][i], 0.12 * i)
	var landed := false
	while not landed:
		landed = true
		for i in n:
			if i != hidden_place and not dice[i].face_on:
				landed = false
		await get_tree().process_frame
	for i in n:
		if i == hidden_place:
			continue
		if i == 0 and str(run.grade.get("dice", "")) == "first":
			# The first number is already counted. Red dots can take from it.
			dice[i].light_all()
			dice[i].set_cover("numeral")
			continue
		if LevelLook.dice_as_numbers(run.grade):
			# the numbers alone (Mushroom 1): the die written as its number,
			# a tap peeks at its dots
			dice[i].set_cover("numeral", 0.2)
			continue
		if LevelLook.dice_numbers(run.grade):
			dice[i].show_numeral()
		dice[i].countable = true
	await _tween_prop("op_alpha", 1.0, 0.2)


## Where the dice, signs, "=" and answer sit in the tray for n dice (plan 3.4,
## kept inside the tray, x 292 to 696). Two dice are today's layout.
func tray_layout(n: int) -> Dictionary:
	if signed and not _signed_lay.is_empty():
		# Level 2: the result dice after the "=" (ResultDice.row_layout)
		return _signed_lay.merged({"ans": _signed_lay["res"]})
	if n == 1:
		# one die (Lava 1, Phase 1): the die where the sign sits, then "= ?"
		return {"scale": 1.0, "xs": [OP_X], "ops": [], "eq": OP_X + 74.0, "ans": OP_X + 146.0, "font": 72}
	if n <= 2:
		return {"scale": 1.0, "xs": DICE_XS, "ops": [OP_X], "eq": EQ_X, "ans": ANSWER_X, "font": 72}
	var sc := 0.75 if n == 3 else 0.6
	var g := 144.0 * sc
	var x0 := 300.0 + 48.0 * sc + 2.0
	var xs := []
	var ops := []
	for i in n:
		xs.append(x0 + g * i)
		if i > 0:
			ops.append(x0 + g * (i - 0.5))
	var eq: float = xs[n - 1] + g * 0.51
	return {"scale": sc, "xs": xs, "ops": ops, "eq": eq, "ans": eq + 62.0 * sc + 6.0, "font": 56}


func _hide_dice() -> void:
	fact_tray.clear()
	_count_gen += 1
	answer_shown = -1
	result.clear()
	hidden_place = -1
	for d in dice:
		d.visible = false
		d.countable = false
	op_alpha = 0.0


func _save_progress() -> void:
	if run.phase == ScrollRun.CLEARED:
		SaveData.add_mark(save, run.area["id"], run.grade["id"])
		# through the door next: the boss (or what follows it), saved now
		# so closing the app at the door still leads on, not back to the start
		AreaFlow.enter(save, run.area, run.grade["id"], AreaFlow.next_stage(run.area, ""))
	else:
		save["run"] = run.to_save()
	SaveStore.write(save)


## A monster space: the fight screen covers the crossing until it ends. The
## fight draws from run.rng, so replays stay seeded. A loss starts the
## crossing again.
## A miniboss space (Terrence 2026-12-08: minibosses mid-crossing) is its
## duel: the world's rule, the level's own fight, 3 fresh hero hearts, and a
## loss is "Try again" on the spot, so it only ends in a win; the crossing's
## hearts are left as they were.
func _fight() -> void:
	_hide_dice()
	_ask("")
	var f := FightScreen.new()
	f.save = save
	var mid_duel := Monsters.is_miniboss(run.current_monster())
	f.golden = not mid_duel and GoldenMonster.appears(run.run_seed, run.attempt, run.pos)
	var fg: Dictionary = run.duel_fight() if mid_duel else run.fight_now()
	if mid_duel:
		f.in_crossing = true
		f.setup(run.rng, int(fg["grade"]), run.current_monster(), false, true, debug_on)
	else:
		f.setup(run.rng, int(fg["grade"]), run.current_monster(), false, false, debug_on, run.hearts)
	f.fight.set_math(fg)
	LevelLook.apply(f.fight, run.grade)
	await _fade_to(1.0)
	# The fight is opaque. Keep the fade above it but don't build or submit
	# the crossing's draw lists underneath it for the entire battle.
	_combat = f
	back.hide()
	world.hide()
	hud.hide()
	add_child(f)
	await _fade_to(0.0)
	var won: bool = await f.done
	debug_on = f.debug_on
	await _fade_to(1.0)
	f.queue_free()
	_combat = null
	back.show()
	world.show()
	hud.show()
	var at := run.pos
	var foe := run.current_monster()
	var out := run.resolve_fight(won, -1 if mid_duel else f.fight.hero_hearts, f.fight.took_damage)
	if won and mid_duel:
		_save_progress()
		PlayLog.event("checkpoint", {"pos": run.pos, "attempt": run.attempt})
		Beeper.play("checkpoint", -6.0)
		tutor.event("R4")
	if won and not debug_jump:
		# its card in the monster book, at this Level (the level's "num")
		Book.record(save, foe, int(run.grade.get("num", 1)))
		SaveStore.write(save)
	if out["restarted"]:
		PlayLog.event("restart", {"why": "fight_lost", "attempt": run.attempt})
		await _restart()
	else:
		beaten[at] = true
		await _fade_to(0.0)
		# the second monster of the crossing: she stops counting the pips
		# tapped (a line to say so only once one is recorded)
		if run.grade.get("move", {}).get("draw", "") != "fact" \
				and str(run.grade.get("dice", "")) not in ["first", "number_dots"] \
				and CountHelp.just_went_quiet(run.monsters_beaten()):
			tutor.event(CountHelp.COUNT_QUIET)
		await _happy()
		if out.has("walk"):
			_save_progress()
			await _play_walk(out["walk"])


## The crossing is done: a golden "GO!" arrow points at the door on the far
## shore, and tapping the door (or anywhere within about an inch of it) walks
## the dragon through it, on to the boss (main.gd leads on from there).
func _cleared() -> void:
	_save_progress()
	PlayLog.event("level_cleared", {"attempt": run.attempt, "gems": run.gems})
	cleared_banner = true
	_cheer("Yes!")
	# the far shore, the star for no heart lost, then the door
	tutor.event("C6" if run.hurt else "C7")
	await _wait(0.5)
	_cheer("Yes!")
	question = ""
	hud_choice.show_highlight = false
	hud_choice.present([exit_rect()])
	# the hand on the door's right, under the area's name (Ellwynn may stand
	# on its left)
	if not tutor.begin("T12", _door_screen_rect, "left", -1.0, true, Vector2(0, 40)):
		tutor.prompt("P6", func() -> bool: return hud_choice.active)
	await hud_choice.picked
	tutor.finish("T12")
	Beeper.good()
	await _hop(hero_x, _goal_x())
	await _fade_to(1.0)


## The door's tap area in screen (HUD) space, once the camera has settled.
## The door and the GO! arrow over it both lead on (Terrence 2026-11-12),
## plus about an inch all round.
func exit_rect() -> Rect2:
	var d := _door_rect().merge(_go_arrow_rect())
	var a := _to_screen(d.position, _cam_target())
	var b := _to_screen(d.end, _cam_target())
	return Rect2(a, b - a).grow(INCH)


## The door in world space: the frame and the arch over it.
func _door_rect() -> Rect2:
	return Rect2(_goal_x() - 50, FEET_Y - 200, 100, 200)


## The GO! arrow in world space, with its bob and dark edge (_draw_goal).
func _go_arrow_rect() -> Rect2:
	var tip := Vector2(_goal_x(), FEET_Y - 212.0)
	return Rect2(tip + Vector2(-88, -164), Vector2(176, 178))


func _goal_x() -> float:
	return _space_x(run.length()) + GOAL_DX


# --- animations ------------------------------------------------------------

## The dragon hops rock by rock, each hop counted, with a squash before the
## jump, a stretch on the way up and a small bounce on landing.
func _hop_along(from: int, to: int) -> void:
	revealed = -1
	for i in range(from + 1, to + 1):
		await _hop(_space_x(i - 1), _space_x(i))
		Beeper.count(i - from)
		_say(str(i - from))
	await _bounce()


func _hop(a: float, b: float) -> void:
	var arc := func(t: float) -> void:
		var e := clampf((t - 0.12) / 0.88, 0.0, 1.0)
		hero_x = lerpf(a, b, e)
		hero_lift = sin(e * PI) * 58.0
		if t < 0.12:
			hero_frame = "hop-squash"
		elif e < 0.35 or e > 0.8:
			hero_frame = "hop-stretch"
		else:
			hero_frame = "hop-air"
	await create_tween().tween_method(arc, 0.0, 1.0, HOP_S).finished
	Beeper.play("land", -8.0)
	hero_x = b
	hero_lift = 0.0


func _bounce() -> void:
	hero_frame = "hop-squash"
	await _wait(0.08)
	hero_frame = "hop-air"
	var up := func(t: float) -> void:
		hero_lift = sin(t * PI) * 12.0
	await create_tween().tween_method(up, 0.0, 1.0, 0.2).finished
	hero_lift = 0.0
	hero_frame = "hop-squash"
	await _wait(0.07)
	hero_frame = "idle-0"


## A right answer: the dragon jumps for joy on the spot (a few times on the
## crossing, Terrence 2026-11-07; twice after a fight).
func _happy(jumps := 2) -> void:
	Beeper.good()
	for k in jumps:
		hero_frame = "hop-squash"
		await _wait(0.06)
		hero_frame = "hop-stretch"
		var up := func(t: float) -> void:
			hero_lift = sin(t * PI) * 34.0
			hero_frame = "hop-air" if t > 0.25 and t < 0.75 else "hop-stretch"
		await create_tween().tween_method(up, 0.0, 1.0, 0.26).finished
		hero_lift = 0.0
	hero_frame = "hop-squash"
	await _wait(0.06)
	hero_frame = "idle-0"


## A wrong rock: it tips into the lava and the dragon sinks with a blorp.
## Ellwynn then says the right answer, cheerfully (Terrence 2026-11-07).
func _sink(space: int, answer := -1) -> void:
	sink_space = space
	Beeper.blorp()
	_say("Oops!")
	# a worried look first, then down it goes still looking worried
	await _tween_prop("worried", 1.0, 0.18)
	await _wait(0.35)
	if answer >= 0:
		_say_wrong(answer)
		# the sink line fits before the number, or isn't said
		Ellwynn.say_before_number("H1")
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "rock_sink", 1.0, 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "hero_sink", 1.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	await _wait(0.6)


## A wrong rock with hearts left: the rock dips and the dragon starts to sink,
## worried, then scrambles back to the rock it came from; a heart breaks.
func _slip_back(space: int, back_to: int, answer := -1) -> void:
	sink_space = space
	Beeper.blorp()
	_say("Oops!")
	await _tween_prop("worried", 1.0, 0.18)
	if answer >= 0:
		_say_wrong(answer)
		Ellwynn.say_before_number("H1")
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "rock_sink", 0.35, 0.45).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "hero_sink", 0.3, 0.5).set_ease(Tween.EASE_IN)
	await tw.finished
	await _wait(0.25)
	# the jump back pulls it out of the lava
	create_tween().tween_property(self, "hero_sink", 0.0, HOP_S * 0.5)
	await _hop(_space_x(space), _space_x(back_to))
	create_tween().tween_property(self, "rock_sink", 0.0, 0.3)
	await _bounce()
	worried = 0.0
	sink_space = -1
	# the heart swells and falls away
	heart_break = 0.0
	Beeper.tone(220.0, 0.15)
	await _tween_prop("heart_break", 1.0, 0.9)
	heart_break = -1.0
	hearts_owed = 0
	_say("Roll again!")
	await _wait(0.4)


## Restore cleared monster spaces as well as the camera and hero.
func _resume_position() -> void:
	beaten.clear()
	for at in range(1, run.pos + 1):
		if at < run.pos or run.phase != ScrollRun.AWAIT_FIGHT:
			if run.space_at(at).get("type") == "monster":
				beaten[at] = true
	_place_hero(run.pos)


func _restart() -> void:
	await _fade_to(1.0)
	_hide_dice()
	beaten.clear()
	hearts_unshown = 0
	hearts_owed = 0
	revealed = -1
	sink_space = -1
	rock_sink = 0.0
	hero_sink = 0.0
	worried = 0.0
	_resume_position()
	_save_progress()
	_say("Checkpoint!" if run.pos else "Again!")
	_again = false
	tutor.event("R5" if run.pos else "R3")
	await _fade_to(0.0)
	await _wait(0.5)


## Landing on an event rock: its marker gives way to what was hidden there.
func _reveal(space: int) -> void:
	revealed = space
	reveal = 0.0
	lid_open = false
	Beeper.tone(330.0, 0.08)
	Beeper.tone(495.0, 0.12)
	_gold_portrait = null
	if _event_at(space) == "monster" and not Monsters.is_miniboss(str(run.space_at(space)["monster"])) and GoldenMonster.appears(run.run_seed, run.attempt, space):
		_gold_portrait = GoldenMonster.portrait(_art(_monster_tex(str(run.space_at(space)["monster"]))))
		Beeper.play("golden_monster" if Beeper.has_sound("golden_monster") else "coin")
	await _tween_prop("reveal", 1.0, 0.35)
	await _wait(0.25)


## The chest's gems (2026-11-06, Terrence: "animate the gems a bit more"):
## each gem bursts out of the lid in turn, spinning, with sparkles, hangs and
## twinkles over the chest, then swoops up to the gem counter, which jumps and
## counts it as it lands.
func _open_chest(space: int, n: int) -> void:
	lid_open = true
	opening = space
	gem_count = n
	gem_fly = 0.0
	gems_landed = 0
	_cheer("+%d" % n)
	Beeper.tone(880.0, 0.08, -8.0)
	Ellwynn.chest_opened()
	tutor.teach("T8", _walking)
	var total := GEM_LAND + GEM_STAGGER * (n - 1) + 0.15
	while gem_fly < total:
		await get_tree().process_frame
		gem_fly += get_process_delta_time()
		var landed := 0
		for k in n:
			if gem_fly >= GEM_STAGGER * k + GEM_LAND:
				landed += 1
		while gems_landed < landed:
			gems_landed += 1
			gems_unshown = maxi(gems_unshown - 1, 0)
			gem_pop = 1.0
			Beeper.tone(1046.0 * pow(1.12, gems_landed - 1), 0.09, -10.0)
	opening = -1


## A heart stone: the heart over it pops, then flies up to the hearts row
## under the talk box, which gains it as it lands.
func _take_heart(space: int) -> void:
	revealed = space
	heart_from = _to_screen(Vector2(_space_x(space), MARKER_Y))
	heart_fly = 0.0
	_cheer("+1")
	Beeper.tone(660.0, 0.08)
	Beeper.tone(990.0, 0.14)
	await _tween_prop("heart_fly", 1.0, 0.9)
	heart_fly = -1.0
	hearts_unshown = maxi(hearts_unshown - 1, 0)
	Beeper.tone(1320.0, 0.1, -8.0)
	await _wait(0.2)


func _place_hero(space: int) -> void:
	hero_x = _space_x(space)
	hero_lift = 0.0
	hero_frame = "idle-0"
	cam_x = _cam_target()


func _fade_to(alpha: float) -> void:
	await _tween_prop("fade", alpha, 0.25)


func _tween_prop(prop: String, to: float, dur: float) -> void:
	await create_tween().tween_property(self, prop, to, dur).finished


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


# --- talk ------------------------------------------------------------------

func _ask(q: String) -> void:
	question = q
	_say(q)


func _say(text: String) -> void:
	bubble = text


func _cheer(text: String) -> void:
	_say(text)
	Beeper.good()


func _on_stone_selected(_i: int) -> void:
	Beeper.tone(523.0, 0.07)
	# the first turn: a stone is picked, now Go (never before: no answer shown)
	tutor.finish("T3")
	tutor.finish("T4")
	tutor.begin("T5", func() -> Rect2: return choice.go_rect() if offering else Rect2(), "left")


## A pip tapped (Terrence 2026-11-17): it lights, and Ellwynn counts it
## out loud; no beep and no number in the bubble. She says the running total
## of the pips lit on all the dice, not each die from one (Terrence
## 2026-12-13). Phase 2: she goes quiet once two monsters are beaten in this
## crossing (CountHelp); the pips still light.
func _on_pip_tapped(_count: int) -> void:
	# Red dots take away even when the level has no black result die.
	var v := DieView.lit_signed(dice)
	if signed:
		result.show_value(v)
	if v >= 0 and (str(run.grade.get("dice", "")) in ["first", "number_dots"] or CountHelp.counts_aloud(run.monsters_beaten())):
		Ellwynn.say_count(v)
		tutor.numbers(0.0, 0.9)
	# Finish emits step_done and queues the stone instructions immediately.
	# Put the first count ahead of them, after the spoken number.
	tutor.teach("T15", func() -> bool: return offering and _lit_pips() < 2, true)
	tutor.finish("T3")


func _lit_pips() -> int:
	var n := 0
	for d in dice:
		n += d.lit.count(true) if d.visible else 0
	return n


## The hero is on the way over the stones: not at the next question yet, and
## not in a fight. What a walk brings (gems, a heart) is told then or not at all.
func _walking() -> bool:
	return not offering and _combat == null


## After a wrong stone (Phase 2): Ellwynn counts on from the first die while
## its dots light up, or says the answer when the dice aren't a plain count
## (one die, a face-down die, mixed signs).
func _say_wrong(answer: int) -> void:
	var steps := []
	var p := _shown_problem
	if not p.has("groups") and hidden_place < 0 and not p.is_empty() and int(p.get("answer", -1)) == answer:
		steps = CountHelp.plan(p["dice"], signs)
	if signed and steps.is_empty():
		# no count to follow: the result die rolls to the answer
		result.show_value(answer, 1)
	Ellwynn.say_counting(steps, answer, _count_step.bind(_count_gen))
	tutor.numbers(Ellwynn.ANSWER_DELAY, 1.6 + Ellwynn.COUNT_STEP_S * steps.size())


## One step of her count: lights the first die whole, or the next pip.
## False once the dice it was for are gone, which stops the count.
func _count_step(st: Dictionary, gen: int) -> bool:
	if gen != _count_gen:
		return false
	if not st.has("n"):
		return true
	var i := int(st.get("die", -1))
	if i < 0 or i >= dice.size() or not is_instance_valid(dice[i]):
		return false
	var d: DieView = dice[i]
	if not d.visible or not d.face_on:
		return false
	if int(st.get("pip", -1)) < 0:
		# the count starts: her lights only, no taps over them
		for e in dice:
			if is_instance_valid(e):
				e.countable = false
				e.clear_lit()
		d.light_all()
	else:
		d.light_pip(int(st["pip"]))
	if signed:
		result.show_value(DieView.lit_signed(dice))
	return true


## Holds the crossing (at most COUNT_HOLD_S) until her count-on is done, so
## the dice she lights stay on screen. Her count runs on timers, so this
## ends the same with the sound off.
func _count_settle() -> void:
	var until := Time.get_ticks_msec() + int(Ellwynn.COUNT_HOLD_S * 1000.0)
	while Ellwynn.is_counting() and Time.get_ticks_msec() < until:
		await get_tree().process_frame


# --- Ellwynn's prompts and the taught first turn (Phase 3) -------------------

## The dice tray waits: the warm-up's end (once), then "Roll!" ("Roll again!"
## after a lost heart), or for a new child the taught Roll with a hand on it.
func _tray_voice() -> void:
	if not _w6_said and run.rolls > 0 and FirstTurn.warmup_done(run.stage(run.rolls - 1), run.stage(run.rolls)):
		_w6_said = true
		tutor.event("W6", func() -> bool: return tray_waiting or run.phase == ScrollRun.AWAIT_ROLL)
	var again := _again
	_again = false
	# the hand points up at the ROLL button
	if tutor.begin("T2", func() -> Rect2: return ROLL_BOX.grow(WorldFrame.overhang(world_id)) if tray_waiting or run.phase == ScrollRun.AWAIT_ROLL else Rect2(),
			"up", -1.0, false, Vector2(0, -50)):
		return
	tutor.prompt("P5" if again else "P3", func() -> bool: return run.phase == ScrollRun.AWAIT_ROLL)


## The stones light up: for a new child the taught step (the whole row
## glows, the hand runs along it and never rests on one stone), else a
## first-time math line once per child (two dice, the red die ...), else
## "Which rock is safe?" (the world's own word, WorldTheme stone_word).
func _stones_voice(p: Dictionary) -> void:
	# the hand runs along under the row, its finger just inside it
	if tutor.begin("T4", _row_rect, "sweep_up", -1.0, true, Vector2(0, -30)):
		return
	var still := func() -> bool: return offering and choice.chosen < 0
	for id in FirstTurn.new_math_cues(p, run.stage_now(), run.grade):
		if not tutor.taught(id) and (not FirstTurn.recording_only(id) or Ellwynn.has_line(id)):
			tutor.teach(id, still)
			return
	tutor.prompt("P4", still)


## A taught step was done (or ran its time): T3 leads on to the stones.
func _on_step_done(id: String) -> void:
	if id == "T3" and offering and choice.chosen < 0 and not _shown_problem.is_empty():
		_stones_voice(_shown_problem)


## The first die in the tray (screen space), while the stones are offered.
func _die_rect() -> Rect2:
	var d: DieView = dice[0]
	if not offering or not d.visible:
		return Rect2()
	var sz := 96.0 * d.scale.x
	return Rect2(d.position - Vector2(sz, sz) / 2.0, Vector2(sz, sz))


## The offered stones together, on screen.
func _row_rect() -> Rect2:
	if not offering:
		return Rect2()
	var rs := _stone_rects()
	if rs.is_empty():
		return Rect2()
	var r: Rect2 = rs[0]
	for x in rs:
		r = r.merge(x)
	# what shows of the row on the 4:3 tablet (x 120..840)
	var l := maxf(r.position.x, 124.0)
	var e := minf(r.end.x, 836.0)
	return Rect2(l, r.position.y, maxf(e - l, 0.0), r.size.y)


## The way out on the far shore, on screen (the door itself, not its tap area).
func _door_screen_rect() -> Rect2:
	if not hud_choice.active:
		return Rect2()
	var d := _door_rect()
	var a := _to_screen(d.position)
	var b := _to_screen(d.end)
	return Rect2(a, b - a)


# --- input -----------------------------------------------------------------

func needs_fast_frames() -> bool:
	if _combat != null:
		return fade > 0.0 or _combat.needs_fast_frames()
	return not (tray_waiting or choice.active or hud_choice.active) or absf(cam_x - _cam_target()) * zoom > 0.5


func _process(delta: float) -> void:
	_t += delta
	if debug_on:
		overlay.queue_redraw()
	if _combat != null:
		return
	cam_x = lerpf(cam_x, _cam_target(), minf(1.0, delta * 6.0))
	gem_pop = maxf(0.0, gem_pop - delta * 4.0)
	var x := -roundf(cam_x * zoom)
	if world.position.x != x:
		world.position.x = x
		back.position.x = x
		if offering and choice.active:
			choice.rects = _stone_rects()
			if choice.chosen >= 0:
				choice.queue_redraw()
	if hero_frame.begins_with("idle") or hero_frame == "blink":
		hero_frame = "idle-1" if fmod(_t, 1.2) > 0.6 else "idle-0"
		if _t > _blink_at:
			hero_frame = "blink"
			if _t > _blink_at + 0.15:
				_blink_at = _t + 2.5 + fmod(_t * 7.3, 2.0)
	if tray_waiting and Input.is_action_just_pressed("pick") and tray_gate.accepts(Time.get_ticks_msec()):
		rolled.emit()
	if Input.is_action_just_pressed("repeat") and question != "":
		_say(question)
		tutor.replay()
	if BuildInfo.test_tools() and Input.is_action_just_pressed("debug"):
		debug_on = not debug_on
	if BuildInfo.test_tools() and _corner_down_ms >= 0 and Time.get_ticks_msec() - _corner_down_ms > 1500:
		_corner_down_ms = -1
		debug_on = not debug_on
	back.queue_redraw()
	world.queue_redraw()
	hud.queue_redraw()


## The controller cursor (game/pad_cursor.gd): the Roll box is a target, and
## the hand jumps to it when a roll is wanted.
func pad_targets() -> Array:
	return [TRAY] if tray_waiting and _combat == null else []


func pad_focus() -> Rect2:
	return TRAY if tray_waiting and _combat == null else Rect2()


## The d-pad asked for a stone past the screen's edge: scrolls it to the
## middle, as a drag would. Returns how far the stones moved on screen.
func pad_reveal(r: Rect2) -> Vector2:
	if _combat != null or not offering or not _can_drag():
		return Vector2.ZERO
	var was := cam_x
	drag_off = clampf(drag_off + (r.get_center().x - 480.0) / zoom, _drag_min(), _drag_max())
	cam_x = _cam_target()
	dragged = true
	choice.rects = _stone_rects()
	return Vector2((was - cam_x) * zoom, 0)


func _unhandled_input(event: InputEvent) -> void:
	if _combat != null:
		return
	var press := Pointer.is_press(event)
	var release := Pointer.is_release(event)
	var drag := Pointer.is_drag(event)
	if not (press or release or drag):
		return
	var pos := Pointer.local_pos(self, event)
	if drag and offering and _can_drag():
		var rel: Vector2 = event.relative if "relative" in event else Vector2.ZERO
		drag_off = clampf(drag_off - rel.x / zoom, _drag_min(), _drag_max())
		cam_x = _cam_target()
		if absf(rel.x) > 0.0:
			dragged = true
		return
	if drag:
		if _tray_down and pos.distance_to(_tray_down_at) >= FLICK_PX:
			_tray_down = false
			rolled.emit()
		return
	if press:
		if tray_waiting and TRAY.has_point(pos) and tray_gate.accepts(Time.get_ticks_msec()):
			_tray_down = true
			_tray_down_at = pos
		elif BUBBLE.has_point(pos) and (question != "" or tray_waiting):
			# the talk box: the question again, and she says it again
			if not tray_waiting:
				_say(question)
			tutor.replay()
		elif BuildInfo.test_tools() and DEBUG_CORNER.has_point(pos):
			_corner_down_ms = Time.get_ticks_msec()
	else:
		if _tray_down and tray_waiting:
			_tray_down = false
			rolled.emit()
		_tray_down = false
		_corner_down_ms = -1


# --- layout ----------------------------------------------------------------

func _space_x(i: int) -> float:
	return SPACE0_X + step * i


## Long crossings run past the 5760 strip: the backdrop repeats.
func _world_w() -> float:
	return maxf(WORLD_W, _space_x(run.length()) + GOAL_DX + 960.0 / zoom + 400.0)


## Keeps the dragon near the left so the next rocks are on screen; a drag
## while the stones are offered moves on from there.
func _cam_target() -> float:
	var lo := 0.0 if zoom >= 1.0 else SPACE0_X - hero_screen_x / zoom
	return clampf(hero_x - hero_screen_x / zoom + drag_off, lo, _world_w() - 960.0 / zoom)


## World to screen, through the camera (and the half-size view).
func _to_screen(w: Vector2, cx := INF) -> Vector2:
	if cx == INF:
		cx = roundf(cam_x * zoom) / zoom
	return Vector2((w.x - cx) * zoom, w.y * zoom + world_y)


func _rock_rect(i: int) -> Rect2:
	return Rect2(_space_x(i) - 58, WATER_Y - 62, 116, 80)


## The offered stones' tap areas on screen: at half size a step wide and
## 86 tall, so text and touch stay full size.
func _stone_rects() -> Array:
	var out := []
	for i in stone_rects_world:
		var r := _rock_rect(i)
		if zoom >= 1.0:
			r.position.x -= roundf(cam_x)
			out.append(r)
			continue
		var c := _to_screen(r.get_center())
		var w := minf(step * zoom, 116.0)
		out.append(Rect2(c - Vector2(w / 2.0, 43.0), Vector2(w, 86.0)))
	return out


## The last offered stone runs past the visible right edge: drag to see it.
func _can_drag() -> bool:
	return offered > 0 and _space_x(run.pos + offered) > _drag_min_edge()


func _drag_min_edge() -> float:
	return hero_x - hero_screen_x / zoom + 800.0 / zoom


func _drag_min() -> float:
	return 0.0


## Far enough right that the last offered stone sits at screen x 780.
func _drag_max() -> float:
	return maxf(0.0, _space_x(run.pos + offered) - 780.0 / zoom - (hero_x - hero_screen_x / zoom))


# --- drawing ---------------------------------------------------------------

## The backdrop and its little moving details, in screen units (the layer
## scrolls with the stones). At half size the stones are drawn half size over
## it but the backdrop keeps its full 2x size, so it fills the screen from the
## top down and its water line (y 452) is where the stones sit.
func _draw_back() -> void:
	var view_l := roundf(cam_x * zoom) - 60.0
	var w := _world_w() * zoom + 1920.0
	if backdrop_tex == null:
		var strip: Texture2D = tex["strip"]
		var ss := bg_scale(strip)
		var sw := strip.get_width() * ss
		var k := -1
		while k * sw < w:
			# every other copy mirrored so the seam matches
			if (k + 2) % 2 == 0:
				back.draw_texture_rect(strip, Rect2(Vector2(k * sw, 0), strip.get_size() * ss), false)
			else:
				back.draw_set_transform(Vector2((k + 1) * sw, 0), 0.0, Vector2(-1, 1))
				back.draw_texture_rect(strip, Rect2(Vector2.ZERO, strip.get_size() * ss), false)
				back.draw_set_transform(Vector2.ZERO)
			k += 1
	else:
		# a seamless backdrop tile (320x180 at 3x or 480x270 at 2x), tiled along the crossing
		var bs := bg_scale(backdrop_tex)
		back.draw_set_transform(Vector2.ZERO, 0.0, Vector2(bs, bs))
		back.draw_texture_rect(backdrop_tex, Rect2(-1920 / bs, 0, w / bs, backdrop_tex.get_height()), true)
		back.draw_set_transform(Vector2.ZERO)
	if theme["glow"]:
		# a little shimmer on the lava
		var glow := 0.05 + 0.05 * sin(_t * 2.2)
		back.draw_rect(Rect2(-1920, 380, w, 160), Color(1.0, 0.7, 0.2, glow))
	# the world's little moving details (bubbles, glints, mist), behind
	# everything else so no stone, number or character is ever covered
	Ambient.crossing(back, str(run.area.get("world", WorldTheme.DEFAULT)), _t, view_l, view_l + 1080.0,
			str(theme["backdrop"]), -1920.0, 1.0)


func _draw_world() -> void:
	if theme.get("stars", false):
		_draw_stars()
	# Cull in world coordinates. Include the extra scenery on wide phones
	# and a full step of overhang for the widest rock, heart and number.
	var width := maxf(960.0, get_viewport_rect().size.x)
	var center := (roundf(cam_x * zoom) + 480.0) / zoom
	var view_l := center - width * 0.5 / zoom - step
	var view_r := center + width * 0.5 / zoom + step
	var first := maxi(1, floori((view_l - SPACE0_X) / step))
	var end := mini(run.length(), ceili((view_r - SPACE0_X) / step) + 1)
	# stalactites hanging from the top of the screen, scrolling with the stones
	if not ceiling_tex.is_empty():
		world.draw_set_transform(Vector2(0, -world_y / zoom))
		var spacing: float = theme["ceiling_step"]
		var start := SPACE0_X - spacing / 2.0
		var k := maxi(0, floori((view_l - start) / spacing) - 1)
		var x := start + k * spacing
		var limit := minf(view_r, _world_w())
		while x < limit:
			var ct: Texture2D = ceiling_tex[k % ceiling_tex.size()]
			world.draw_texture_rect(_art(ct), Rect2(Vector2(x, 0), _art_size(ct)), false)
			x += spacing
			k += 1
		# Keep the same drip emitters as the original 960-unit play area.
		var left := roundf(cam_x * zoom) / zoom - 60.0
		Ambient.ceiling_drips(world, _t, left, left + 960.0 / zoom + 120.0, theme["ceiling"], start, spacing, zoom)
		world.draw_set_transform(Vector2.ZERO)
	# the ledges at the start and the far shore
	var wall: Texture2D = tex["tile-wall-basalt"]
	var start_ledge := Rect2(-40 - (1200.0 if zoom < 1.0 else 0.0), FEET_Y, SPACE0_X + 56 + (1200.0 if zoom < 1.0 else 0.0), 200)
	var end_ledge := Rect2(_space_x(run.length()) - 56, FEET_Y, 1200, 200)
	for r in [start_ledge, end_ledge]:
		world.draw_texture_rect(wall, r, true, theme["ledge_tint"])
		world.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(0.45, 0.3, 0.5))
	if _goal_x() <= view_r:
		_draw_goal(Vector2(_goal_x(), FEET_Y))
	# rocks
	for i in range(first, end):
		var rock: Texture2D = stone_tex[i % stone_tex.size()]
		var p := Vector2(_space_x(i) - rock.get_width() / 2.0, WATER_Y - float(theme["waterline"]))
		if theme["stone_top"]:
			p.y = FEET_Y - 4.0  # a stalagmite: the hero stands on its top
		if i == sink_space:
			var depth: float = theme["sink_depth"]
			if theme["stone_top"]:
				# the stalagmite cracks and collapses into the dark
				p.x += sin(_t * 60.0) * 3.0 * minf(1.0, rock_sink * 4.0)
				p.y += rock_sink * depth
				_draw_clipped(rock, p, 560.0, 1.0 - rock_sink * 0.3)
			else:
				p.y += rock_sink * depth
				_draw_clipped(rock, p, WATER_Y + 12.0, 1.0 - rock_sink * 0.5)
		else:
			world.draw_texture_rect(_art(rock), Rect2(p, _art_size(rock)), false)
	# markers on event rocks not reached yet
	for i in range(first, end):
		var kind := _event_at(i)
		if kind == "" or i == revealed or not MARKERS_AHEAD or i == sink_space:
			continue
		var bob := sin(_t * 2.5 + i * 0.7) * 3.0
		if kind == "heart":
			# a heart floats over a heart stone (2x, whole pixels), gently pulsing
			var hs := HEART_TEX.get_size() * STONE_HEART_SCALE * (1.0 if fmod(_t, 1.2) > 0.15 else 1.125)
			world.draw_texture_rect(HEART_TEX, Rect2(Vector2(_space_x(i), MARKER_Y + bob) - hs / 2.0, hs), false)
			continue
		var m: Texture2D = tex["marker-treasure" if kind == "chest" else "marker-enemy"]
		var ms := m.get_size() * MARKER_SCALE
		world.draw_texture_rect(m, Rect2(Vector2(_space_x(i), MARKER_Y + bob) - ms / 2.0, ms), false)
	_draw_stone_numbers(view_l, view_r)
	# the dragon
	_draw_hero()
	# the monster on the rock just reached, beside the dragon and facing it
	if revealed >= 0 and _event_at(revealed) == "monster":
		var s := run.space_at(revealed)
		var t: Texture2D = _monster_tex(str(s["monster"]))
		var size: Vector2 = _art_size(t) * Look.CHAR_PX * _pop()
		var breathe := sin(_t * 2.0) * 2.0
		var c := Vector2(_space_x(revealed) + 84, FEET_Y + 6)
		# most art faces right; a negative width mirrors it to face the dragon
		# (WorldTheme.FACES_LEFT are drawn as they are, in the same place)
		var sprite := _art(t)
		var flip := WorldTheme.face_left_sign(str(s["monster"]), sprite != t)
		var portrait := _gold_portrait if _gold_portrait != null else sprite
		world.draw_texture_rect(portrait, Rect2(c + Vector2(size.x / 2, -size.y - breathe), Vector2(size.x * flip, size.y + breathe)), false)
		# its name underneath, on the world's plate
		# (the mirrored rect lands one width right of c, so its middle is c.x + size.x)
		_draw_name(ContentPack.enemy_name(str(s["monster"]), Monsters.name_of(str(s["monster"]))), Vector2(c.x + size.x, NAME_Y), reveal)
	# the chest on the rock just reached, in front of the dragon so it stays in view
	if revealed >= 0 and run.space_at(revealed).get("type") == "chest":
		var t: Texture2D = tex["chest-open" if lid_open else "chest-closed"]
		var size := _art_size(t) * CHEST_SCALE * _pop()
		var c := Vector2(_space_x(revealed) + 46, FEET_Y + 6)
		world.draw_texture_rect(_art(t), Rect2(c - Vector2(size.x / 2, size.y), size), false)
	# (the gems flying out of an opened chest are drawn on the HUD, _draw_chest_gems)


## Space: small stars twinkling over the sky, only the ones in view (their
## places come from a hash of the cell, so they stay put as the view scrolls).
func _draw_stars() -> void:
	var top := -world_y / zoom if zoom < 1.0 else 0.0
	var x0 := cam_x - 40.0
	var x1 := cam_x + 960.0 / zoom + 40.0
	var cell := 96.0
	for cx in range(int(floorf(x0 / cell)), int(ceilf(x1 / cell))):
		for cy in range(int(floorf(top / cell)), 4):
			var h := absi(hash(Vector2i(cx, cy)))
			var p := Vector2((cx + (h % 97) / 97.0) * cell, (cy + ((h / 97) % 89) / 89.0) * cell)
			var tw := 0.5 + 0.5 * sin(_t * (1.2 + (h % 7) * 0.35) + (h % 31))
			var r := (2.0 if h % 5 == 0 else 1.0) / zoom * (0.75 if zoom < 1.0 else 1.0)
			var col := Color(1.0, 0.94, 0.66, 0.25 + 0.65 * tw)
			world.draw_rect(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), col)
			if h % 11 == 0:
				# a few bigger ones glint in a small cross
				world.draw_rect(Rect2(p - Vector2(r * 3.0, r * 0.5), Vector2(r * 6.0, r)), Color(col, col.a * tw))
				world.draw_rect(Rect2(p - Vector2(r * 0.5, r * 3.0), Vector2(r, r * 6.0)), Color(col, col.a * tw))


## The numbers on the rocks ahead: how many spaces away each one is, drawn
## like the numerals on the fight shields (dark with a light outline).
## On a "track" level (Space) each star stone shows its place on the track
## instead, and so does the stone the hero stands on: "I'm on 23, the dice
## make 7, which stone is 30?"
func _draw_stone_numbers(view_l: float, view_r: float) -> void:
	if stone_from < 0:
		return
	var font := ThemeDB.fallback_font
	var track := bool(run.stage_now().get("track", run.grade.get("track", false)))
	# every stone that can be on screen gets its number, also while the
	# warm-up asks smaller sums (Terrence 2026-11-17: none missing at Level 1)
	var most := maxi(run.max_answer_now(), int(run.grade.get("move", {}).get("max_answer", 0)))
	var m := mini(most, run.length() - stone_from)
	var rails_on := bool(run.stage_now().get("rails", false))
	# at half size the numbers stay big on screen (font 40)
	var k := 1.0 if zoom >= 1.0 else 40.0 / 48.0 / zoom
	for d in range(0 if track and stone_from > 0 else 1, m + 1):
		var i := stone_from + d
		if i == sink_space or _space_x(i) < view_l or _space_x(i) > view_r:
			continue
		var shore := i >= run.length()
		# no gold ring, gold ink or bigger text on 5, 10, 15 (or 10, 20, 30 on
		# a track) in any world: every number looks the same (Terrence
		# 2026-12-09). Rail levels still number every 5th stop, plainly.
		var label := str(d)
		var marker := d % 5 == 0
		if track:
			label = str(i)
			marker = i % 10 == 0
		if rails_on and not (d == 1 or marker or shore):
			continue  # a blank rail stop: count on from 1, 5, 10, 15
		var c := Vector2(_space_x(i), STONE_NUM_Y)
		if shore:
			c.y = FEET_Y + 40.0  # the far shore: on the ledge face
		var fs := int(48.0 * k)
		if track:
			# under the star stone (the hero covers its top), smaller past 99
			c.y = FEET_Y + 78.0 if not shore else c.y
			# two digits side by side at 60 a step: a little smaller
			fs = int(48.0 * k * (0.84 if label.length() == 2 else 1.0))
			if label.length() > 2:
				fs = int(48.0 * k * 0.6)
			if d == 0:
				fs = int(fs * 0.85)
		var w := 100.0 * k * 1.4
		var at := c + Vector2(-w / 2.0, fs * 0.36)
		var ink := Color(0.08, 0.06, 0.05)
		var rim := Color(1, 0.95, 0.85)
		if track and d == 0:
			# the hero's own stone: gold, so "I'm on 23" reads at a glance
			ink = Color(0.25, 0.14, 0.0)
			rim = Color(1.0, 0.85, 0.3)
		world.draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, w, fs, int(6 * k), rim)
		world.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, w, fs, ink)


func _draw_name(text: String, center: Vector2, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var font := ThemeDB.fallback_font
	var k := 1.0 / zoom  # the same size on screen at half size
	var fs := int(22 * k)
	var w := maxf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 32.0 * k, WorldFrame.min_width(world_id, k))
	var box := Rect2(center.x - w / 2.0, center.y, w, maxf(36 * k, WorldFrame.min_height(world_id, k)))
	# the world's pixel-art frame (Terrence 2026-12-21), the fire box if none
	if not WorldFrame.draw(world, box, world_id, k):
		RoundBox.fire(world, box, _t, 12.0 * k)
	var at := box.position + Vector2(0, box.size.y / 2.0 + fs * 0.36)
	world.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, int(6 * k), DARK)
	world.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, INK)


## "chest", "monster" or "heart" while that space still holds something, else "".
## An opened chest is empty for good; a beaten monster is gone this attempt.
func _event_at(i: int) -> String:
	var s := run.space_at(i)
	match s.get("type", ""):
		"chest":
			return "" if run.is_looted(i) and i != revealed else "chest"
		"monster":
			return "" if beaten.has(i) else "monster"
		"heart":
			return "" if run.is_heart_taken(i) else "heart"
	return ""


## The pop-in scale of a revealed chest or monster, with a little overshoot.
func _pop() -> float:
	return lerpf(0.3, 1.0, reveal) + 0.15 * sin(reveal * PI)


func _draw_hero() -> void:
	var t: Texture2D = tex["hero"]
	var falls: bool = theme["stone_top"]  # no water: the dragon drops with the stalagmite
	var feet := Vector2(hero_x, FEET_Y - hero_lift + hero_sink * (theme["sink_depth"] if falls else 120.0))
	if _t - _big_roll_at < 0.45 and hero_lift == 0.0 and hero_sink == 0.0:
		feet.y -= 20.0 * sin(PI * (_t - _big_roll_at) / 0.45)
	var pos := feet - Vector2(t.get_width() / 2.0, t.get_height())
	var line := 600.0 if falls else WATER_Y - 4.0
	if hero_sink > 0.0:
		_draw_clipped(t, pos, line, 1.0, PALE)
		_draw_worried(pos, line)
		# bubbles where it went under
		for k in (0 if falls else 4):
			var ph := fmod(_t * 1.7 + k * 0.27, 1.0)
			world.draw_circle(Vector2(hero_x - 30 + k * 20, WATER_Y - 6 - ph * 22.0), 5.0 * (1.0 - ph) + 1.0,
					Color(theme.get("bubble", Color(1.0, 0.85, 0.4)), (1.0 - ph) * minf(1.0, hero_sink * 3.0)))
	else:
		world.draw_circle(Vector2(hero_x, FEET_Y + 2), 30.0 - hero_lift * 0.25, Color(0, 0, 0, 0.25))
		HeroFlair.draw(world, feet, t.get_size(), _t)
		# squash, stretch and tilt about the feet
		var pose: Array = HERO_POSE.get(hero_frame, HERO_POSE["idle-0"])
		world.draw_set_transform(feet, pose[2], Vector2(pose[0], pose[1]))
		var shake := Vector2(sin(_t * 40.0) * 2.0 * worried, 0)
		if _small() and tex["hero-half"] != t:
			var hs: Vector2 = tex["hero-half"].get_size() * 2.0
			world.draw_texture_rect(tex["hero-half"], Rect2(Vector2(-hs.x / 2.0, -hs.y) + shake, hs), false, Color.WHITE.lerp(PALE, worried))
		else:
			world.draw_texture(t, Vector2(-t.get_width() / 2.0, -t.get_height()) + shake, Color.WHITE.lerp(PALE, worried))
		world.draw_set_transform(Vector2.ZERO)
		# the Level topper bobbing over the head, riding the squash and stretch
		HeadTopper.draw(world, (feet + Vector2(shake.x, -t.get_height() * pose[1])).round(), _t)
		if worried > 0.0:
			_draw_worried(pos + shake, INF)


## The worried face, drawn over the sprite in its own pixels (107 x 111 since
## the 2026-12-21 redraw, the big eye at about x 50..70, y 27..48): a brow raised toward the snout and
## sweat drops, with a tremble and a pale tint. Only what is above line_y shows.
func _draw_worried(top_left: Vector2, line_y: float) -> void:
	var a := worried
	var ink := Color(0.12, 0.1, 0.16, a)
	# the brow, just over the eye: low at the outer end, steeply up toward the
	# snout (worried, not cross). Only the dragon's eye is known; other store
	# heroes just sweat.
	for k in (8 if Look.is_default_hero() else 0):
		var p := top_left + Vector2(47 + k * 3.0, 25 - k * 1.4)
		if p.y < line_y:
			world.draw_rect(Rect2(p.round(), Vector2(5, 5)), ink)
	# two sweat drops by the head, sliding down
	for j in 2:
		var drop := top_left + Vector2(18 - j * 10, 8 + j * 14 + fmod(_t * 12.0 + j * 4.0, 10.0))
		if drop.y + 12 >= line_y:
			continue
		var blue := Color(0.6, 0.88, 1.0, a)
		world.draw_circle(drop + Vector2(0, 7), 6.0, blue)
		world.draw_colored_polygon(PackedVector2Array([drop + Vector2(-5.5, 6), drop + Vector2(0, -5), drop + Vector2(5.5, 6)]), blue)
		world.draw_rect(Rect2(drop + Vector2(-3, 5), Vector2(2, 2)), Color(1, 1, 1, a))


## Draws only the part of a sprite above the lava line, so it sinks into it.
func _draw_clipped(t: Texture2D, pos: Vector2, line_y: float, alpha: float, tint := Color.WHITE) -> void:
	var src := t
	if _small():
		src = tex["hero-half"] if t == tex["hero"] else HalfArt.of(t)
	var size := src.get_size() * 2.0 if src != t else t.get_size()
	var h := clampf(line_y - pos.y, 0.0, size.y)
	if h <= 0.0:
		return
	var k := src.get_size().y / size.y
	world.draw_texture_rect_region(src, Rect2(pos, Vector2(size.x, h)), Rect2(0, 0, src.get_width(), h * k),
			Color(tint, alpha))


func _draw_goal(base: Vector2) -> void:
	# a glowing way out on the far shore
	world.draw_rect(Rect2(base + Vector2(-50, -150), Vector2(100, 150)), Color(0.12, 0.07, 0.12))
	world.draw_arc(base + Vector2(0, -150), 50.0, PI, TAU, 24, Color(0.12, 0.07, 0.12), 20.0)
	var pulse := 0.6 + 0.4 * sin(_t * 3.0)
	world.draw_rect(Rect2(base + Vector2(-38, -140), Vector2(76, 140)), Color(1.0, 0.85, 0.4, 0.35 * pulse))
	world.draw_circle(base + Vector2(0, -170), 14.0, Color(1.0, 0.85, 0.3, pulse))
	if cleared_banner:
		_draw_go_arrow(base + Vector2(0, -212 + 8.0 * sin(_t * 4.0)))


## A golden arrow pointing down at the door, with "GO!" on it. tip is the
## arrow's point.
func _draw_go_arrow(tip: Vector2) -> void:
	var gold := Color(1.0, 0.8, 0.22)
	var light := Color(1.0, 0.94, 0.55)
	var edge := Color(0.42, 0.24, 0.05)
	var pts := PackedVector2Array([
		tip + Vector2(-58, -70), tip + Vector2(-82, -70), tip,
		tip + Vector2(82, -70), tip + Vector2(58, -70),
		tip + Vector2(58, -150), tip + Vector2(-58, -150),
	])
	# a dark edge, the gold body, then a shine down the left side
	world.draw_colored_polygon(_grow_poly(pts, 6.0), edge)
	world.draw_colored_polygon(pts, gold)
	world.draw_colored_polygon(PackedVector2Array([tip + Vector2(-50, -142), tip + Vector2(-34, -142),
			tip + Vector2(-34, -78), tip + Vector2(-50, -78)]), Color(light, 0.8))
	var font := ThemeDB.fallback_font
	var at := tip + Vector2(-58, -92)
	world.draw_string_outline(font, at, "GO!", HORIZONTAL_ALIGNMENT_CENTER, 116, 44, 6, light)
	world.draw_string(font, at, "GO!", HORIZONTAL_ALIGNMENT_CENTER, 116, 44, edge)


## The polygon pushed out from its middle by about px (for a simple outline).
func _grow_poly(pts: PackedVector2Array, px: float) -> PackedVector2Array:
	var grown := Geometry2D.offset_polygon(pts, px)
	return grown[0] if grown.size() > 0 else pts


## The ROLL button while the dice wait (Terrence 2026-12-22: "the hovering
## ROLL ui element ... needs to totally replace the panel for the roll, not
## hover above it. Panel needs to go, replaced by a panel of the nine slice
## background from the world, the ROLL element can stay the same size").
## No dice tray and no dimmed dice behind it any more: one world-frame
## panel, the size the 2:1 ROLL badge was, with ROLL written on it. It does
## not bob. A world with no frame keeps the dice skin's own badge.
## ROLL_BOX is where the word sits; the frame's border hangs outside it.
const ROLL_BOX := Rect2(398, 102, 192, 72)
const ROLL_FONT := 56


func _draw_roll_button(font: Font) -> void:
	if not WorldFrame.draw(hud, ROLL_BOX, world_id, 1.0, 1.0):
		DiceSkins.draw_roll_badge(hud, Look.dice_id, TRAY.get_center(), 2)
		return
	var at := Vector2(ROLL_BOX.position.x, ROLL_BOX.get_center().y + ROLL_FONT * 0.36).round()
	hud.draw_string_outline(font, at, "ROLL", HORIZONTAL_ALIGNMENT_CENTER, ROLL_BOX.size.x, ROLL_FONT, 10, DARK)
	hud.draw_string(font, at, "ROLL", HORIZONTAL_ALIGNMENT_CENTER, ROLL_BOX.size.x, ROLL_FONT, INK)


## Short words sit on one big line; a longer question wraps onto two.
## Hidden while the dice wait to be rolled: the big dice box with "Roll" is
## the only box until then (Terrence, 2026-11-07).
func _draw_bubble(font: Font) -> void:
	if bubble == "" or tray_waiting:
		return
	# the world's frame, see-through like before (Terrence 2026-12-22: the
	# world frames on every box)
	if not WorldFrame.draw(hud, BUBBLE, world_id, 1.0, 0.6):
		RoundBox.glass(hud, BUBBLE, theme["panel_rim"], 18.0, Color(RoundBox.GLASS, 0.6))
	var w := BUBBLE.size.x - 8.0
	var line := bubble.replace("\n", " ")  # one line in the long box
	if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, BUBBLE_FONT).x <= w:
		var at := BUBBLE.position + Vector2(4, BUBBLE.size.y / 2.0 + BUBBLE_FONT * 0.36)
		hud.draw_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, w, BUBBLE_FONT, 7, DARK)
		hud.draw_string(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, w, BUBBLE_FONT, INK)
		return
	var lines := font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, w, BUBBLE_FONT_SMALL).y
	var top := BUBBLE.position.y + (BUBBLE.size.y - lines) / 2.0 + font.get_ascent(BUBBLE_FONT_SMALL)
	var at := Vector2(BUBBLE.position.x + 4, top)
	hud.draw_multiline_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, w, BUBBLE_FONT_SMALL, 3, 7, DARK)
	hud.draw_multiline_string(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, w, BUBBLE_FONT_SMALL, 3, INK)


func _draw_hud() -> void:
	var font := ThemeDB.fallback_font
	if cleared_banner:
		_draw_cleared(font)
		return
	# dice tray: see-through over the world (Terrence 2026-12-13); while the
	# dice wait, the world-frame ROLL button stands in its place instead
	if tray_waiting:
		_draw_roll_button(font)
	elif not WorldFrame.draw(hud, TRAY, world_id, 1.0, 0.5):
		RoundBox.glass(hud, TRAY, theme["panel_rim"], 18.0)
	if hidden_place >= 0 and not dice[hidden_place].visible and signs.length() > hidden_place:
		_draw_hidden_die(font)
	if op_alpha > 0.0:
		# plus or minus between the dice, coloured and gently pulsing, then "="
		var lay := tray_layout(signs.length())
		var fs: int = lay["font"]
		for k in lay["ops"].size():
			var sg := "+" if signs[k + 1] == "+" else "-"
			DiceDraw.draw_op(hud, Vector2(lay["ops"][k], DICE_Y), sg, 44.0 * lay["scale"], _t, op_alpha)
		var eq := Color(INK, op_alpha)
		var eq_x: float = lay["eq"]
		hud.draw_string_outline(font, Vector2(eq_x - 40, DICE_Y + fs * 0.3), "=", HORIZONTAL_ALIGNMENT_CENTER, 80, fs, 8, Color(DARK, op_alpha))
		hud.draw_string(font, Vector2(eq_x - 40, DICE_Y + fs * 0.3), "=", HORIZONTAL_ALIGNMENT_CENTER, 80, fs, eq)
		# then the answer: a faint "?" until a stone is picked; with a
		# face-down die the total is known and the die is the question
		var ans := "?" if answer_shown < 0 else str(answer_shown)
		var col := Color(INK, op_alpha * 0.45)
		if hidden_place >= 0:
			ans = str(hidden_total)
			col = eq
		elif answer_shown >= 0:
			col = RIGHT_GREEN if answer_right else WRONG_RED
		var ans_x: float = lay["ans"]
		var ans_y := DICE_Y + fs * 0.36
		if signed and result.value > 0:
			# the black result die holds the place: no "?", and the stone
			# picked is written under it, like the numbers under the dice
			if answer_shown < 0:
				ans = ""
			ans_x += result.middle_x()
			fs = int(clampf(46.0 * float(lay["scale"]), 24.0, 40.0))
			ans_y = DICE_Y + 82.0 * float(lay["scale"])
		if ans != "":
			hud.draw_string_outline(font, Vector2(ans_x - 40, ans_y), ans, HORIZONTAL_ALIGNMENT_CENTER, 80, fs, 8,
					Color(DARK, op_alpha))
			hud.draw_string(font, Vector2(ans_x - 40, ans_y), ans, HORIZONTAL_ALIGNMENT_CENTER, 80, fs, col)
	_draw_bubble(font)
	_draw_drag_arrows()
	_draw_hearts()
	_draw_gems(font)
	_draw_chest_gems()
	# progress along the crossing: a plain bar that fills as the hero goes
	# (Terrence 2026-12-13: no dots for monsters, chests or hearts)
	var n := run.length()
	RoundBox.fill(hud, BAR.grow(3), Color(0.1, 0.05, 0.1, 0.8), 8.0)
	if run.pos > 0:
		RoundBox.fill(hud, Rect2(BAR.position, Vector2(BAR.size.x * minf(1.0, float(run.pos) / n), BAR.size.y)),
				Color(0.4, 0.85, 0.65), 5.0)
	var checkpoint := run.checkpoint()
	if checkpoint:
		var foot := Vector2(BAR.position.x + BAR.size.x * checkpoint / n, BAR.end.y)
		hud.draw_line(foot, foot + Vector2(0, -34), DARK, 6)
		hud.draw_line(foot, foot + Vector2(0, -34), Color.WHITE, 3)
		hud.draw_colored_polygon(PackedVector2Array([foot + Vector2(0, -34),
				foot + Vector2(22, -26), foot + Vector2(0, -18)]), Color("#ffcf48"))

## The face-down die (Bog, plan 3.4): a die-sized tile with a "?", red when
## it is a take-away die; it turns over once the right stone is picked.
func _draw_hidden_die(font: Font) -> void:
	var lay := tray_layout(signs.length())
	var sz: float = 96.0 * lay["scale"]
	var c := Vector2(lay["xs"][hidden_place], DICE_Y)
	var r := Rect2(c - Vector2(sz, sz) / 2.0, Vector2(sz, sz))
	var red := signs[hidden_place] == "-"
	var wob := sin(_t * 3.0) * 2.0
	r.position.y += wob
	RoundBox.fill(hud, r.grow(4), DARK, sz * 0.2)
	RoundBox.fill(hud, r, Color(0.75, 0.2, 0.18) if red else Color(0.55, 0.38, 0.22), sz * 0.18)
	RoundBox.fill(hud, r.grow(-sz * 0.1), Color(0.62, 0.25, 0.22) if red else Color(0.64, 0.46, 0.28), sz * 0.14)
	var fs := int(sz * 0.7)
	var at := Vector2(r.position.x, r.get_center().y + fs * 0.36)
	hud.draw_string_outline(font, at, "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 8, DARK)
	hud.draw_string(font, at, "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, INK)


## While stones are off to the right: a soft chevron at the right edge; after
## a drag, a back chevron at the left while the hero is off screen.
func _draw_drag_arrows() -> void:
	if not offering or not _can_drag():
		return
	var a := 0.55 + 0.35 * sin(_t * 4.0)
	var last_x := _to_screen(Vector2(_space_x(run.pos + offered), 0)).x
	if last_x > 812.0:
		_chevron(Vector2(822, 498), 1.0, a * (0.5 if dragged else 1.0))
	if _to_screen(Vector2(hero_x, 0)).x < 128.0:
		_chevron(Vector2(138, 498), -1.0, a)


func _chevron(c: Vector2, dir: float, a: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-10 * dir, -18), c + Vector2(10 * dir, 0), c + Vector2(-10 * dir, 18)])
	hud.draw_polyline(pts, Color(DARK, a), 12.0)
	hud.draw_polyline(pts, Color(1.0, 0.92, 0.3, a), 6.0)


## The hero's hearts under the talk box, and a picked-up heart flying to them.
func _draw_hearts() -> void:
	var have := run.hearts - hearts_unshown + hearts_owed
	var slots := maxi(ScrollRun.HERO_HEARTS, run.hearts + hearts_owed)
	for i in slots:
		var c := HEARTS_AT + Vector2(HEART_GAP * i, 0)
		var full := i < have
		if heart_break >= 0.0 and i == have - 1:
			full = false  # drawn breaking below
		var hs := HEART_TEX.get_size() * HUD_HEART_SCALE
		hud.draw_texture_rect(HEART_TEX if full else HEART_EMPTY_TEX, Rect2(c - hs / 2.0, hs), false)
	if heart_break >= 0.0 and have > 0:
		var c := HEARTS_AT + Vector2(HEART_GAP * (have - 1), 0)
		var q := heart_break
		var k := (2.0 if q < 0.15 else 3.0) * HUD_HEART_SCALE
		var shake := roundf(sin(q * 90.0) * 3.0) if q < 0.5 else 0.0
		var drop := 0.0 if q < 0.5 else roundf((q - 0.5) * (q - 0.5) * 480.0)
		var a := 1.0 if q < 0.5 else 1.0 - (q - 0.5) * 2.0
		var hs := HEART_TEX.get_size() * k
		var at := Vector2(c.x + shake, maxf(c.y, hs.y / 2.0 + 4.0) + drop)
		hud.draw_texture_rect(HEART_TEX, Rect2(at - hs / 2.0, hs), false, Color(1, 1, 1, a))
	if heart_fly >= 0.0:
		var to := HEARTS_AT + Vector2(HEART_GAP * have, 0)
		var q := heart_fly
		var p := heart_from.lerp(to, q * q) + Vector2(0, -sin(q * PI) * 90.0)
		var k := STONE_HEART_SCALE if q < 0.7 else HUD_HEART_SCALE
		var hs := HEART_TEX.get_size() * k
		hud.draw_texture_rect(HEART_TEX, Rect2(p.round() - hs / 2.0, hs), false)


## The crossing done (Terrence 2026-12-13): "Yay!" and "You made it
## across the Lava Caves" (the world's name) in a box to the right of the
## door, and the gems. The door itself is the way out.
func _draw_cleared(font: Font) -> void:
	var box := Rect2(496, 176, 336, 150)  # inside the 4:3 view (x 120..840)
	if not WorldFrame.draw(hud, box, world_id, 1.0, 0.9):
		RoundBox.fill(hud, box, Color(0.1, 0.05, 0.1, 0.85), 24.0)
	hud.draw_string_outline(font, box.position + Vector2(0, 56), "Yay!", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 44, 7, DARK)
	hud.draw_string(font, box.position + Vector2(0, 56), "Yay!", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 44, INK)
	var gold := Color(1.0, 0.85, 0.3)
	hud.draw_string(font, box.position + Vector2(0, 98), "You made it across", HORIZONTAL_ALIGNMENT_CENTER,
			box.size.x, 28, gold)
	hud.draw_string(font, box.position + Vector2(0, 132), across_name(run.area), HORIZONTAL_ALIGNMENT_CENTER,
			box.size.x, 28, gold)
	_draw_gems(font)


## What the cleared box says the hero crossed: "the" and the world's name
## from the area's name ("Lava Caves: the crossing" -> "the Lava Caves",
## "The Bog: ..." -> "the Bog"); Space has no "the".
static func across_name(area: Dictionary) -> String:
	var world := String(area.get("name", "")).get_slice(":", 0).strip_edges()
	if world.begins_with("The "):
		world = world.substr(4)
	if world == "Space" or world.is_empty():
		return world
	return "the " + world


## The gem count just left of the menu button in the top right corner; a
## longer number grows to the left.
func _draw_gems(font: Font) -> void:
	var gem: Texture2D = tex["gem"]
	var text := str(Store.balance(save, currency) - gems_unshown)
	var right := GameMenu.button_rect(get_viewport()).position.x - 8.0
	var x := right - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, GEMS_FONT).x
	gem_icon = Vector2(x - 46, GEMS_Y) + Vector2(20, 20)
	# a little jump as each chest gem lands
	var j := 1.0 + 0.35 * gem_pop
	var size := gem.get_size() * gem_scale * j
	hud.draw_texture_rect(gem, Rect2(gem_icon - size / 2.0 - Vector2(0, 6.0 * gem_pop), size), false)
	var lift := Vector2(0, -6.0 * gem_pop)
	hud.draw_string_outline(font, Vector2(x, GEMS_Y + 30) + lift, text, HORIZONTAL_ALIGNMENT_LEFT, -1, GEMS_FONT, 6, DARK)
	hud.draw_string(font, Vector2(x, GEMS_Y + 30) + lift, text, HORIZONTAL_ALIGNMENT_LEFT, -1, GEMS_FONT,
			INK.lerp(Color(1.0, 0.85, 0.3), gem_pop))


## The open chest's gems, in screen space so they can fly up to the counter.
## Per gem (local time u, each starting GEM_STAGGER after the one before): a
## burst up out of the lid with a spin and a pop (to GEM_HANG), a twinkling
## hang, then a swoop to the counter that lands at GEM_LAND.
func _draw_chest_gems() -> void:
	if opening < 0:
		return
	var gem: Texture2D = tex["gem"]
	var lid := _to_screen(Vector2(_space_x(opening) + 46, FEET_Y - 40))
	for k in gem_count:
		var u := gem_fly - GEM_STAGGER * k
		if u < 0.0 or u >= GEM_LAND:
			continue
		var side := (k - (gem_count - 1) / 2.0) * 46.0 + (18.0 if gem_count == 1 else 0.0)
		var top := lid + Vector2(side, -130)
		var p: Vector2
		var sc := 1.0
		var spin := 1.0
		if u < GEM_HANG:
			var e := u / GEM_HANG
			# up and out on an arc that overshoots a little, then settles
			var rise := sin(e * PI * 0.62) / sin(PI * 0.62)
			p = lid.lerp(top, rise) + Vector2(0, -14.0 * sin(e * PI))
			sc = 0.5 + 0.8 * e - 0.3 * maxf(0.0, e - 0.7) / 0.3
			spin = cos(e * TAU * 1.5)
			# sparkles thrown out of the lid with it
			for m in 5:
				var a := TAU * (m / 5.0) + k
				var r := 18.0 + 60.0 * e
				_sparkle(lid + Vector2(cos(a), sin(a) * 0.6 - 0.4) * r, 7.0 * (1.0 - e), 1.0 - e)
		elif u < GEM_SWOOP:
			# hanging over the chest, bobbing and turning to catch the light
			var h := u - GEM_HANG
			p = top + Vector2(0, -5.0 * sin(h * 14.0))
			spin = cos(h * 9.0)
			_sparkle(p + Vector2(16, -14), 6.0 * absf(sin(h * 11.0)), 1.0)
		else:
			# swoop to the counter: out to the side first, then in fast
			var e := (u - GEM_SWOOP) / (GEM_LAND - GEM_SWOOP)
			var ez := e * e
			var ctrl := Vector2(top.x + 120.0, top.y - 120.0)
			p = top.lerp(ctrl, ez).lerp(ctrl.lerp(gem_icon, ez), ez)
			sc = 1.0 - 0.3 * ez
			# a short trail of sparkles behind it
			for m in 3:
				var back := maxf(0.0, ez - 0.07 * (m + 1))
				var q := top.lerp(ctrl, back).lerp(ctrl.lerp(gem_icon, back), back)
				_sparkle(q, 5.0 - m, 0.8 - 0.25 * m)
		var size := gem.get_size() * gem_scale * sc * 1.5  # bigger than the counter's gem: easy to follow
		# the spin: the gem narrows and widens as if it turns
		var w := maxf(0.15, absf(spin)) * size.x
		hud.draw_texture_rect(gem, Rect2(p - Vector2(w, size.y) / 2.0, Vector2(w, size.y)), false,
				Color(1, 1, 1) if spin >= 0.0 else Color(0.85, 0.8, 1.0))


## A four-pointed twinkle.
func _sparkle(c: Vector2, r: float, a: float) -> void:
	if r <= 0.5 or a <= 0.0:
		return
	var col := Color(1.0, 0.95, 0.7, a)
	hud.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.25, 0), c + Vector2(0, r), c + Vector2(-r * 0.25, 0)]), col)
	hud.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, -r * 0.25), c + Vector2(r, 0), c + Vector2(0, r * 0.25)]), col)


func _draw_overlay() -> void:
	if fade > 0.0:
		overlay.draw_rect(Rect2(-480, -100, 1920, 740), Color(0, 0, 0, fade))
	if not debug_on:
		return
	var font := ThemeDB.fallback_font
	var lines := [
		"seed %d  attempt %d  space %d/%d  phase %s  gems %d" % [run.run_seed, run.attempt, run.pos, run.length(),
				run.phase, run.gems],
		"rng 0x%08x  grade %s" % [run.rng.get_state(), run.grade["name"]],
	]
	if run.has_problem():
		lines.append("%s %s  answer %d" % [run.problem["op"], str(run.problem["dice"]), run.problem["answer"]])
	for i in lines.size():
		overlay.draw_rect(Rect2(124, 140 + i * 20, 712, 20), Color(0, 0, 0, 0.7))
		overlay.draw_string(font, Vector2(128, 155 + i * 20), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 1, 0.6))


var _monster_cache := {}

func _monster_tex(id: String) -> Texture2D:
	if not _monster_cache.has(id):
		_monster_cache[id] = WorldTheme.monster_texture(id)
	return _monster_cache[id]
