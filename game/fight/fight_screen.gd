## The fight graybox: one monster fight (or a duel: the boss at the end of a
## crossing, or a miniboss) with placeholder shapes. Drives Fight (all rules live there) and only animates
## what it returns. Covers the area screen while it runs; drawn in the
## 960x540 design space with everything that matters inside x 120..840.
##
## The monster is its sprite where one exists (mirrored to face the hero),
## else a labelled box; either way the label shows which reaction it is
## playing (Monsters.STATES), so each state can be checked before art exists.
extends Node2D

signal done(won: bool)

const Fight := preload("res://logic/fight/fight.gd")
const ContentPack := preload("res://game/content_pack.gd")
const WeaponArt := preload("res://game/ui/weapon_art.gd")
const AnswerArt := preload("res://game/ui/answer_art.gd")
const HeroSwing := preload("res://game/ui/hero_swing.gd")
const WEAPON_STEPS := {
	"sword": "T16", "acorn_shield": "T17", "bow": "T18", "warhammer": "T19",
	"frost_wand": "T20", "magic_staff": "T21", "boomerang": "T22",
}
const PHASE_CUES := {
	Fight.Phase.BLOCK: "P7",
	Fight.Phase.BASH: "P8",
	Fight.Phase.STRIKE: "P14",
	Fight.Phase.DRAW: "P15",
	Fight.Phase.SHOOT: "P16",
	Fight.Phase.BONUS: "P17",
}
const Duel := preload("res://logic/fight/duel.gd")
const Attack := preload("res://logic/fight/attack.gd")
const Monsters := preload("res://logic/fight/monsters.gd")
const DieView := preload("res://game/ui/die_view.gd")
const ChoiceWidget := preload("res://game/ui/choice_widget.gd")
const FactTray := preload("res://game/ui/fact_tray.gd")
const DiceDraw := preload("res://game/ui/dice_draw.gd")
const Ambient := preload("res://game/ui/ambient.gd")
const RoundBox := preload("res://game/ui/round_box.gd")
const WorldFrame := preload("res://game/ui/world_frame.gd")
const Look := preload("res://game/ui/look.gd")
const HeroFlair := preload("res://game/ui/hero_flair.gd")
const HeadTopper := preload("res://game/ui/head_topper.gd")
const GoldenMonster := preload("res://game/ui/golden_monster.gd")
const ShieldImpact := preload("res://game/fight/shield_impact.gd")
const FighterAnim := preload("res://game/fight/fighter_anim.gd")
const FightFx := preload("res://game/fight/fight_fx.gd")
const PlayLog := preload("res://game/play_log.gd")
const CountHelp := preload("res://logic/core/count_help.gd")
const ResultDice := preload("res://game/ui/result_dice.gd")
const Pointer := preload("res://game/ui/pointer.gd")
const Tutor := preload("res://game/ui/tutor.gd")
const FirstTurn := preload("res://logic/core/first_turn.gd")
const GemBucket := preload("res://game/ui/gem_bucket.gd")
const SaveStore := preload("res://game/save_store.gd")
const EllwynnRef := preload("res://game/ellwynn.gd")
const Store := preload("res://logic/core/store.gd")
const CurrencyIcon := preload("res://game/ui/currency_icon.gd")

## Feet a little higher than before and the shields a little lower, so the
## monster's name fits under it (Terrence 2026-11-04). The monster's middle
## sits at MONSTER_POS.x, inside the 4:3 safe area.
const HERO_POS := Vector2(250, 350)
const MONSTER_POS := Vector2(728, 350)
const MONSTER_SIZE := Vector2(150, 170)
const DICE_Y := 128.0
## The most dice a swing shows (the Level 1 ramp sheet: Space has four).
const MAX_DICE := 4
## Gap between dice centres for three or four dice.
const MANY_DICE_GAP := 150.0
const SHIELD_Y := 472.0
const SHIELD_SIZE := Vector2(136, 118)
const SHIELD_GAP := 160.0

const INK := Color(0.96, 0.94, 0.9)
## The boss (2026-12-08) looms on the right, drawn 1:1 and facing the hero
## as its art does: its bottom edge sits here, its middle at BOSS_X.
## 2026-12-21 (Terrence) 60 lower, on the treasure room's floor; its short
## name (the theme's boss_label) sits right of the last shield.
## 2026-12-21 the bosses stand whole (no floating heads), pushed right until
## the back edge meets BOSS_RIGHT. Each head must stay clear of the dice row
## (x up to about 610, y 80 to 172): the dragon crouches with its head low.
const BOSS_FEET_Y := 422.0
const BOSS_X := 748.0
const BOSS_RIGHT := 928.0
const BOSS_NAME_RIGHT := 930.0
## The Wisp King and Queen stand side by side, the king on the left.
const PAIR_DX := [-70.0, 50.0]
const PAIR_ART := {"wisp_king": "res://art/bog/wisp-king.png", "wisp_queen": "res://art/bog/wisp-queen.png"}
## The miniboss duel's retry button, after a loss.
const RETRY_RECT := Rect2(330, 240, 300, 96)
## The talk box over the fight; a tap says the prompt again.
const BUBBLE_RECT := Rect2(360, 12, 240, 44)
## A right block gets her "Blocked!" line this often (F3).
const BLOCKED_CHANCE := 1.0 / 3.0
## Monster art and the scale it is drawn at.
## (by monster id in game/ui/world_theme.gd, with the fight room of its world)
const WorldTheme := preload("res://game/ui/world_theme.gd")
## The hero: the robot dragon, facing the monster on the right.
const HEART_TEX := preload("res://art/ui/heart.png")
const HEART_EMPTY_TEX := preload("res://art/ui/heart-empty.png")
const SHIELD_TEX := preload("res://art/ui/shield.png")
const Rig := preload("res://game/ui/rig.gd")
const SHIELD_ART_SCALE := 1.0  # 114x131, drawn 1:1 (art grid plan P3)
const NAME_GAP := 14.0      # from the monster's feet down to its name box
const NAME_RIGHT := 842.0   # the name box never runs past the safe area
## Every move and pause in the fight plays this many times slower than it
## was, so a child can follow who was hit (Terrence 2026-11-05).
const SLOW := 1.6
## A lost heart: it swells in two whole-pixel steps (2x, 3x), shakes, flashes,
## then cracks in two and the halves fall away (Terrence 2026-11-05).
const BREAK_TIME := 1.5
## Hit flash: the character blinks red this many times.
const FLASH_BLINKS := 3
const FLASH_TIME := 0.9
const HIT_RED := Color(1.9, 0.35, 0.3)
const MONSTER_COLORS := {
	"blorp": Color(0.85, 0.35, 0.12),
	"craggy": Color(0.5, 0.48, 0.45),
	"mimic": Color(0.55, 0.33, 0.12),
	"lava_miniboss": Color(0.55, 0.12, 0.35),
}

## The robot dragon, or the store hero in use (game/ui/look.gd).
var hero_tex: Texture2D = Look.hero_texture()
var fight
var weapon: String
var is_duel := false
## A miniboss met mid-crossing (Terrence 2026-12-08: "minibosses mid
## crossing"): the win celebrates, then hands back to the crossing with no
## boss door (the crossing's own door leads to the boss).
var in_crossing := false
## The boss duel at the end of a crossing (2026-12-08): the boss's art in its
## treasure room, and a bucket of the world's currency for the win.
var is_boss := false
var boss_label := ""
var world_id := WorldTheme.DEFAULT
## What the win pays (set_bonus): "first", "pass" or "replay".
var bonus := "first"
var win_gems := 10
## false: stills and tests leave the profile file alone
var persist := true
var bucket: GemBucket
var debug_on := false:
	set(value):
		debug_on = OS.is_debug_build() and value

var dice: Array = []
var fact_tray: FactTray
## A Level 2 swing (Attack PLUS_MINUS, the ramp sheet 2026-12-14): green-pip
## dice, a red-pip die taken away, "=" and the black result die, which
## follows the pips tapped (game/ui/result_dice.gd).
var signed := false
var result: ResultDice
var _signed_lay := {}
## The row the Level 2 dice, signs and result dice share.
const SIGNED_ROW := Vector2(160, 800)
var choice: ChoiceWidget
var shields_shown := false
var retry_shown := false
var picked := -1
## When the sword's answer was picked, for its slash (AnswerArt).
var slash_at := -100.0
var revealed := false
var monster_state := "idle"
var monster_dx := 0.0
var monster_flash := 0.0
var monster_sink := 0.0
var hero_dx := 0.0
var hero_flash := 0.0
var hero_sink := 0.0
var clang := 0.0
var impact := ShieldImpact.new()
## The fighter's reaction clips (attack, hurt, low, gloat) and the pair's,
## one each; the weapons, emotes and streak (2026-12-21).
var anim: FighterAnim
var foe_anims: Array = []
var fx := FightFx.new(SLOW)
## The low-health phase has begun (its heart cracked, the tired loop plays).
var low_on := false
var bubble := ""
var monster_tex: Texture2D
var golden := false
## The pair duel (the Bog): each foe's art and how far it has faded out
## once beaten (0 standing, 1 gone).
var foe_tex: Array = []
var foe_gone: Array = [0.0, 0.0]
var broken_slots: Array[Vector2] = []
var shown_foe_hearts: Array = []
## Ellwynn's count-on lights these dice until the next swing re-rolls them.
var _count_gen := 0
var _swing := 0  # counts swings, so a late prompt can't land on the next one
var bg_tex: Texture2D = preload("res://art/lava/fight-bg.png")
var hero_lift := 0.0
## When the hero's full-body attack started (HeroSwing), -100 = none.
var swing_at := -100.0
## When the hero put an arrow on the string, -100 = before this fight.
var load_at := -100.0
## This answer's arrow is gone (shot, or knocked off the string).
var arrow_gone := false
## When the blow last landed on the hero (HeroSwing hit clip), -100 = none.
var hit_at := -100.0
## The dragon's own shield (Terrence 2026-11-12: he blocks and shield-bashes
## with it): 0 held at his side, 1 raised in front.
var shield_up := 0.0
var door_alpha := -1.0  # the boss door after the duel; -1 = not shown
var _t := 0.0
## Hearts as drawn. They lag the fight's count so a heart only goes when the
## blow lands, and the one going plays its break (progress 0..1, -1 = none).
var shown_hero_hearts := 0
var shown_monster_hearts := 0
var hero_break := -1.0
var hero_break_i := 0
var monster_break := -1.0
var flight := -1.0
var shown_charge := 0.0
var release := -1.0
var extra_bash := false
## Set before setup() for the weapon and taught lines. Standalone previews
## use the starter weapon and Ellwynn's own save for hints.
var save: Dictionary = {}
var tutor: Tutor


