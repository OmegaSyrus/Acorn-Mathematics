## The map (Terrence, 2026-11-07): the worlds left to right in play order
## (content/worlds.json), at the main menu's Level (Phase 1, 2026-11-16:
## Level N is one pass of all five worlds). Play on the main menu opens it,
## and it follows each area's boss. At its Level a world is unlocked when the
## one before it has been beaten there; the lock comes off with a little pop
## the first time (Lava's too, when a new Level opens). Tapping an open world
## plays it (a crossing in progress there picks up again); a locked world
## shakes its lock, and an unlocked world that isn't built yet says "Soon".
## Revamp 2026-12-21 (Terrence): each world is a miniature floating-island
## preview (PixelLab, art/worlds/<id>.png at 1 art px = 1 unit, a grey
## "-locked" twin while locked) bobbing over a soft shadow, with the hero in
## miniature (the half-size sprite) standing on the newest open world. No
## yellow highlights or borders: no gold path, no framed level mark, no
## per-level marks (the Scrapbook keeps the record). The boss's trophy still
## sits by a world beaten at this Level (Phase 6, game/ui/trophy.gd).
## A Level hero just won (Store.grant_level_rewards, after the boss that
## finished the Level) pops up first: "New hero!" with the hero, tap to go on.
extends Node2D

const Content := preload("res://logic/core/content.gd")

signal open_world(world: Dictionary)

const CozyScene := preload("res://game/ui/cozy_scene.gd")
const AreaFlow := preload("res://logic/path/area_flow.gd")
const ChoiceWidget := preload("res://game/ui/choice_widget.gd")
const RoundBox := preload("res://game/ui/round_box.gd")
const Look := preload("res://game/ui/look.gd")
const HeroFlair := preload("res://game/ui/hero_flair.gd")
const HeadTopper := preload("res://game/ui/head_topper.gd")
const CurrencyIcon := preload("res://game/ui/currency_icon.gd")
const Store := preload("res://logic/core/store.gd")
const Book := preload("res://logic/core/book.gd")
const Trophy := preload("res://game/ui/trophy.gd")
## The "New hero!" pop: a panel in the middle, tap anywhere to close it.
const POP := Rect2(282, 75, 396, 390)
const REWARD_ICONS := ["gems", "crystals", "brooches", "leaves", "feathers"]
const BURST_COLORS := [Color("#ff885c"), Color("#cba8ff"), Color("#6cdddb"), Color("#bce674"), Color("#88bdff")]
const EllwynnRef := preload("res://game/ellwynn.gd")
const Pointer := preload("res://game/ui/pointer.gd")
const GameMenu := preload("res://game/ui/game_menu.gd")
## The "Level N" title: a tap says the prompt again.
const TITLE_RECT := Rect2(300, 56, 360, 72)
const LEVELS := Content.LEVEL_COUNT

## Island middles, low and high in turn. The islands are 130 to 168 wide,
## so the edge ones reach about 85..875 (a 5:3 tablet shows it all).
const XS := [170.0, 325.0, 480.0, 635.0, 790.0]
const YS := [340.0, 212.0, 340.0, 212.0, 340.0]
## An island without art (a world added later) is a circle this big.
const R := 66.0
## Each island bobs this many units, out of step with its neighbours.
const BOB := 3.0
const INK := Color(0.96, 0.94, 0.9)
const DARK := Color(0.07, 0.04, 0.08)
const LOCKED := Color(0.32, 0.3, 0.33)
const GOLD := Color(1.0, 0.8, 0.2)  # the pop's stars and title only
const SHAKE_S := 0.45

var save: Dictionary
var worlds: Array = []
var choice: ChoiceWidget
var _t := 0.0
var _shake := {}  # world index -> seconds left
var fresh_unlock := -1  # a world whose lock just came off (pops on show), -1 = none
var _unlock := 0.0      # 0..1 the lock popping off
var level := 1          # the main menu's level number
var _art := {}          # world id -> [open texture, locked texture]
var new_heroes: Array = []  # Level heroes just won, shown one by one before the map
var _pop_hero := ""         # the hero in the pop now, "" for none
var _pop_topper := ""       # the Level topper won with it, "" for none
var _topper_name := ""
var _pop := 0.0             # 0..1 the pop growing in
var _reward_level := 0
var _reward_name := ""
var _party_start := 0.0
var _sneeze_at := -10.0
var _last_pat := -10.0
var _pats := 0
## What Ellwynn says first, after a boss (Ellwynn.after_boss_lines): [[cue, take]],
## with "Pick a world!" (P1) available by tapping.
var lines: Array = []
var _picked := false
var access: RefCounted