## first_strike: a mimic whose lock was answered right starts one heart down.
## duel: the miniboss duel (numerals, restarts itself on a loss).
## hero_hearts: the hearts the hero brings from the crossing (-1 = a fresh 3).
func setup(rng, grade: int, monster_id: String, first_strike := false, duel := false, show_debug := false,
		hero_hearts := -1) -> void:
	weapon = Store.equipped(Store.catalog(), save, "weapon")
	is_duel = duel
	debug_on = show_debug
	if duel:
		fight = Duel.new(rng, grade, monster_id, Monsters.hearts_of(monster_id), weapon)
		is_boss = fight.is_boss
	else:
		fight = Fight.new(rng, grade, monster_id, Monsters.hearts_of(monster_id), first_strike, weapon)
		if hero_hearts > 0:
			fight.set_hero_hearts(hero_hearts)
	if weapon == "magic_staff":
		fight.charge = int(save.get("staff_charge", 0))


## What the boss pays (Phase 1, 2026-11-16: big bonuses come once): "first"
## the first clear of a world at a Level, "pass" the clear that finishes a
## Level, "replay" a world beaten there before (Duel.BUCKET).
func set_bonus(kind: String) -> void:
	bonus = kind
	win_gems = int(Duel.BUCKET.get(kind, Duel.BUCKET["first"]))


func _ready() -> void:
	ContentPack.commit()
	ContentPack.updates.changed.connect(_refresh_content)
	add_to_group("combat_screen")
	add_to_group(&"pad_repeat")
	z_index = 5
	for i in MAX_DICE:
		var d := DieView.new()
		d.visible = false
		add_child(d)
		d.can_take_away = func() -> bool: return DieView.lit_signed(dice) > 0
		d.pip_tapped.connect(_on_pip_tapped)
		d.peeked.connect(func() -> void: Beeper.tone(880.0, 0.06, -8.0))
		dice.append(d)
	fact_tray = FactTray.new()
	fact_tray.dice = dice
	add_child(fact_tray)
	fact_tray.position = Vector2(435, 105)
	fact_tray.counted.connect(func(value: int):
		Ellwynn.say_count(value)
		tutor.numbers(0.0, 1.0))
	result = ResultDice.new()
	add_child(result)
	choice = ChoiceWidget.new()
	choice.show_highlight = false
	# tap a shield to pick it, then the green Go button, the same as the
	# crossing's (Terrence, 2026-11-07)
	choice.confirm = true
	choice.go_area = Rect2(132, 0, 696, 540)
	add_child(choice)
	choice.selected.connect(_on_shield_selected)
	tutor = Tutor.new()
	tutor.save = save
	tutor.z_index = 1
	add_child(tutor)
	_refresh_content()
	if is_duel and not fight.foes.is_empty():
		for f in fight.foes:
			foe_tex.append(load(PAIR_ART.get(f["id"], WorldTheme.MONSTER_ART["bog_miniboss"])))
	world_id = WorldTheme.world_of_monster(fight.monster_id)
	choice.world_id = world_id  # Go wears the world's frame (Terrence 2026-12-22)
	impact.setup(world_id)
	impact.streak = mini(FightFx.streak_count, 5)
	anim = FighterAnim.new(fight.monster_id, SLOW)
	if is_duel and not fight.foes.is_empty():
		for f in fight.foes:
			foe_anims.append(FighterAnim.new(str(f["id"]), SLOW))
	var theme := WorldTheme.get_theme(world_id)
	if is_boss:
		# the boss in its treasure room, the room the old boss board stood in
		monster_tex = load(theme["boss_body"])
		boss_label = str(theme.get("boss_label", Monsters.name_of(fight.monster_id)))
		bg_tex = load(theme["treasure"])
	else:
		bg_tex = load(theme["fight_bg"])
	bucket = GemBucket.new()
	bucket.world_id = world_id
	bucket.z_index = 2
	add_child(bucket)
	_sync_hearts()
	_loop()


## The family's approved art, or the shipped art again the moment a grown-up
## takes it back (a new pack waits for the next screen). A boss keeps its own.
func _refresh_content() -> void:
	hero_tex = ContentPack.fitted("character", Look.hero_id, Look.hero_texture())
	if not is_boss and WorldTheme.MONSTER_ART.has(fight.monster_id):
		monster_tex = WorldTheme.monster_texture(fight.monster_id)
		if golden:
			monster_tex = GoldenMonster.portrait(monster_tex)
	queue_redraw()


## The family's own sound for this enemy, if it has one.
func _enemy_sound(cue: String) -> bool:
	return ContentPack.play(self, fight.monster_id, cue)


func _sync_hearts() -> void:
	shown_charge = fight.charge
	extra_bash = false
	shown_hero_hearts = fight.hero_hearts
	shown_monster_hearts = fight.monster_hearts
	shown_foe_hearts = []
	if is_duel:
		for f in fight.foes:
			shown_foe_hearts.append(int(f["hearts"]))
	hero_break = -1.0
	monster_break = -1.0


# --- the exchange loop -----------------------------------------------------

func _loop() -> void:
	_say(fight.opener() if is_duel else "Fight!")  # its name sits under it now
	# Share the existing entrance beat with the creature. Later rolls stay quiet.
	var call := ContentPack.play_clip(self, fight.monster_id, "appear")
	if call == null:
		call = Beeper.play("enemy_" + fight.monster_id, -5.0)
	var entrance := get_tree().create_timer(0.8 * SLOW)
	if call != null:
		# Device buffering varies. Wait for actual playback, reserving the
		# last 0.2 seconds for speech even if a replacement sound loops.
		var clip := call.stream
		while is_instance_valid(call) and call.playing and call.stream == clip and entrance.time_left > 0.2:
			await get_tree().process_frame
		if is_instance_valid(call) and call.stream == clip and call.playing:
			call.stop()
		# Leave room for the final audio buffer before the spoken intro.
		if entrance.time_left > 0.08:
			await get_tree().create_timer(0.08).timeout
	_open_voice()
	if entrance.time_left > 0.0:
		await entrance.timeout
	while true:
		await _wind_up()
		choice.present(_shield_rects())
		var asked_ms := Time.get_ticks_msec()
		var shown := PlayLog.fight_shown(fight.attack, Fight.Phase.find_key(fight.phase).to_lower())
		shown["monster"] = fight.monster_id
		if is_duel:
			shown["rule"] = fight.rule
		var pick: int = await choice.picked
		if tutor.steps.current != "":
			tutor.finish(tutor.steps.current)
		picked = pick
		slash_at = _t
		var out: Dictionary = fight.choose(pick)
		if weapon == "magic_staff" and out.right:
			save.staff_charge = fight.charge
			if persist and save.has("profile"):
				SaveStore.write(save)
		impact.answer(out["right"])
		_streak_step(bool(out["right"]))
		var where := "boss" if is_boss else ("duel" if is_duel else "fight")
		PlayLog.answer(where, shown, int(out["answer"]), int(fight.attack.choices[pick]),
				(Time.get_ticks_msec() - asked_ms) / 1000.0)
		if out["hero_hit"]:
			PlayLog.event("heart_lost", {"where": where, "hearts_left": fight.hero_hearts})
		revealed = true
		if fact_tray.visible:
			fact_tray.reveal()
		for d in dice:
			if d.visible and not fact_tray.visible:
				d.lift_cover()
				if fight.dice_numbers:
					d.show_numeral()
		_say(str(out["answer"]))
		# One response per answer, including blocks, draws and multi-heart hits.
		if out["right"]:
			if signed:
				result.show_value(int(out["answer"]), 1)
			Ellwynn.say_right(int(out["answer"]))
			tutor.numbers(0.0, 2.2)
		else:
			_say_wrong(int(out["answer"]))
			if out["hero_hit"]:
				# the blow is coming: her "ow" line fits before the number, or isn't said
				Ellwynn.say_before_number("F4")
		# a beat to see the right shield light up before anyone moves
		await _wait(0.5)
		_update_charge(out)
		if out["right"]:
			await _happy()
			if out["monster_hit"]:
				await _bash()
			elif out.phase == Fight.Phase.BLOCK:
				await _parry()
			else:
				load_at = _t
				_say("Ready!")
				if out.phase == Fight.Phase.DRAW:
					Beeper.play("weapon_bow_draw", -3.0)
				else:
					Beeper.good()
				await _wait(0.35)
		elif out["hero_hit"]:
			if weapon == "bow":
				arrow_gone = true
				_say("Whiff!")
				Beeper.tone(330.0, 0.12)
				await _wait(0.25)
			await _hit()
			if fight.hero_hearts == 1 and out["state"] == Fight.State.RESOLVING:
				tutor.event("R2", func() -> bool: return fight.hero_hearts == 1)
		elif out.absorbed:
			_say("Safe!")
			Beeper.play("block")
			await _wait(0.65)
		elif out.phase == Fight.Phase.BONUS:
			_say("Miss!")
			Beeper.tone(330.0, 0.12)
			await _wait(0.5)
		else:
			await _miss()
		if out["state"] != Fight.State.RESOLVING:
			PlayLog.event(("%s_won" if out["state"] == Fight.State.WON else "%s_lost") % where,
					{"monster": fight.monster_id})
		if is_duel and not fight.foes.is_empty() and out["monster_hit"] \
				and int(fight.foes[int(out["foe"])]["hearts"]) <= 0 and out["state"] != Fight.State.WON:
			await _foe_fades(int(out["foe"]))
		if out["state"] == Fight.State.WON:
			await _monster_collapse()
			if is_boss:
				await _celebrate()  # the win is clear before the bucket
				await _boss_won()
			elif is_duel:
				await _celebrate()
				if not in_crossing:
					await _boss_door()
			done.emit(true)
			return
		if out["state"] == Fight.State.LOST:
			await _hero_collapse()
			if fight.on_loss == Fight.OnLoss.RESTART_DUEL:
				# a green "Try again" button starts the duel over (Terrence 2026-11-12)
				_say("")
				if is_boss:
					Ellwynn.cue_play("B3")  # "Oh no!"
				await _wait(0.5)
				retry_shown = true
				choice.confirm = false
				choice.present([RETRY_RECT])
				tutor.event("D7", func() -> bool: return retry_shown)
				tutor.prompt("P10", func() -> bool: return retry_shown)
				await choice.picked
				choice.confirm = true
				retry_shown = false
				Beeper.good()
				_reset_looks()
				foe_gone = [0.0, 0.0]
				fight.restart()
				_sync_hearts()
				continue
			done.emit(false)
			return
		fight.next_exchange()
		arrow_gone = false
		if fight.phase != Fight.Phase.SHOOT:
			load_at = -100.0
		extra_bash = out.phase == Fight.Phase.BASH and fight.phase == Fight.Phase.BASH


## The attacker winds up while the dice tumble in. Wait for the child.
func _wind_up() -> void:
	await _count_settle()
	fact_tray.clear()
	_count_gen += 1
	shields_shown = false
	picked = -1
	revealed = false
	var attacking: bool = fight.phase != Fight.Phase.BLOCK
	var prompt := _roll_prompt()
	_say(Ellwynn.cues[prompt]["say"])
	if attacking:
		await _tween_prop("hero_dx", -18.0, 0.25)
	else:
		monster_state = "wind_up"
		fx.emote("foe", "sweat" if _is_low() else "anger", _t, 0.0 if _is_low() else 1.4)
		await _tween_prop("monster_dx", -18.0, 0.25)
	var atk = fight.attack
	if atk.kind == Attack.Kind.FACT:
		Beeper.roll()
		await fact_tray.roll(atk.fact)
	else:
		await _roll_dice(atk)
	_swing += 1
	monster_state = "idle"
	if attacking:
		hero_dx = 0.0
	shields_shown = true
	_swing_voice(prompt)


func _roll_dice(atk) -> void:
	signed = atk.kind == Attack.Kind.PLUS_MINUS
	result.clear()
	if signed:
		var green := 0
		for i in atk.dice.size() - 1:
			green += int(atk.dice[i])
		_signed_lay = ResultDice.row_layout(atk.dice.size(), ResultDice.slots(green), SIGNED_ROW.x, SIGNED_ROW.y)
		result.position = Vector2(_signed_lay["res"], DICE_Y)
		result.place(_signed_lay["scale"], _signed_lay["gap"])
	var xs := _dice_xs(atk)
	var sc: float = _signed_lay["scale"] if signed else 1.0
	for i in dice.size():
		var d: DieView = dice[i]
		d.visible = i < atk.dice.size()
		if not d.visible:
			continue
		d.slip = (atk.kind == Attack.Kind.MOVE_AND_SLIP and i == 1) or (signed and i == atk.dice.size() - 1)
		d.pips = ("red" if d.slip else "green") if signed else ""
		d.scale = Vector2(sc, sc)
		d.position = Vector2(xs[i], DICE_Y)
		d.roll_to(atk.dice[i], 0.12 * i)
	Beeper.roll()
	while true:
		await get_tree().process_frame
		var all_on := true
		for i in atk.dice.size():
			all_on = all_on and dice[i].face_on
		if all_on:
			break
	for i in atk.dice.size():
		dice[i].countable = true
	_dress_dice(atk)


## The miniboss's rule on the landed dice (logic/fight/duel.gd): a die
## written as its number (it peeks at its dots when tapped). Every other die
## keeps its dots in view; no rule hides them (Terrence 2026-12-08).
func _dress_dice(atk) -> void:
	for i in atk.dice.size():
		if fight.die_face(i) == Duel.NUMERAL:  # a duel's rule, or a Mushroom 1 fight
			dice[i].countable = false
			if fight.first_number:
				dice[i].light_all()
			dice[i].set_cover("numeral")
		elif fight.number_dots:
			dice[i].show_numeral()
			dice[i].countable = true


## A pair foe out of hearts fades away; the other fights on.
func _foe_fades(i: int) -> void:
	_say(str(fight.foes[i]["name"]).split(" ")[1] + " out!")
	tutor.event("D8")
	var f := func(v: float) -> void: foe_gone[i] = v
	await create_tween().tween_method(f, 0.0, 1.0, 0.7 * SLOW).finished


## Right block: the monster swings, the shield clangs and it bounces off.
## Nobody loses a heart; the hero's shield bash comes next.
func _parry() -> void:
	create_tween().tween_property(self, "shield_up", 1.0, 0.12 * SLOW)
	await _strike(true)
	monster_state = "blocked"
	clang = 1.0
	impact.burst(_t, HERO_POS + Vector2(66, -42), false)
	Beeper.play("weapon_" + weapon, -3.0)
	_say("Blocked!")
	if randf() < BLOCKED_CHANCE:
		# after her number, never over it; gone by the next swing
		var swing := _swing
		tutor.event("F3", func() -> bool: return swing == _swing and not choice.active)
	create_tween().tween_property(self, "clang", 0.0, 0.4 * SLOW)
	await _tween_prop("monster_dx", 30.0, 0.2)
	await _tween_prop("monster_dx", 0.0, 0.15)
	await _tween_prop("shield_up", 0.0, 0.2)
	await _wait(0.2)
	monster_state = "idle"


## Animate the third staff light before spending all three, even on a
## finishing hit. The HUD heart appears when the lights reach it.
func _update_charge(out: Dictionary) -> void:
	var spend: bool = weapon == "magic_staff" and out.right and fight.charge == 0
	if not spend and is_equal_approx(shown_charge, fight.charge):
		return
	var tw := create_tween()
	tw.tween_property(self, "shown_charge", 3.0 if spend else float(fight.charge), 0.38)
	if spend:
		tw.tween_interval(0.22)
		tw.tween_property(self, "release", 1.0, 0.65).from(0.0)
		tw.tween_callback(func():
			release = -1.0
			shown_charge = 0.0
			shown_hero_hearts = fight.hero_hearts
			if out.healed:
				Beeper.play("weapon_magic_staff", -5.0)
				fx.play_strip("heart/gain", _t, Vector2(140 + 36 * (fight.hero_hearts - 1), 30))
				_say("+1 heart!"))


func _ranged() -> bool:
	return weapon in ["bow", "boomerang", "magic_staff", "frost_wand"]


func _hit_point() -> Vector2:
	if is_boss:
		return Vector2(_boss_x(), BOSS_FEET_Y - 70)
	return MONSTER_POS + Vector2(PAIR_DX[fight.foe] if _is_pair() else 0.0, -60)


## Charge into melee or send the weapon's projectile across the room.
func _bash() -> void:
	swing_at = _t
	arrow_gone = true
	await _tween_prop("shield_up", 1.0, 0.12)
	if _ranged():
		# the bow is drawn and held first; the arrow leaves as the string goes
		var hold := HeroSwing.release(Rig.rig_key(), weapon) - (_t - swing_at)
		if hold > 0.0:
			await get_tree().create_timer(hold).timeout
		if weapon in ["bow", "boomerang"]:
			Beeper.play("weapon_" + weapon, -4.0)
		flight = 0.0
		await _tween_prop("flight", 1.0, 0.27)
	else:
		await _tween_prop("hero_dx", 230.0, 0.16)
	clang = 1.0
	var hit_at: Vector2 = _hit_point() if _ranged() else HERO_POS + Vector2(hero_dx + 66.0, -42)
	impact.burst(_t, hit_at, true)
	# the weapon's own PixelLab hit (art/fx/hero/<weapon>.png), where it lands
	fx.play_strip("hero/" + weapon, _t, hit_at + Vector2(24, -12))
	var own_hit := _enemy_sound("hit")
	if not own_hit:
		if weapon in ["sword", "warhammer", "frost_wand"]:
			Beeper.play("weapon_" + weapon, -4.0)
		else:
			var sound := "hit"
			if fight.phase == Fight.Phase.BASH:
				sound = "shield_bash" if Beeper.has_sound("shield_bash") else "block"
			Beeper.play(sound, -3.0, 0.86 + impact.streak * 0.04)
	create_tween().tween_property(self, "clang", 0.0, 0.4 * SLOW)
	monster_state = "hurt"
	Beeper.good()
	_blink("monster_flash")
	_active_anim().play("hurt", _t)
	fx.emote("foe", "dizzy", _t, 1.1)
	if not own_hit and Beeper.has_sound("monster_ouch"):
		Beeper.play("monster_ouch", -6.0)
	if FightFx.streak_count >= 3:
		# a streak hits harder: a golden ring and sparkles on top
		fx.burst({"impact": "sparkle", "color": "#ffd25a"}, _t, HERO_POS + Vector2(hero_dx + 80.0, -60), false)
	var breaking := _break_monster_heart()
	# Hold just the charge for a beat, within the existing heart-break time.
	var retreat := create_tween()
	retreat.tween_interval(ShieldImpact.HOLD)
	if weapon == "boomerang":
		retreat.tween_property(self, "flight", 2.0, 0.25 * SLOW)
	else:
		flight = -1.0
		retreat.tween_property(self, "hero_dx", 0.0, 0.25 * SLOW - ShieldImpact.HOLD)
	await retreat.finished
	flight = -1.0
	create_tween().tween_property(self, "shield_up", 0.0, 0.2 * SLOW)
	if breaking.is_running():
		await breaking.finished
	await _wait(0.35)
	monster_state = "idle"
	_check_low()