func setup(profile: Dictionary, world_list: Array, just_unlocked := -1, menu_level := 1, heroes := []) -> void:
	save = profile
	new_heroes = heroes
	Look.apply(profile)  # a topper just won goes straight on
	worlds = world_list.slice(0, XS.size())
	fresh_unlock = just_unlocked
	level = clampi(menu_level, 1, LEVELS)
	for w in worlds:
		var id := String(w["id"])
		var path := "res://art/worlds/%s.png" % id
		if ResourceLoader.exists(path):
			_art[id] = [load(path), load("res://art/worlds/%s-locked.png" % id)]


func _ready() -> void:
	add_child(CozyScene.make(0.64))  # the cozy oak den, dim so the islands stand out
	choice = ChoiceWidget.new()
	add_child(choice)
	var rects := []
	for i in worlds.size():
		rects.append(node_rect(i))
	var here := _hero_at()
	for pop in Store.reward_pops(Store.catalog(), new_heroes):
		await _show_new_hero(pop[0], pop[1])
	# Later levels earn the five world trophies without another shop item.
	for line in lines:
		if line[0] == "L4" and int(line[1]) > 6:
			await _show_new_hero("", "", int(line[1]))
	if fresh_unlock >= 0:
		await get_tree().create_timer(0.5).timeout
		Beeper.good()
		await create_tween().tween_property(self, "_unlock", 1.0, 0.8).finished
	_speak()
	while true:
		choice.present(rects, here)
		var i: int = await choice.picked
		var ell := EllwynnRef.here(self)
		if _open(i):
			_picked = true
			Beeper.good()
			open_world.emit(worlds[i])
			return
		Beeper.bad()
		_shake[i] = SHAKE_S
		if ell != null and _included(i) and not _unlocked(i):
			ell.prompt("P2")  # locked: beat the one before it first


## After a boss, her lines in turn (L1 to L5). Each
## waits for the one before (the menu's "Let's go!" too), and stops once a
## world is picked or the map is gone.
func _speak() -> void:
	var ell := EllwynnRef.here(self)
	if ell == null:
		return
	for l in lines:
		await ell.wait_quiet()
		if _picked or not is_inside_tree():
			return
		if int(l[1]) > 0:
			ell.cue_take(String(l[0]), int(l[1]))
		elif lines.size() > 1:
			ell.event_line(String(l[0]))
		else:
			ell.cue_play(String(l[0]))
	if not lines.is_empty():
		ell.remember_prompt("P1")
		return
	await ell.wait_quiet()
	if _picked or not is_inside_tree():
		return
	ell.prompt("P1")


## What a controller's B taps (game/pad_cursor.gd): the corner menu button,
## where Main Menu is.
func pad_back_rect() -> Rect2:
	return GameMenu.button_rect(get_viewport()) if _pop_hero == "" else Rect2()


func _unhandled_input(event: InputEvent) -> void:
	if not Pointer.is_press(event) or _pop_hero != "":
		return
	var p := Pointer.local_pos(self, event)
	# Only the exposed part of the sprite reacts. The world button below
	# it always opens the world, even during a sneeze.
	var here := _hero_at()
	var size := Look.hero_texture_half().get_size()
	var head := Rect2(_hero_foot(here) - Vector2(size.x / 2, size.y), size)
	if head.has_point(p) and not node_rect(here).grow(ChoiceWidget.PAD).has_point(p):
		get_viewport().set_input_as_handled()
		_pat_hero()
	elif TITLE_RECT.has_point(p):
		var ell := EllwynnRef.here(self)
		if ell != null and ell.replay_prompt():
			get_viewport().set_input_as_handled()