## Wrong bash: the hero charges, the monster hops back out of the way. No
## heart is lost; the monster attacks next.
func _miss() -> void:
	# the hop back is quicker than the charge, so it is done when that lands
	swing_at = _t
	await _tween_prop("shield_up", 1.0, 0.12)
	create_tween().tween_property(self, "monster_dx", 70.0, 0.14 * SLOW)
	await _tween_prop("hero_dx", 200.0, 0.16)
	_say("Miss!")
	Beeper.tone(330.0, 0.12)
	await _tween_prop("hero_dx", 0.0, 0.25)
	create_tween().tween_property(self, "shield_up", 0.0, 0.2 * SLOW)
	await _tween_prop("monster_dx", 0.0, 0.2)
	await _wait(0.35)


## A right answer: the hero jumps for joy, twice, before blocking.
func _happy() -> void:
	for k in 2:
		var up := func(t: float) -> void:
			hero_lift = sin(t * PI) * 40.0
		await create_tween().tween_method(up, 0.0, 1.0, 0.24 * SLOW).finished
	hero_lift = 0.0


## Wrong answer: the swing lands and the hero loses a heart.
func _hit() -> void:
	await _strike(false)
	Beeper.play("hit")
	hit_at = _t
	_blink("hero_flash")
	fx.emote("hero", "dizzy", _t, 1.2)
	var breaking := _break_hero_heart()
	await _tween_prop("hero_dx", -40.0, 0.1)
	await _tween_prop("monster_dx", 0.0, 0.25)
	# the monster is pleased with itself
	monster_state = "gloat"
	_active_anim().play("gloat", _t)
	fx.emote("foe", "laugh", _t, 1.0)
	if Beeper.has_sound("monster_laugh"):
		Beeper.play("monster_laugh", -9.0)
	await _tween_prop("hero_dx", 0.0, 0.2)
	if breaking.is_running():
		await breaking.finished
	await _wait(0.35)
	monster_state = "idle"
	if _is_low():
		fx.emote("foe", "sweat", _t, 0.0)


## The monster's attack, by its weapon (content/fighter_anims.json): it
## plays its attack clip, and either lunges in (a melee weapon), timed so it
## arrives on the clip's contact frame, or lets a shot fly at the hero (a
## projectile). Returns when the blow lands on the shield (blocked) or the
## hero, after the weapon's impact.
func _strike(blocked: bool) -> void:
	monster_state = "strike"
	_enemy_sound("attack")
	var who := _active_anim()
	var w := FightFx.weapon(who.id)
	var clip_s := who.play("attack", _t)
	var contact := who.contact_time("attack")
	var target := HERO_POS + (Vector2(hero_dx + 70.0, -42.0) if blocked else Vector2(hero_dx, -62.0))
	if FightFx.is_projectile(who.id):
		if clip_s > 0.0:
			await _secs(contact)
		else:
			await _tween_prop("monster_dx", -30.0, 0.12)
		if Beeper.has_sound(str(w.get("sound_cast", ""))):
			Beeper.play(str(w["sound_cast"]), -5.0)
		var fly := fx.shoot(w, _t, _hand_pos(), target, blocked)
		create_tween().tween_property(self, "monster_dx", 0.0, 0.2 * SLOW)
		await _secs(fly)
	else:
		if clip_s > 0.0:
			await _secs(maxf(0.0, contact - 0.18 * SLOW))
		await _tween_prop("monster_dx", -120.0 if blocked else -260.0, 0.18)
	fx.burst(w, _t, target, blocked)
	var snd := str(w.get("sound_hit", ""))
	if snd != "" and Beeper.has_sound(snd):
		Beeper.play(snd, -4.0)


func _secs(s: float) -> void:
	if s > 0.0:
		await get_tree().create_timer(s).timeout


## The clips of whoever is swinging: the monster, or the pair's active foe.
func _active_anim() -> FighterAnim:
	if _is_pair() and fight.foe < foe_anims.size():
		return foe_anims[fight.foe]
	return anim


## Where a shot leaves the fighter: its front hand, about chest high.
func _hand_pos() -> Vector2:
	if is_boss and monster_tex != null:
		var bs := monster_tex.get_size() * Look.CHAR_PX
		return Vector2(_boss_x() - bs.x * 0.42 + monster_dx, BOSS_FEET_Y - bs.y * 0.55)
	var t: Texture2D = monster_tex
	var dx := 0.0
	if _is_pair():
		t = foe_tex[fight.foe]
		dx = PAIR_DX[fight.foe]
	var ts := t.get_size() * Look.CHAR_PX if t != null else MONSTER_SIZE
	return MONSTER_POS + Vector2(dx + monster_dx - ts.x * 0.38, 12.0 - ts.y * 0.55)


## The low-health phase: a monster on its last heart, a duel foe or boss
## with a third of its hearts or fewer.
func _is_low() -> bool:
	if door_alpha >= 0.0 or monster_sink > 0.0:
		return false
	var have := shown_monster_hearts
	var most: int = fight.monster_max_hearts
	if _is_pair():
		have = shown_foe_hearts[fight.foe]
		most = int(fight.foes[fight.foe]["max"])
	if most <= 1 or have <= 0:
		return false
	return have <= maxi(1, most / 3)


## Entering the low-health phase: a cracked-heart worry, a heartbeat, and
## from now on the tired loop and the sweat drop.
func _check_low() -> void:
	if not _is_low():
		low_on = false
		return
	if low_on:
		return
	low_on = true
	fx.emote("foe", "heart", _t, 1.2)
	if Beeper.has_sound("low_heart"):
		Beeper.play("low_heart", -4.0)
	await _wait(0.6)
	if _is_low() and fx.emote_of("foe") != "laugh":
		fx.emote("foe", "sweat", _t, 0.0)


## A right or wrong answer moves the streak (FightFx): a chime that climbs,
## and a word at 3, 5, 8 and 10 in a row; a wrong answer puffs it out.
func _streak_step(right: bool) -> void:
	var had := FightFx.streak_count
	var word := fx.answer(right, _t)
	impact.streak = mini(FightFx.streak_count, 5)
	if right and FightFx.streak_count >= 2:
		var snd := FightFx.streak_sound()
		if snd != "" and Beeper.has_sound(snd):
			Beeper.play(snd, -6.0)
	elif not right and had >= 2 and Beeper.has_sound("streak_lost"):
		Beeper.play("streak_lost", -6.0)
	if word != "":
		fx.pop(word, HERO_POS + Vector2(0, -150), _t)
		fx.emote("hero", "star", _t, 1.2)


func _monster_collapse() -> void:
	shields_shown = false
	monster_state = "collapse"
	fx.emote("foe", "dizzy", _t, 1.0)
	_active_anim().play("hurt", _t)
	var dx := float(PAIR_DX[fight.foe]) if _is_pair() else 0.0
	impact.burst(_t, MONSTER_POS + Vector2(dx, -62), true, true)
	var cue := "finish_" + impact.world
	if not _enemy_sound("defeat"):
		Beeper.play(cue if Beeper.has_sound(cue) else "launch", -4.0)
	await _tween_prop("monster_sink", 1.0, 0.8)
	_say("Yes!")
	Beeper.play("poof")
	Ellwynn.enemy_beaten()
	await _wait(1.0)


## The boss beaten: Ellwynn's "you beat it" (B2), then the bucket of the
## world's currency pours into the corner. The gems go into the save at once
## (and are written), so leaving early can't lose them.
func _boss_won() -> void:
	revealed = false
	shields_shown = false
	_count_gen += 1
	for d in dice:
		d.visible = false
	_say("You won!")
	Beeper.play("win" if bonus == "replay" else "trophy", -5.0)
	Ellwynn.clear_prompt()
	Ellwynn.boss_beaten(world_id)
	var currency := Store.currency_of_world(Store.catalog(), world_id)
	if not save.is_empty():
		Store.add(save, currency, win_gems)
		if persist:
			SaveStore.write(save)
	await _wait(0.6)
	_say("+%d" % win_gems)
	if bonus != "replay":
		_big_bucket_moment()
	var icon := CurrencyIcon.texture(currency)
	await bucket.play(win_gems, icon if icon != null else preload("res://art/lava/gem.png"))
	await _wait(0.8)


## A big bucket is a boss moment (B4), after her "you beat it" (B2).
func _big_bucket_moment() -> void:
	if not Ellwynn.has_line("B4"):
		return
	await Ellwynn.wait_quiet(3.0)
	if not is_inside_tree() or Ellwynn.is_talking():
		return
	await _wait(Ellwynn.VoiceTurns.BREATH_MS * 0.001 + 0.05)
	if is_inside_tree():
		Ellwynn.event_line("B4")


## How long the hero cheers after beating a miniboss, so the win is clear
## before the boss door shows (Terrence 2026-12-08: "celebrate 2 seconds longer").
const DUEL_CELEBRATE_S := 2.0


## Miniboss beaten: the hero hops for joy for DUEL_CELEBRATE_S under
## "You won!". Nothing is tappable meanwhile.
func _celebrate() -> void:
	fact_tray.clear()
	revealed = false
	shields_shown = false
	for d in dice:
		d.visible = false
	_say("You won!")
	var hops := maxi(1, int(round(DUEL_CELEBRATE_S / 0.4)))
	var hop_s := DUEL_CELEBRATE_S / hops
	for k in hops:
		var up := func(t: float) -> void:
			hero_lift = sin(t * PI) * 40.0
		await create_tween().tween_method(up, 0.0, 1.0, hop_s).finished
	hero_lift = 0.0


## After the miniboss: a door to the boss glows where it stood, with the
## golden GO! arrow over it, and waits for a tap (Terrence, 2026-11-07).
func _boss_door() -> void:
	revealed = false
	shields_shown = false
	_count_gen += 1
	for d in dice:
		d.visible = false
	door_alpha = 0.0
	tutor.event("D6")
	await _tween_prop("door_alpha", 1.0, 0.5)
	_say("Tap the door!")
	choice.confirm = false
	choice.present([door_rect().grow(40.0)])
	tutor.prompt("P9", func() -> bool: return door_alpha >= 0.0 and choice.active)
	await choice.picked
	Beeper.play("door")
	_say("Go!")
	await _tween_prop("hero_dx", MONSTER_POS.x - HERO_POS.x, 0.6)
	await _tween_prop("door_alpha", 0.0, 0.3)


## The boss door, standing where the miniboss was.
func door_rect() -> Rect2:
	return Rect2(MONSTER_POS + Vector2(-50, -150), Vector2(100, 150))


func _hero_collapse() -> void:
	shields_shown = false
	monster_state = "gloat"
	_active_anim().play("gloat", _t, true)
	fx.emote("foe", "laugh", _t, 0.0)
	_say("Oops!")
	if not is_duel:
		tutor.event("F6")
	await _tween_prop("hero_sink", 1.0, 0.7)
	await _wait(0.6)


func _reset_looks() -> void:
	monster_sink = 0.0
	hero_sink = 0.0
	monster_state = "idle"
	low_on = false
	anim.stop()
	for a in foe_anims:
		a.stop()
	fx.clear_emote("foe")
	fx.clear_emote("hero")


func _say(text: String) -> void:
	bubble = text


## A pip tapped in a fight (Terrence 2026-11-17): it lights up, and that's
## all: no beep, no number, no voice. (On the crossing Ellwynn counts.)
## A fight with count_all (the Lava dragon at Level 1, the ramp sheet:
## "Ellwynn counts all pips") has her say the running total of the pips lit
## on every die.
func _on_pip_tapped(_count: int) -> void:
	if signed:
		# Level 2: the black die after the "=" shows green less red (quiet,
		# like every fight's taps)
		result.show_value(DieView.lit_signed(dice))
	if fight.count_all or fight.first_number or fight.number_dots:
		Ellwynn.say_count(DieView.lit_signed(dice))


## After a wrong answer (Phase 2): Ellwynn counts on from the first die
## (Sprout's two dice) or back (Oak's red slip die) while the dots light.
## One die, Sapling's missing number and the miniboss's numeral or dark
## dice get the answer said, as before.
func _say_wrong(answer: int) -> void:
	var atk = fight.attack
	var steps := []
	var dots := true
	if is_duel:
		for i in atk.dice.size():
			dots = dots and fight.die_face(i) == Duel.PIPS
	if atk.kind != Attack.Kind.FACT and dots and int(atk.answer) == answer:
		if fight.count_all and atk.kind in [Attack.Kind.ONE_DIE, Attack.Kind.TWO_DICE]:
			steps = CountHelp.plan_all(Array(atk.dice))
			# a fresh count from one: the taps' lights go out first
			for e in dice:
				if is_instance_valid(e):
					e.countable = false
					e.clear_lit()
		else:
			steps = CountHelp.plan(Array(atk.dice), CountHelp.fight_signs(atk.kind, atk.dice.size()))
	if signed and steps.is_empty():
		# no count to follow: the result die rolls to the answer
		result.show_value(answer, 1)
	Ellwynn.say_counting(steps, answer, _count_step.bind(_count_gen))
	tutor.numbers(Ellwynn.ANSWER_DELAY, 1.6 + Ellwynn.COUNT_STEP_S * steps.size())


## One step of her count: the first die glows with every dot lit, then one
## dot per number. False once the swing's dice are gone.
func _count_step(st: Dictionary, gen: int) -> bool:
	if gen != _count_gen or not is_inside_tree():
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


func _count_settle() -> void:
	var until := Time.get_ticks_msec() + int(Ellwynn.COUNT_HOLD_S * 1000.0)
	while Ellwynn.is_counting() and Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _tween_prop(prop: String, to: float, dur: float) -> void:
	await create_tween().tween_property(self, prop, to, dur * SLOW).finished


func _wait(s: float) -> void:
	await get_tree().create_timer(s * SLOW).timeout


## The character blinks red FLASH_BLINKS times (prop is hero_flash or monster_flash).
func _blink(prop: String) -> void:
	var f := func(t: float) -> void:
		var phase := fmod(t * FLASH_BLINKS, 1.0)
		set(prop, 1.0 if phase < 0.6 and t < 1.0 else 0.0)
	create_tween().tween_method(f, 0.0, 1.0, FLASH_TIME * SLOW)


## Keep the tween alive during recoil. On slow frames the break can
## finish first, so only wait if it is still running.
func _break_hero_heart() -> Tween:
	hero_break_i = fight.hero_hearts
	shown_hero_hearts = fight.hero_hearts
	hero_break = 0.0
	return _break_tween("hero_break")


func _break_monster_heart() -> Tween:
	broken_slots.clear()
	if _is_pair():
		for k in fight.foes.size():
			var left := int(fight.foes[k].hearts)
			for i in range(left, shown_foe_hearts[k]):
				broken_slots.append(_foe_row(k) + Vector2(36 * i, 0))
			shown_foe_hearts[k] = left
	else:
		for i in range(fight.monster_hearts, shown_monster_hearts):
			broken_slots.append(_monster_row() + Vector2(36 * i, 0))
	shown_monster_hearts = fight.monster_hearts
	monster_break = 0.0
	return _break_tween("monster_break")


func _break_tween(prop: String) -> Tween:
	var tw := create_tween()
	tw.tween_property(self, prop, 0.5, BREAK_TIME * SLOW * 0.5)
	tw.tween_callback(func() -> void: Beeper.tone(220.0, 0.15))  # the crack
	tw.tween_property(self, prop, 1.0, BREAK_TIME * SLOW * 0.5)
	tw.tween_callback(func() -> void: set(prop, -1.0))
	return tw


func needs_fast_frames() -> bool:
	return not choice.active


func _process(delta: float) -> void:
	_t += delta
	# between clips: the tired loop in the low-health phase
	var a := _active_anim() if anim != null else null
	if a != null and monster_state == "idle" and not a.playing(_t) and _is_low() and a.has("low"):
		a.play("low", _t, true)
	elif a != null and a.kind == "low" and not _is_low():
		a.stop()
	if OS.is_debug_build() and Input.is_action_just_pressed("debug"):
		debug_on = not debug_on
	if Input.is_action_just_pressed("repeat"):
		tutor.replay()
	queue_redraw()


## A tap on the talk box says the prompt again.
func _unhandled_input(event: InputEvent) -> void:
	if not Pointer.is_press(event) or bubble == "":
		return
	if BUBBLE_RECT.has_point(Pointer.local_pos(self, event)):
		get_viewport().set_input_as_handled()
		tutor.replay()


# --- Ellwynn's prompts and the taught fight steps (Phase 3) -----------------

## The fight opens: a monster (F1), or the miniboss's intro for its world
## and any matching dice lesson. For a new child the first fight (T9) or duel (T13) is taught:
## the shields glow and the hand runs along them once they show.
func _open_voice() -> void:
	Ellwynn.clear_prompt()
	if is_boss:
		Ellwynn.cue_play(EllwynnRef.world_cue("B1", world_id))  # the boss appears
	elif is_duel:
		var world := WorldTheme.world_of_monster(fight.monster_id)
		var lesson: bool = fight.supports_intro(Duel.rule_of(fight.monster_id))
		var cues := FirstTurn.miniboss_cues(world, lesson)
		tutor.event(cues[0])
		if cues.size() > 1:
			tutor.opening_lesson(cues[1], func() -> bool: return _swing <= 1 and fight.exchange_count == 0)
	var step: String = WEAPON_STEPS.get(weapon, "T13" if is_duel else "T9")
	# The first shield lesson already introduces the monster.
	if not tutor.begin(step, _shields_rect, "sweep_down") and not is_duel and not is_boss:
		tutor.event("F1")


func _roll_prompt() -> String:
	if extra_bash:
		return "P21"
	if weapon == "frost_wand" and fight.charge == 2:
		return "P18"
	if weapon == "warhammer" and fight.charge == 1:
		return "P19"
	if weapon == "boomerang" and fight.phase != Fight.Phase.BONUS:
		return "P20"
	return PHASE_CUES[fight.phase]


## A taught step that is on says it all.
func _swing_voice(prompt: String) -> void:
	if fight.phase == Fight.Phase.BASH and tutor.begin("T10", _shields_rect, "sweep_down"):
		return
	if tutor.steps.current != "":
		return
	var swing := _swing
	var still := func() -> bool: return swing == _swing and choice.active
	if fight.attack.kind == Attack.Kind.FACT:
		var id := FirstTurn.fact_cue(fight.attack.fact)
		if not tutor.taught(id) and Ellwynn.has_line(id):
			tutor.teach(id, still)
			return
	tutor.prompt(prompt, still)


## A shield picked in a taught step: the hand moves on to the green button.
func _on_shield_selected(_i: int) -> void:
	if tutor.steps.current != "":
		tutor.retarget(tutor.steps.current, func() -> Rect2: return choice.go_rect() if choice.active else Rect2(), "left")


## The four shields together, while they wait for a pick.
func _shields_rect() -> Rect2:
	if not shields_shown or not choice.active or retry_shown:
		return Rect2()
	var rs := _shield_rects()
	return (rs[0] as Rect2).merge(rs[rs.size() - 1])


# --- layout ----------------------------------------------------------------

func _shield_rects() -> Array:
	var out := []
	for i in 4:
		var cx := 480.0 + (i - 1.5) * SHIELD_GAP
		out.append(Rect2(Vector2(cx, SHIELD_Y) - SHIELD_SIZE / 2.0, SHIELD_SIZE))
	return out


## Where the attack dice sit. Sapling leaves room for "+ ? =" and the target.
func _dice_xs(atk) -> Array:
	if atk.kind == Attack.Kind.PLUS_MINUS and not _signed_lay.is_empty():
		return _signed_lay["xs"]
	if atk.kind == Attack.Kind.DIE_AND_TARGET:
		return [200.0]
	if atk.dice.size() == 2:
		return [400.0, 560.0]
	if atk.dice.size() > 2:
		var n: int = atk.dice.size()
		var out := []
		for i in n:
			out.append(480.0 + (i - (n - 1) / 2.0) * MANY_DICE_GAP)
		return out
	return [480.0]