func _pat_hero() -> void:
	if _t - _sneeze_at < 0.7:
		return
	_pats = _pats + 1 if _t - _last_pat < 1.1 else 1
	_last_pat = _t
	if _pats < 3:
		Beeper.play("hop", -5.0, 1.0 + 0.2 * _pats)
	else:
		_pats = 0
		_sneeze_at = _t
		Beeper.play("hero_sneeze" if Beeper.has_sound("hero_sneeze") else "poof")


## The hero stands on the island's top, riding its bob.
func _hero_foot(here: int) -> Vector2:
	return _island_mid(here) + Vector2(0, -roundf(_island_size(here).y * 0.02))


## Where island i's middle is now: its spot plus its bob, in whole units.
func _island_mid(i: int) -> Vector2:
	return Vector2(XS[i], YS[i] + roundf(sin(_t * 1.6 + i * 1.3) * BOB))


## "New hero!": the hero grows in on a panel with a chime and sparkles,
## wearing the Level's topper when one came with it; a tap anywhere
## (after the usual lockout) closes it.
func _show_new_hero(id: String, topper := "", completed := 0) -> void:
	var cat := Store.catalog()
	_pop_hero = id if id != "" else Look.hero_id
	_pop_topper = topper
	var item := Store.item(cat, id if id != "" else topper)
	_reward_level = completed if completed else Store.reward_level(item)
	_reward_name = str(Store.item(cat, id).get("name", "")) if id != "" else ""
	_topper_name = str(Store.item(cat, topper).get("name", "")) if topper != "" else ""
	_pop = 0.0
	await get_tree().create_timer(0.3).timeout
	_party_start = _t
	var cue := "level_finale" if _reward_level == LEVELS else "level_fanfare"
	Beeper.play(cue if Beeper.has_sound(cue) else "win")
	Beeper.gems(4)
	var reveal := create_tween()
	reveal.tween_property(self, "_pop", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	choice.show_highlight = false
	choice.present([Rect2(-480, -100, 1920, 740)])
	await choice.picked
	reveal.kill()
	choice.show_highlight = true
	Beeper.tone(660.0, 0.08)
	_pop_hero = ""
	_pop_topper = ""


## Island i's art size (a circle's box when it has none).
func _island_size(i: int) -> Vector2:
	var id := String(worlds[i]["id"])
	return _art[id][0].get_size() if _art.has(id) else Vector2(R * 2, R * 2)


## Where island i's shadow (and so its name) sits.
func _floor_y(i: int) -> float:
	return YS[i] + _island_size(i).y / 2.0 + 8.0


## The tap area of world i (the island, its shadow and its name).
func node_rect(i: int) -> Rect2:
	var size := _island_size(i)
	var top: float = YS[i] - size.y / 2.0 - 4.0
	return Rect2(XS[i] - size.x / 2.0, top, size.x, _floor_y(i) + 50.0 - top)


func _open(i: int) -> bool:
	return _included(i) and AreaFlow.world_open(save, worlds, i, level)


func _unlocked(i: int) -> bool:
	return _included(i) and AreaFlow.world_unlocked(save, worlds, i, level)


func _included(i: int) -> bool:
	return access == null or access.allows_world(worlds[i], level)


## The hero stands on the last open world.
func _hero_at() -> int:
	var at := 0
	for i in worlds.size():
		if _open(i):
			at = i
	return at


func needs_fast_frames() -> bool:
	return (fresh_unlock >= 0 and _unlock < 1.0) or (not _pop_hero.is_empty() and _t - _party_start < 2.0)


func _process(delta: float) -> void:
	_t += delta
	for k in _shake.keys():
		_shake[k] -= delta
		if _shake[k] <= 0.0:
			_shake.erase(k)
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	_label(font, Vector2(120, 110), 720, "Level %d" % level, 56, Color(1.0, 0.7, 0.3))
	if access != null and not access.full:
		_label(font, Vector2(120, 519), 720, "Lava Caves level 1 is free. Full game in Grown-ups.", 21, INK)
	var here := _hero_at()
	for i in worlds.size():
		_draw_world(font, i)
	var tex := Look.hero_texture_half()
	var foot := _hero_foot(here)
	var puff := (_t - _sneeze_at) / 0.65
	foot.y -= 9.0 * sin(PI * clampf((_t - _last_pat) / 0.28, 0.0, 1.0))
	if puff < 1.0:
		foot.x -= 10.0 * sin(PI * sqrt(puff))
		var nose := foot + Vector2(tex.get_width() * 0.45, -tex.get_height() * 0.52)
		for k in 9:
			var offset := Vector2(42 + (k % 3) * 9, (k - 4) * 7 - puff * 20) * puff
			draw_circle(nose + offset, (1.0 - puff) * (3 + k % 3), Color(INK, 1.0 - puff))
	# a little shadow where the miniature hero stands, so it reads on busy art
	draw_set_transform(foot + Vector2(0, -1), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, tex.get_width() * 0.42, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
	HeroFlair.draw(self, foot, tex.get_size(), _t)
	draw_texture(tex, (foot - Vector2(tex.get_width() / 2.0, tex.get_height())).round())
	HeadTopper.draw(self, (foot - Vector2(0, tex.get_height())).round(), _t)
	if _pop_hero != "":
		_draw_new_hero(font)


## The pop: dims the map, a panel with "New hero!", the hero at 1:1 on a
## glow with stars turning round it.
func _draw_new_hero(font: Font) -> void:
	if _pop <= 0.0:
		return
	draw_rect(Rect2(-480, -100, 1920, 740), Color(0.03, 0.02, 0.08, 0.82 * _pop))
	_draw_fireworks(_t - _party_start)
	var s := maxf(_pop, 0.01)
	var c := POP.get_center()
	draw_set_transform(c, 0.0, Vector2(s, s))
	var r := Rect2(-POP.size / 2.0, POP.size)
	RoundBox.button(self, r, Color(0.16, 0.11, 0.1), 24.0)
	var title := "Level %d clear!" % _reward_level if _reward_level else "New hero!"
	_label(font, Vector2(r.position.x, r.position.y + 54), r.size.x, title, 40, GOLD)
	for i in 5:
		Trophy.draw(self, Vector2((i - 2) * 42 - 14, r.position.y + 72), true, 2)
	var feet := Vector2(0, r.end.y - 108)
	draw_circle(feet + Vector2(0, -60), 82.0, Color(1.0, 0.85, 0.4, 0.18))
	for k in 6:
		var a := _t * 1.2 + TAU * k / 6.0
		_draw_star(feet + Vector2(116.0 * cos(a), -60.0 + 88.0 * sin(a)), 10.0)
	draw_set_transform(Vector2.ZERO)
	if _pop < 0.98:
		return
	var won := PackedStringArray()
	if _reward_name == "" and _topper_name == "":
		won.append("All five worlds cleared!")
	if _reward_name != "":
		won.append("New hero: " + _reward_name)
	if _topper_name != "":
		won.append(("+ " if _reward_name != "" else "New: ") + _topper_name)
	var size := 30
	while size > 18 and font.get_string_size(" ".join(won), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > POP.size.x - 24:
		size -= 1
	_label(font, Vector2(POP.position.x, POP.end.y - 48), POP.size.x, " ".join(won), size, GOLD)
	_label(font, Vector2(POP.position.x, POP.end.y - 16), POP.size.x, "Tap to continue", 20, INK)
	# the hero at 1:1 (never scaled, Look.CHAR_PX), once the panel is full size
	var tex := Look.hero_texture(_pop_hero)
	var bob := absf(sin(_t * 3.0)) * 4.0
	var at := c + feet - Vector2(tex.get_width() / 2.0, tex.get_height() + bob)
	draw_set_transform(c + feet + Vector2(0, -2), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	draw_texture(tex, at.round())
	HeadTopper.draw(self, (c + feet - Vector2(0, tex.get_height() + bob)).round(), _t, _pop_topper)


## Each world gets a burst and its own currency. The shower is purely
## decorative. Time-based paths leave the gameplay RNG and save alone.
func _draw_fireworks(elapsed: float) -> void:
	var finale := _reward_level == LEVELS
	for i in REWARD_ICONS.size():
		var age := elapsed - 0.21 * i
		if age < 0.0:
			continue
		var side := -1 if i % 2 == 0 else 1
		var origin := Vector2(480 + side * (270 + 14 * (i % 3)), 130 + 132 * (i >> 1))
		var phase := fmod(age, 2.6)
		if phase < 1.1:
			var count := 20 if finale else 12
			for j in count:
				var v := Vector2.from_angle(TAU * j / count) * (80 + 30 * (j % 2))
				var p := origin + v * (1.0 - exp(-3.0 * phase)) + Vector2.DOWN * 68.0 * phase * phase
				var color: Color = GOLD if finale and j % 2 else BURST_COLORS[i]
				draw_rect(Rect2(p.round(), Vector2(6, 6)), Color(color, 1.0 - phase / 1.1))
		for j in (6 if finale else 3):
			var fall := fmod(age * 0.46 + j * 0.39, 1.0)
			var x := 480 + side * (222 + (i * 31 + j * 43) % 120 + 10 * sin(fall * TAU))
			CurrencyIcon.draw(self, REWARD_ICONS[i], Vector2(x, -18 + fall * 576), 24)


func _draw_world(font: Font, i: int) -> void:
	var w: Dictionary = worlds[i]
	var id := String(w["id"])
	var open := _unlocked(i)
	var popping := i == fresh_unlock and _unlock < 1.0
	var c := _island_mid(i)
	if _shake.has(i):
		c.x += roundf(sin(_shake[i] * 60.0) * 6.0 * (_shake[i] / SHAKE_S))
	# a soft shadow on the floor, smaller as the island rises
	var lift: float = (c.y - YS[i]) / BOB  # -1 up .. 1 down
	var floor_y := _floor_y(i)
	draw_set_transform(Vector2(XS[i], floor_y), 0.0, Vector2(1.0, 0.2))
	draw_circle(Vector2.ZERO, _island_size(i).x * 0.36 + 3.0 * lift, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
	if _art.has(id):
		var tex: Texture2D = _art[id][0]
		var at := (c - tex.get_size() / 2.0).round()
		if not open:
			draw_texture(_art[id][1], at)
		elif popping:
			# colour comes back as the lock lifts off, the first time
			draw_texture(_art[id][1], at)
			draw_texture(tex, at, Color(1, 1, 1, _unlock))
		else:
			draw_texture(tex, at)
	else:
		var rgb: Array = w.get("color", [0.8, 0.6, 0.4])
		draw_circle(c, 52.0, Color(rgb[0], rgb[1], rgb[2]) if open else LOCKED)
	if not open:
		_draw_lock(c)
	elif popping:
		_draw_lock(c + Vector2(0, -_unlock * 70.0), 1.0 - _unlock)
	elif Book.trophy_at(save, id, level):
		# the boss's trophy, by the island's lower right
		Trophy.draw(self, (c + _island_size(i) * Vector2(0.3, 0.26) - Trophy.size(3) / 2.0).round(), true, 3)
	# the name under the shadow, a word per line
	var words: PackedStringArray = String(w["name"]).split(" ")
	if words.size() == 2 and words[0].length() <= 3:
		words = PackedStringArray([w["name"]])
	for k in words.size():
		_label(font, Vector2(XS[i] - 90, floor_y + 24 + k * 27), 180, words[k], 26,
				INK if open else Color(0.62, 0.6, 0.62))
	if open and not w.has("area") and not popping:
		_label(font, Vector2(c.x - 60, c.y + 9), 120, "Soon", 26, INK)


## A padlock: a dark body and a shackle over it.
func _draw_lock(c: Vector2, a := 1.0) -> void:
	draw_arc(c + Vector2(0, -6), 14.0, PI, TAU, 16, Color(DARK, a), 7.0)
	RoundBox.fill(self, Rect2(c + Vector2(-20, -6), Vector2(40, 30)), Color(DARK, a), 6.0)
	draw_circle(c + Vector2(0, 7), 4.0, Color(LOCKED, a))


func _draw_star(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI / 2.0 + k * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	var outline := PackedVector2Array(pts)
	outline.append(pts[0])
	draw_colored_polygon(pts, GOLD)
	draw_polyline(outline, DARK, 3.0)


func _label(font: Font, at: Vector2, w: float, text: String, size: int, col: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 7, DARK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)