# --- drawing ---------------------------------------------------------------

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(-480, -100, 1920, 740), Color(0.05, 0.03, 0.06))
	var shake := impact.shake(_t)
	draw_set_transform(shake)
	# Fight and treasure backgrounds use the 480x270 grid at 2x.
	draw_texture_rect(bg_tex, Rect2(0, 0, 960, 540), false)
	Ambient.room(self, bg_tex.resource_path, _t)  # embers, glints, mist: behind everything
	if is_boss:
		_draw_boss()  # big, so behind the hearts and the talk box
	draw_set_transform(Vector2.ZERO)
	var hero_row := Vector2(140, 30)
	_draw_hearts(hero_row, shown_hero_hearts, fight.hero_max_hearts)
	fx.draw_streak_counter(self, hero_row + Vector2(36 * fight.hero_max_hearts + 14, 0), _t)
	if door_alpha < 0.0 and _is_pair():
		# a row each, the king's over the queen's, dimmed once that foe is out
		for k in fight.foes.size():
			_draw_hearts(_foe_row(k), shown_foe_hearts[k], int(fight.foes[k]["max"]))
	elif door_alpha < 0.0:
		if _is_low():
			_draw_heart_beat(_monster_row(), shown_monster_hearts)
		_draw_hearts(_monster_row(), shown_monster_hearts, fight.monster_max_hearts)
	_draw_target(font)
	if door_alpha >= 0.0:
		_draw_door(door_alpha)
	draw_set_transform(shake)
	_draw_hero(HERO_POS + Vector2(hero_dx, hero_sink * 90.0 - hero_lift))
	if door_alpha < 0.0 and not is_boss:
		_draw_monster(font)
	if door_alpha < 0.0:
		_draw_weapon_fx()
	impact.draw(self, _t)
	fx.draw(self, _t)
	draw_set_transform(Vector2.ZERO)
	# the enemy's name on the world's plate, under it (the door to the boss says Boss)
	var name := ContentPack.enemy_name(fight.monster_id, Monsters.name_of(fight.monster_id)) if door_alpha < 0.0 else "Boss"
	if door_alpha < 0.0 and _is_pair():
		name = str(fight.active_foe()["name"])
	var fs := 22
	if is_boss and door_alpha < 0.0:
		name = boss_label
		fs = 20
	var w := maxf(font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 28.0, WorldFrame.min_width(world_id))
	var bh := maxf(34.0, WorldFrame.min_height(world_id))
	var name_x: float = MONSTER_POS.x + (PAIR_DX[fight.foe] if door_alpha < 0.0 and _is_pair() else 0.0)
	if is_boss:
		name_x = _boss_x()
	var nx := minf(name_x - w / 2.0, NAME_RIGHT - w)
	var box := Rect2(nx, MONSTER_POS.y + NAME_GAP, w, bh)
	if is_boss and door_alpha < 0.0:
		# on the floor right of the last shield: the boss fills the space above
		box = Rect2(BOSS_NAME_RIGHT - w, SHIELD_Y - bh / 2.0, w, bh)
		if box.end.x > _stage_right() - 8.0:
			# Narrow tablets crop the gutter beside the fourth answer.
			box = Rect2(380.0 - w / 2.0, 389.0 - bh / 2.0, w, bh)
	_panel(box, 12.0)
	_outlined(font, Vector2(box.position.x, _baseline(box, fs)), name, box.size.x, fs)
	if shields_shown or revealed:
		_draw_shields(font)
	# a breaking heart draws over everything
	if hero_break >= 0.0:
		_draw_breaking_heart(hero_row + Vector2(36 * hero_break_i, 0), hero_break)
	if monster_break >= 0.0:
		for slot in broken_slots:
			_draw_breaking_heart(slot, monster_break)
	if bubble != "":
		var bw := maxf(240.0, font.get_string_size(bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 40.0)
		var b := Rect2(480.0 - bw / 2.0, 12, bw, maxf(44.0, WorldFrame.min_height(world_id)))
		_panel(b, 16.0)
		_outlined(font, Vector2(b.position.x, _baseline(b, 28)), bubble, b.size.x, 28)
	if retry_shown:
		RoundBox.fill(self, RETRY_RECT, Color(0.2, 0.62, 0.3), 18.0)
		RoundBox.frame(self, RETRY_RECT, Color(0.07, 0.04, 0.08), 4.0, 18.0)
		_outlined(font, RETRY_RECT.position + Vector2(0, 64), "Try again", RETRY_RECT.size.x, 46)
	if debug_on:
		var atk = fight.attack
		var line := "dice %s target %d answer %d choices %s  hearts %d/%d" % [str(atk.dice), atk.target, atk.answer,
				str(atk.choices), fight.hero_hearts, fight.monster_hearts]
		draw_rect(Rect2(124, 186, 712, 20), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(128, 201), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 1, 0.6))


func _is_pair() -> bool:
	return is_duel and not fight.foes.is_empty()


func _monster_row() -> Vector2:
	return Vector2(824 - 36 * (fight.monster_max_hearts - 1), 30)


## The pair's hearts: one row per foe, right-aligned like the monster's.
func _foe_row(k: int) -> Vector2:
	return Vector2(824 - 36 * (int(fight.foes[k]["max"]) - 1), 30 + 38 * k)


## Sprout and Oak: the coloured sign between the two dice. Sapling: the die,
## then "+ ? =", then the target as dots.
func _draw_target(font: Font) -> void:
	var atk = fight.attack
	if atk.kind == Attack.Kind.FACT or not dice[0].visible or not dice[0].face_on:
		return
	if signed:
		_draw_signed(font, atk)
		return
	if atk.dice.size() == 2 and dice[1].face_on:
		var op := "-" if atk.kind == Attack.Kind.MOVE_AND_SLIP else "+"
		DiceDraw.draw_op(self, Vector2(480, DICE_Y), op, 40.0, _t)
	elif atk.dice.size() > 2:
		# three or four dice added: a "+" in each gap
		var xs := _dice_xs(atk)
		for i in range(1, atk.dice.size()):
			if dice[i].face_on:
				DiceDraw.draw_op(self, Vector2((xs[i - 1] + xs[i]) / 2.0, DICE_Y), "+", 30.0, _t)
	if atk.kind != Attack.Kind.DIE_AND_TARGET:
		return
	DiceDraw.draw_op(self, Vector2(282, DICE_Y), "+", 32.0, _t)
	var q := Rect2(312, DICE_Y - 34, 68, 68)
	RoundBox.fill(self, q, Color(0.25, 0.2, 0.18))
	RoundBox.frame(self, q, INK, 2.0)
	draw_string(font, q.position + Vector2(0, 50), "?", HORIZONTAL_ALIGNMENT_CENTER, q.size.x, 44, INK)
	draw_string(font, Vector2(388, DICE_Y + 16), "=", HORIZONTAL_ALIGNMENT_CENTER, 40, 40, INK)
	if is_duel and fight.target_as_numeral():
		# Ratatoskr writes the target too: "4 + ? = 7"
		draw_string_outline(font, Vector2(432, DICE_Y + 26), str(atk.target), HORIZONTAL_ALIGNMENT_CENTER, 120, 72, 7, Color(0.08, 0.04, 0.06))
		draw_string(font, Vector2(432, DICE_Y + 26), str(atk.target), HORIZONTAL_ALIGNMENT_CENTER, 120, 72, INK)
		return
	DiceDraw.draw_value(self, Vector2(492, DICE_Y), 56.0, atk.target)


## Level 2: "+" between the green dice, "-" before the red one, "=", then
## the black result die (a faint "?" until a green pip is tapped).
func _draw_signed(font: Font, atk) -> void:
	var lay := _signed_lay
	var n: int = atk.dice.size()
	if not dice[n - 1].visible or not dice[n - 1].face_on:
		return
	var sc: float = lay["scale"]
	for k in lay["ops"].size():
		DiceDraw.draw_op(self, Vector2(lay["ops"][k], DICE_Y), "-" if k == n - 2 else "+", 40.0 * sc, _t)
	var fs: int = lay["font"]
	var eq_x: float = lay["eq"]
	draw_string_outline(font, Vector2(eq_x - 40, DICE_Y + fs * 0.3), "=", HORIZONTAL_ALIGNMENT_CENTER, 80, fs, 8, Color(0.08, 0.04, 0.06))
	draw_string(font, Vector2(eq_x - 40, DICE_Y + fs * 0.3), "=", HORIZONTAL_ALIGNMENT_CENTER, 80, fs, INK)
	if result.value <= 0:
		var ans_x: float = lay["res"]
		draw_string_outline(font, Vector2(ans_x - 40, DICE_Y + fs * 0.36), "?", HORIZONTAL_ALIGNMENT_CENTER, 80, fs, 8, Color(0.08, 0.04, 0.06, 0.5))
		draw_string(font, Vector2(ans_x - 40, DICE_Y + fs * 0.36), "?", HORIZONTAL_ALIGNMENT_CENTER, 80, fs, Color(INK, 0.45))


func _draw_shields(font: Font) -> void:
	var rects := _shield_rects()
	var atk = fight.attack
	var size := SHIELD_TEX.get_size() * SHIELD_ART_SCALE
	for i in rects.size():
		var r: Rect2 = rects[i]
		var tint := Color.WHITE
		if revealed and i == atk.answer_index:
			tint = Color(1.25, 1.05, 0.45)
		elif revealed and i == picked:
			tint = Color(0.75, 0.4, 0.38)
		if clang > 0.0 and i == picked:
			tint = tint.lerp(Color(2.0, 2.0, 2.0), clang)
		var art := Rect2(r.get_center() - size / 2.0, size)
		var c := art.get_center() + Vector2(0, -10)
		var fg := Color(0.08, 0.06, 0.05)
		var edge := Color(1, 0.95, 0.85)
		if AnswerArt.has(weapon):
			# each shop weapon has its own answer art (same positions and tap areas)
			AnswerArt.draw(self, weapon, c, tint, _answer_state(i))
			c = AnswerArt.number_center(weapon, c)
			if AnswerArt.light_numbers(weapon):
				fg = Color(1, 0.97, 0.9)
				edge = Color(0.1, 0.04, 0.14)
		else:
			draw_texture_rect(SHIELD_TEX, art, false, tint)
		var v: int = atk.choices[i]
		if fight.choice_style == Fight.ChoiceStyle.NUMERALS:
			draw_string_outline(font, c + Vector2(-60, 22), str(v), HORIZONTAL_ALIGNMENT_CENTER, 120, 60, 6, edge)
			draw_string(font, c + Vector2(-60, 22), str(v), HORIZONTAL_ALIGNMENT_CENTER, 120, 60, fg)
		else:
			DiceDraw.draw_value(self, c, 44.0 if v <= 6 else 36.0, v)


## What the weapon's answer art shows right now (game/ui/answer_art.gd).
func _answer_state(i: int) -> Dictionary:
	var lit := 0.0
	if weapon == "acorn_shield" and fight.phase == Fight.Phase.BASH:
		lit = 2.0 if fight.charge == 1 else 1.0
	elif weapon == "magic_staff":
		lit = shown_charge
	return {
		"time": _t,
		"lit": lit,
		"frost": shown_charge if weapon == "frost_wand" else 0.0,
		"ready": weapon == "warhammer" and fight.charge == 1,
		"drawn": weapon == "bow" and fight.phase == Fight.Phase.SHOOT,
		"reverse": weapon == "boomerang" and fight.phase == Fight.Phase.BONUS,
		"slash": _t - slash_at if weapon == "sword" and i == picked else -1.0,
	}


## The glowing way on to the boss (the crossing's door, scroll_screen.gd)
## and a golden arrow pointing down at it with "GO!" on it.
func _draw_door(a: float) -> void:
	var base := MONSTER_POS
	var dark := Color(0.12, 0.07, 0.12, a)
	draw_rect(Rect2(base + Vector2(-50, -150), Vector2(100, 150)), dark)
	draw_arc(base + Vector2(0, -150), 50.0, PI, TAU, 24, dark, 20.0)
	var pulse := 0.6 + 0.4 * sin(_t * 3.0)
	draw_rect(Rect2(base + Vector2(-38, -140), Vector2(76, 140)), Color(1.0, 0.85, 0.4, 0.35 * pulse * a))
	draw_circle(base + Vector2(0, -170), 14.0, Color(1.0, 0.85, 0.3, pulse * a))
	var tip := base + Vector2(0, -196 + 8.0 * sin(_t * 4.0))
	var gold := Color(1.0, 0.8, 0.22, a)
	var light := Color(1.0, 0.94, 0.55, a)
	var edge := Color(0.42, 0.24, 0.05, a)
	var pts := PackedVector2Array([
		tip + Vector2(-58, -70), tip + Vector2(-82, -70), tip,
		tip + Vector2(82, -70), tip + Vector2(58, -70),
		tip + Vector2(58, -150), tip + Vector2(-58, -150),
	])
	var grown := Geometry2D.offset_polygon(pts, 6.0)
	draw_colored_polygon(grown[0] if grown.size() > 0 else pts, edge)
	draw_colored_polygon(pts, gold)
	var font := ThemeDB.fallback_font
	var at := tip + Vector2(-58, -92)
	draw_string_outline(font, at, "GO!", HORIZONTAL_ALIGNMENT_CENTER, 116, 44, 6, light)
	draw_string(font, at, "GO!", HORIZONTAL_ALIGNMENT_CENTER, 116, 44, edge)


## Light text with a dark outline, for the fiery boxes.
## The talk box and the name box: the world's pixel-art frame
## (game/ui/world_frame.gd), or the old fire box for a world without one.
func _panel(r: Rect2, radius: float) -> void:
	if not WorldFrame.draw(self, r, world_id):
		RoundBox.fire(self, r, _t, radius)


## The text's baseline so a line of `fs` sits in the middle of `r`.
func _baseline(r: Rect2, fs: int) -> float:
	return r.position.y + r.size.y / 2.0 + fs * 0.36


func _outlined(font: Font, pos: Vector2, text: String, width: float, size: int) -> void:
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 7, Color(0.08, 0.03, 0.03))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, INK)


## The low-health phase: a red glow beats behind the last hearts.
func _draw_heart_beat(row: Vector2, have: int) -> void:
	# the PixelLab heartbeat (art/fx/heart/pulse.png) behind each heart
	var pulse := FightFx.strip("heart/pulse")
	if not pulse.is_empty():
		var i := int(_t * float(pulse.get("fps", 10)))
		for k in have:
			fx.draw_frame(self, pulse, i, row + Vector2(36 * k, 0))
		return
	var beat := pow(maxf(0.0, sin(_t * 5.0)), 6.0)
	for i in have:
		draw_circle(row + Vector2(36 * i, 0), 18.0 + beat * 6.0, Color(1.0, 0.15, 0.1, 0.25 + 0.35 * beat))


## Pixel hearts at 32 px, full then empty.
func _draw_hearts(at: Vector2, have: int, total: int) -> void:
	for i in total:
		var c := at + Vector2(36 * i, 0)
		draw_texture(HEART_TEX if i < have else HEART_EMPTY_TEX, c - Vector2(16, 16))


## A lost heart, p from 0 to 1. Whole-pixel scales only (1x, 2x, 3x), so
## it stays crisp: swell to 2x, then 3x and shake, a white flash, then it
## splits down the middle and the halves tip apart and fall, fading.
func _draw_breaking_heart(slot: Vector2, p: float) -> void:
	var px := 3 if p >= 0.18 else 2
	var half := 16.0 * px
	# grow downward from the row so the big heart stays on screen
	var c := Vector2(slot.x, maxf(slot.y, half + 4.0)).round()
	if p < 0.5:
		if p >= 0.18:
			c += Vector2(roundf(sin(p * 120.0) * 3.0), 0)
		var glow := 1.0
		if p >= 0.42:
			glow = 2.2
		draw_texture_rect(HEART_TEX, Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), false, Color(glow, glow, glow))
		return
	var q := (p - 0.5) / 0.5            # 0..1 over the fall
	# the PixelLab break (art/fx/heart/break.png) from its crack on, at the
	# same whole-pixel size the heart swelled to
	var brk := FightFx.strip("heart/break")
	if not brk.is_empty():
		var n := int(brk.get("frames", 1))
		var first := mini(3, n - 1)
		fx.draw_frame(self, brk, first + mini(int(q * (n - first)), n - first - 1), c, px)
		return
	var spread := roundf(q * 40.0 + 6.0)
	var drop := roundf(q * q * 160.0)
	var a := 1.0 - q
	var src_l := Rect2(0, 0, 16, 32)
	var src_r := Rect2(16, 0, 16, 32)
	var size := Vector2(half, half * 2.0)
	draw_texture_rect_region(HEART_TEX, Rect2(c + Vector2(-half - spread, -half + drop), size), src_l, Color(1, 1, 1, a))
	draw_texture_rect_region(HEART_TEX, Rect2(c + Vector2(spread, -half + drop * 1.15), size), src_r, Color(1, 1, 1, a))


## The Wisp King and Queen have different sprite directions.
## The one whose turn it is moves, blinks and sinks; the other
## stands back a little dimmer. A beaten foe fades away.
func _draw_pair() -> void:
	for k in foe_tex.size():
		var t: Texture2D = foe_tex[k]
		var active: bool = k == fight.foe
		var a: float = (1.0 - float(foe_gone[k])) * (1.0 - monster_sink * 0.8)
		if a <= 0.01:
			continue
		var breathe := sin(_t * 2.2 + k * 1.3) * 4.0 if (not active or monster_state == "idle") else 0.0
		var c := MONSTER_POS + Vector2(PAIR_DX[k], 0)
		var sink := monster_sink
		if active:
			c.x += monster_dx
			c += impact.recoil(_t)
		c.y += sink * 60.0 - breathe
		var ts := t.get_size() * Look.CHAR_PX * Vector2(1.0 + sink * 0.3, 1.0 - sink * 0.7)
		var fid: String = str(fight.foes[k]["id"]) if k < fight.foes.size() else ""
		var tr := Rect2(c + Vector2(-ts.x / 2.0, -ts.y + 12.0), Vector2(ts.x * WorldTheme.face_left_sign(fid), ts.y))
		var tint := Color.WHITE if active else Color(0.78, 0.78, 0.86)
		if active:
			tint = tint.lerp(HIT_RED, monster_flash)
			if _is_low():
				tint = tint.lerp(HIT_RED, 0.12 * (0.5 + 0.5 * sin(_t * 5.0)))
				tr.position.x += roundf(sin(_t * 37.0) * 0.7)
		tint.a = a
		var fa: FighterAnim = foe_anims[k] if k < foe_anims.size() else null
		var drawn := false
		if fa != null and sink == 0.0:
			drawn = fa.draw(self, _t, Vector2(c.x - ts.x / 2.0, c.y - ts.y + 12.0), ts, tr.size.x < 0.0, tint)
		if not drawn:
			draw_texture_rect(t, tr, false, tint)
		if active:
			fx.draw_emote(self, "foe", Vector2(c.x, c.y - ts.y + 12.0), _t)


## The hero: it bobs a whole pixel while idle, blinks red when hit and
## squashes down when it collapses. The weapon (game/ui/rig.gd, the shield
## for now) sits in the grip hand every hero sprite has in the same place.
func _draw_hero(base: Vector2) -> void:
	var alpha := 1.0 - hero_sink * 0.7
	var tint := Color.WHITE.lerp(HIT_RED, hero_flash)
	tint.a = alpha
	# a 1-unit bob instead of a stretch, so the art stays on its pixel grid
	var bob := roundf((sin(_t * 2.4) * 0.5 + 0.5)) if hero_sink == 0.0 else 0.0
	var art := hero_tex.get_size()
	var size := art * Look.CHAR_PX * Vector2(1.0 + hero_sink * 0.3, 1.0 - hero_sink * 0.5)
	var feet := base + Vector2(0, 12)
	fx.draw_streak_aura(self, feet, art, _t)
	HeroFlair.draw(self, feet, art, _t)
	var rect := Rect2((feet - Vector2(size.x / 2.0, size.y + bob)).round(), size)
	# his shield (Terrence 2026-11-12): held in his hand, pushed out in front
	# to block a swing and to shield bash; it flashes on the clang
	var stint := tint.lerp(Color(2.0, 2.0, 2.0, alpha), clang * shield_up)
	var slot := "shield" if weapon == "basic_shield" else weapon
	var key := Rig.rig_key()
	if HeroSwing.has(key, weapon) and hero_sink == 0.0:
		# a full-body keyframed attack: the hero and weapon are one drawing
		var loaded: bool = weapon == "bow" and not arrow_gone and (fight.phase == Fight.Phase.SHOOT or load_at >= 0.0)
		var at := HeroSwing.pick(key, weapon, _t - swing_at, _t - hit_at, _t - load_at if loaded else -1.0)
		HeroSwing.draw(self, key, weapon, at[0], at[1], rect, tint)
		HeadTopper.draw(self, Vector2(rect.get_center().x, rect.position.y).round(), _t, "", alpha)
		return
	if weapon.ends_with("shield") and Rig.behind(slot):
		Rig.draw_weapon(self, rect, art, shield_up, stint, "", slot)
	draw_texture_rect(hero_tex, rect, false, tint)
	if weapon.ends_with("shield"):
		if not Rig.behind(slot):
			Rig.draw_weapon(self, rect, art, shield_up, stint, "", slot)
	elif weapon != "boomerang" or flight < 0.0:
		var grip := rect.position + Rig.grip("", art) * rect.size / art
		WeaponArt.held(self, weapon, grip.round(), shield_up, stint, fight.phase == Fight.Phase.SHOOT and flight < 0.0, _t)
	# the Level topper over the head (2026-12-21)
	HeadTopper.draw(self, Vector2(rect.get_center().x, rect.position.y).round(), _t, "", alpha)
	fx.draw_emote(self, "hero", Vector2(rect.get_center().x + 10.0, rect.position.y - 6.0), _t)


## The boss: its art 1:1, facing the hero as drawn (no mirror). It lunges,
## blinks red when hit and sinks away when beaten, like a monster.
func _draw_boss() -> void:
	if monster_tex == null:
		return
	var tint := Color.WHITE.lerp(HIT_RED, monster_flash)
	tint.a = 1.0 - monster_sink * 0.8
	var breathe := roundf(sin(_t * 1.6) * 3.0) if monster_state == "idle" else 0.0
	var ts := monster_tex.get_size() * Look.CHAR_PX
	var squash := Vector2(1.0 + monster_sink * 0.3, 1.0 - monster_sink * 0.7)
	var size := ts * squash
	var feet := Vector2(_boss_x() + monster_dx, BOSS_FEET_Y + monster_sink * 60.0 - breathe)
	if _is_low():
		tint = tint.lerp(HIT_RED, 0.12 * (0.5 + 0.5 * sin(_t * 5.0)))
		feet.x += roundf(sin(_t * 37.0) * 0.7)
	var tl := (feet - Vector2(size.x / 2.0, size.y)).round()
	if monster_sink > 0.0 or not anim.draw(self, _t, tl, ts, false, tint):
		draw_texture_rect(monster_tex, Rect2(tl, size), false, tint)
	# the emote sits over the boss's back, clear of the dice row
	fx.draw_emote(self, "foe", Vector2(feet.x + size.x * 0.1, feet.y - size.y + 10.0), _t)


## Main centers the 960px stage, cropping its sides on narrow tablets.
func _stage_right() -> float:
	return 480.0 + get_viewport_rect().size.x * 0.5


## Keep the boss anchored on narrow screens so its far side can extend offstage.
func _boss_x() -> float:
	if monster_tex == null:
		return BOSS_X
	return maxf(BOSS_X, roundf(BOSS_RIGHT - monster_tex.get_width() * Look.CHAR_PX / 2.0))


func _draw_weapon_fx() -> void:
	if flight >= 0.0:
		var p := 1.0 - absf(1.0 - flight)
		var from := HERO_POS + Vector2(42, -48)
		if HeroSwing.has(Rig.rig_key(), weapon):
			from = HERO_POS + Vector2(0, 12) + HeroSwing.shot_from(Rig.rig_key(), weapon, hero_tex.get_width(), Vector2(42, -60))
		var at := from.lerp(_hit_point(), p)
		if weapon == "boomerang":
			at.y -= sin(flight * PI) * 60.0
		WeaponArt.projectile(self, weapon, at, flight * TAU * 2 if weapon == "boomerang" else 0.0)
	if weapon == "frost_wand" and shown_charge > 1.0:
		var ice := Color(0.45, 0.95, 1.0, 0.85 * (shown_charge - 1.0))
		var c := _hit_point() + Vector2(monster_dx, 0)
		draw_circle(c, 74, Color(ice, ice.a * 0.25))
		draw_arc(c, 74, 0, TAU, 12, ice, 4.0)
		for k in 6:
			var flake := c + Vector2.from_angle(k * TAU / 6 + _t * 0.4) * 74
			for j in 3:
				var d := Vector2.from_angle(j * PI / 3) * 9
				draw_line(flake - d, flake + d, ice, 3.0)
	var count := 0
	var light := Color("ffbf44")
	match weapon:
		"magic_staff":
			count = 3
			light = Color("f591ff")
		"frost_wand":
			count = 2
			light = Color("53edff")
		"warhammer", "acorn_shield":
			count = 1
	if count > 0 and hero_sink <= 0 and monster_sink <= 0:
		var center := HERO_POS + Vector2(hero_dx + 80, -hero_tex.get_height() - 8 - hero_lift)
		WeaponArt.lights(self, center, count, shown_charge, light, release,
				Vector2(140 + 36 * (fight.hero_hearts - 1), 30), _t)


func _draw_monster(font: Font) -> void:
	if _is_pair():
		_draw_pair()
		return
	var base_col: Color = MONSTER_COLORS.get(fight.monster_id, Color(0.6, 0.2, 0.2))
	var col := base_col.lerp(Color(1.0, 0.1, 0.1), monster_flash * 0.8)
	col.a = 1.0 - monster_sink * 0.8
	var breathe := sin(_t * 2.2) * 4.0 if monster_state == "idle" else 0.0
	var size := MONSTER_SIZE * Vector2(1.0 + monster_sink * 0.3, 1.0 - monster_sink * 0.7)
	var c := MONSTER_POS + Vector2(monster_dx, monster_sink * 60.0 - breathe) + impact.recoil(_t)
	var r := Rect2(c - Vector2(size.x / 2.0, size.y), size)
	if monster_tex != null:
		# most art faces right; a negative width mirrors it to face the hero
		# (WorldTheme.FACES_LEFT are drawn as they are)
		var ts := monster_tex.get_size() * Look.CHAR_PX * Vector2(1.0 + monster_sink * 0.3, 1.0 - monster_sink * 0.7)
		# a mirrored rect spans position .. position + |size|, so this centers it on c
		var tr := Rect2(c + Vector2(-ts.x / 2.0, -ts.y + 12.0), Vector2(ts.x * WorldTheme.face_left_sign(fight.monster_id), ts.y))
		var tint := Color.WHITE.lerp(HIT_RED, monster_flash)
		if _is_low():
			# the low-health phase: a faint red pulse and a tremble
			tint = tint.lerp(HIT_RED, 0.12 * (0.5 + 0.5 * sin(_t * 5.0)))
			tr.position.x += roundf(sin(_t * 37.0) * 0.7)
		tint.a = col.a
		var drawn := false
		if monster_sink == 0.0:
			drawn = anim.draw(self, _t, tr.position, ts, tr.size.x < 0.0, tint)
		if not drawn:
			draw_texture_rect(monster_tex, tr, false, tint)
		fx.draw_emote(self, "foe", Vector2(c.x, c.y - ts.y + 12.0), _t)
		if debug_on:
			draw_string(font, Vector2(c.x - 100, c.y - ts.y + 44), monster_state, HORIZONTAL_ALIGNMENT_CENTER, 200, 18, Color(INK, col.a))
		return
	RoundBox.fill(self, r, col, 18.0)
	RoundBox.frame(self, r, Color(0.1, 0.05, 0.05, col.a), 3.0, 18.0)
	if fight.monster_id == "mimic":
		# a chest with teeth: the lid line and a row of fangs
		draw_line(r.position + Vector2(0, size.y * 0.35), r.position + Vector2(size.x, size.y * 0.35), Color(0.2, 0.1, 0.05, col.a), 4.0)
		for k in 5:
			var tx := r.position.x + 18 + k * (size.x - 36) / 4.0
			var ty := r.position.y + size.y * 0.35
			draw_colored_polygon(PackedVector2Array([Vector2(tx - 8, ty), Vector2(tx + 8, ty), Vector2(tx, ty + 16)]), Color(1, 1, 0.9, col.a))
	# angry eyes, looking at the hero
	var eye_y := r.position.y + size.y * 0.22
	for ex in [-30.0, 30.0]:
		var e := Vector2(c.x + ex, eye_y)
		draw_circle(e, 12.0, Color(1, 0.95, 0.6, col.a))
		draw_circle(e + Vector2(-4, 2), 5.0, Color(0, 0, 0, col.a))
		draw_line(e + Vector2(-16, -16 if ex < 0 else -8), e + Vector2(16, -8 if ex < 0 else -16), Color(0.1, 0, 0, col.a), 4.0)
	# the placeholder label: who it is and which reaction is playing
	draw_string(font, Vector2(r.position.x - 25, r.position.y - 8), monster_state, HORIZONTAL_ALIGNMENT_CENTER, size.x + 50, 18, Color(INK, col.a))
