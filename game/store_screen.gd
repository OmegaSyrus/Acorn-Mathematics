## The store (2026-11-05, Terrence): spend gems on heroes and dice skins.
## Two tabs (heroes, dice) of big cards, four by two a page with a page arrow
## at each side when a tab holds more (2026-12-21), all inside what a 4:3
## tablet shows (x 120..840). Each dice card shows the skin's own ROLL badge. Each card: the picture, the price with its
## currency's icon, and what a tap does:
##   a green "Buy" (enough gems): the first tap picks it and a big Buy
##     button pops up, the second tap buys (with a chime) and puts it on;
##   a grey "Buy" (not enough yet): the card shakes;
##   a lock (a currency the game can't give yet): the card shakes;
##   a blue "Use" (owned): puts it on; a check mark: in use.
## Weapons have four wide cards per row to explain their rules.
## The gold cup holds the Level heroes:
## not bought, each won by the first full pass of its Level. Until then its
## card shows a lock and "Level N" where a price would be, and shakes.
## Under each Level hero, the Level's topper (2026-12-21), the thing that
## floats over the hero's head; "None" at the end of the top row takes it off.
## All rules live in logic/core/store.gd; the catalog is content/store.json.
extends Node2D

signal back

const CozyScene := preload("res://game/ui/cozy_scene.gd")
const Store := preload("res://logic/core/store.gd")
const SaveStore := preload("res://game/save_store.gd")
const ChoiceWidget := preload("res://game/ui/choice_widget.gd")
const Oak := preload("res://game/ui/oak.gd")
const DiceSkins := preload("res://game/ui/dice_skins.gd")
const DiceEffects := preload("res://game/ui/dice_effects.gd")
const Look := preload("res://game/ui/look.gd")
const WeaponArt := preload("res://game/ui/weapon_art.gd")
const GEM_TEX := preload("res://art/lava/gem.png")
const CurrencyIcon := preload("res://game/ui/currency_icon.gd")
const Trophy := preload("res://game/ui/trophy.gd")
const EllwynnRef := preload("res://game/ellwynn.gd")
const HeadTopper := preload("res://game/ui/head_topper.gd")

## Leave room for the five balances at the top right.
const BACK_RECT := Rect2(128, 10, 112, 80)
const TAB_RECTS := {"hero": Rect2(246, 10, 74, 80), "dice": Rect2(326, 10, 74, 80),
		"weapon": Rect2(406, 10, 74, 80), "level": Rect2(486, 10, 74, 80)}
const GEMS_BOX := Rect2(564, 8, 272, 88)
const GEMS_STEP := 80.0
## Eight cards a page between two page arrows (2026-12-30: four wide cards a
## row, so the widest hero stands inside the oak rim; it was six).
const COLS := 4
const PER_PAGE := 8
const CARD := Vector2(136, 207)
const GAP := 4.0
const GRID_X := 204.0
const WEAPON_GRID_X := 128.0
const PREV_RECT := Rect2(128, 100, 72, 418)
const NEXT_RECT := Rect2(764, 100, 72, 418)
const GRID_YS := [100.0, 311.0]
const INK := Color(0.96, 0.94, 0.9)
const DARK := Color(0.07, 0.04, 0.08)
const BG := Color(0.13, 0.09, 0.08)
const CARD_COL := {
	Store.EQUIPPED: Color(0.27, 0.42, 0.28),
	Store.OWNED: Color(0.42, 0.36, 0.33),
	Store.BUY: Color(0.46, 0.28, 0.6),
	Store.SHORT: Color(0.3, 0.26, 0.26),
	Store.LOCKED: Color(0.19, 0.17, 0.2),
	Store.LEVEL: Color(0.22, 0.19, 0.16),
}
const BUY_GREEN := Color.TRANSPARENT  # the plank art's own leaf green
const USE_BLUE := Color(0.35, 0.62, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const SHAKE_S := 0.45

var save: Dictionary
var persist := true       # false: stills and tests leave the profile file alone
var cat: Dictionary
var _next_greeting_ms := 0
var tab := "hero"
var page := 0             # which twelve cards of the tab show
var selected := ""        # a Buy card tapped once: its big Buy button shows
var targets: Array = []   # [{rect, what: back|tab|card|buy, id}]
var choice: ChoiceWidget
var shown_gems := 0.0     # gems as counted on screen (the tests read it)
var shown := {}           # currency id -> balance as counted on screen
var _shake := {}          # item id -> seconds of shake left
var _pop := {}            # item id -> seconds of pop left (bought / put on)
var _sparks: Array = []   # [{pos, vel, life, col}]
var _t := 0.0


func setup(profile: Dictionary) -> void:
	save = profile


## What a controller's B taps (game/pad_cursor.gd).
func pad_back_rect() -> Rect2:
	return BACK_RECT


func _ready() -> void:
	add_child(CozyScene.make(0.42))  # the cozy oak den behind the screen
	cat = Store.catalog()
	shown_gems = Store.balance(save, "gems")
	for cid in Store.open_currencies(cat):
		shown[cid] = float(Store.balance(save, cid))
	choice = ChoiceWidget.new()
	add_child(choice)
	# the highlight (keyboard and pad) starts on the hero in use, on the
	# Level tab when it is a Level hero
	var hero := Store.equipped(cat, save, "hero")
	if Store.reward_level(Store.item(cat, hero)) > 0:
		tab = "level"
	_page_to(hero)
	_present({"what": "card", "id": hero})
	_loop()
	# the Shop's prompt (P13), once the Shop tap's cheer (M5) is done
	var ell := EllwynnRef.here(self)
	if ell != null:
		await ell.wait_quiet(3.0)
		if is_inside_tree():
			ell.prompt("P13")


## Her line for something done here (S1 bought, S2 not enough, S3 Use).
func _voice(cue: String) -> void:
	var ell := EllwynnRef.here(self)
	if ell != null:
		ell.cue_play(cue)


## What a controller's L1 and R1 tap: the tab before or after this one.
func pad_shoulder(step: int) -> Rect2:
	var tabs: Array = TAB_RECTS.keys()
	return TAB_RECTS[tabs[posmod(tabs.find(tab) + step, tabs.size())]]


func _loop() -> void:
	while true:
		var i: int = await choice.picked
		var t: Dictionary = targets[i]
		match t["what"]:
			"back":
				Beeper.tone(440.0, 0.08)
				back.emit()
				return
			"tab":
				if t["id"] != tab:
					tab = t["id"]
					selected = ""
					page = 0
					Beeper.tone(523.0, 0.07)
			"page":
				var n := pages()
				page = clampi(page + (1 if t["id"] == "next" else -1), 0, n - 1)
				selected = ""
				Beeper.tone(587.0 if t["id"] == "next" else 494.0, 0.07)
			"buy":
				_buy(t["id"])
			"card":
				_tap_card(t["id"])
		_present(t)


# Let a child hear their hero again by tapping the equipped card.
func _greet(id: String) -> bool:
	if Store.item(cat, id).get("kind") != "hero":
		return false
	var now := Time.get_ticks_msec()
	if now < _next_greeting_ms:
		return true
	_next_greeting_ms = now + 950
	var voice := "robodragon" if id.begins_with("bolt_") else id
	return Beeper.play("hero_" + voice, -6.0) != null


func _tap_card(id: String) -> void:
	match Store.state(cat, save, id):
		Store.BUY:
			if selected == id:
				_buy(id)
			else:
				selected = id
				if DiceEffects.THEMES.has(id):
					_pop[id] = 0.6
				Beeper.tone(523.0, 0.07)
				get_tree().create_timer(0.08).timeout.connect(Beeper.tone.bind(784.0, 0.09))
		Store.OWNED:
			selected = ""
			Store.equip(cat, save, id)
			_saved()
			_pop[id] = 0.5
			if not _greet(id):
				Beeper.play("equip", -3.0)
				_voice("S3")
		Store.EQUIPPED:
			selected = ""
			_pop[id] = 0.35
			if not _greet(id):
				Beeper.tone(660.0, 0.08)
		_:
			# not yet: too dear, or a currency the game can't give yet
			selected = ""
			if Store.state(cat, save, id) == Store.SHORT:
				_voice("S2")
			_shake[id] = SHAKE_S
			Beeper.tone(196.0, 0.16, -10.0)
			get_tree().create_timer(0.15).timeout.connect(Beeper.tone.bind(165.0, 0.2, -10.0))


## Buys and puts it on straight away (a child who buys the slime wants to
## play the slime), with a chime, sparkles and the gem count running down.
func _buy(id: String) -> void:
	selected = ""
	if not Store.buy(cat, save, id):
		_shake[id] = SHAKE_S
		return
	Store.equip(cat, save, id)
	_saved()
	_pop[id] = 0.6
	Beeper.play("buy")
	Beeper.gems(5)
	_voice("S1")
	var c := _card_rect(_tab_items().find(Store.item(cat, id))).get_center()
	for k in 26:
		var a := TAU * k / 26.0 + randf() * 0.2
		_sparks.append({"pos": c, "vel": Vector2(cos(a), sin(a)) * randf_range(140.0, 320.0), "life": randf_range(0.6, 1.0),
				"col": [GOLD, Color(1, 1, 1), Color(0.6, 0.9, 1.0), Color(1.0, 0.6, 0.85)][k % 4]})
	create_tween().tween_property(self, "shown_gems", float(Store.balance(save, "gems")), 0.7)
	var cid: String = Store.item(cat, id)["price"]["currency"]
	var from: float = shown.get(cid, 0.0)
	var to := float(Store.balance(save, cid))
	create_tween().tween_method(func(v: float) -> void: shown[cid] = v, from, to, 0.7)


func _saved() -> void:
	if persist:
		SaveStore.write(save)
	Look.apply(save)


func _tab_items() -> Array:
	if tab == "level":
		return _level_pages(Store.level_tab_items(cat))
	return Store.shop_items(cat, tab)


## The Level tab's list (six heroes, "None", six toppers) dealt into pages of
## four columns, each topper still under its own hero: Levels 1 to 4, then
## 5, 6 and "None".
func _level_pages(flat: Array) -> Array:
	var top := flat.slice(0, 7)
	var under := flat.slice(7)
	var out := []
	for from in range(0, top.size(), COLS):
		for row in [top, under]:
			for k in range(from, from + COLS):
				out.append(row[k] if k < row.size() else {})
	return out


## How many pages the tab has (one at least).
func pages() -> int:
	return maxi(1, ceili(_tab_items().size() / float(_per_page())))


func _per_page() -> int:
	return PER_PAGE


## The cards on the page showing.
func _page_items() -> Array:
	return _tab_items().slice(page * _per_page(), (page + 1) * _per_page())


## Opens the page that holds an item of the tab showing.
func _page_to(id: String) -> void:
	var at := _tab_items().find(Store.item(cat, id))
	page = maxi(0, at) / _per_page()


func _card_rect(i: int) -> Rect2:
	if tab == "weapon":
		return Rect2(WEAPON_GRID_X + 179 * (i % 4), GRID_YS[i / 4], 171, CARD.y)
	i = i % _per_page()
	var col := i % COLS
	var row := i / COLS
	return Rect2(GRID_X + col * (CARD.x + GAP), GRID_YS[mini(row, 1)], CARD.x, CARD.y)


## The Buy button of a picked card.
func _buy_rect(i: int) -> Rect2:
	var r := _card_rect(i)
	if tab == "weapon":
		return Rect2(r.end.x - 98, r.end.y - 52, 82, 36)
	return Rect2(r.position.x + 14, r.end.y - 55, r.size.x - 29, 40)


## Rebuilds the targets (the Buy button first, so it wins where it overlaps
## its card) and hands them to the choice widget, the highlight on the
## target picked last (`last`, a target dictionary).
func _present(last: Dictionary) -> void:
	targets = []
	var items := _page_items()
	if selected != "":
		var si := items.find(Store.item(cat, selected))
		if si >= 0:
			targets.append({"rect": _buy_rect(si), "what": "buy", "id": selected})
	targets.append({"rect": BACK_RECT, "what": "back", "id": ""})
	for k in TAB_RECTS:
		targets.append({"rect": TAB_RECTS[k], "what": "tab", "id": k})
	if page > 0:
		targets.append({"rect": PREV_RECT, "what": "page", "id": "prev"})
	if page < pages() - 1:
		targets.append({"rect": NEXT_RECT, "what": "page", "id": "next"})
	for i in items.size():
		if items[i].is_empty():
			continue  # a gap in the Level tab
		targets.append({"rect": _card_rect(i), "what": "card", "id": items[i]["id"]})
	var rects := []
	for t in targets:
		rects.append(t["rect"])
	choice.present(rects, _index_of(last))


## Where the target picked last sits in the new list: a card just picked
## for buying hands it to its Buy button, a Buy button once used to its card.
func _index_of(t: Dictionary) -> int:
	var what: String = "card" if t["what"] == "buy" else t["what"]
	if selected != "" and what == "card" and t["id"] == selected:
		return 0
	for i in targets.size():
		if targets[i]["what"] == what and targets[i]["id"] == t["id"]:
			return i
	return 0


func needs_fast_frames() -> bool:
	return not _sparks.is_empty() or not _pop.is_empty() or not _shake.is_empty()


func _process(delta: float) -> void:
	_t += delta
	for d in [_shake, _pop]:
		for k in d.keys():
			d[k] -= delta
			if d[k] <= 0.0:
				d.erase(k)
	for s in _sparks:
		s["pos"] += s["vel"] * delta
		s["vel"] = s["vel"] * pow(0.93, delta * 60.0) + Vector2(0, 420.0 * delta)
		s["life"] -= delta
	if not _sparks.is_empty():
		_sparks = _sparks.filter(func(s): return s["life"] > 0.0)
	queue_redraw()


# --- drawing -----------------------------------------------------------------

func _draw() -> void:
	var font := ThemeDB.fallback_font
	_draw_back(font)
	_draw_tabs()
	_draw_gems(font)
	var items := _page_items()
	for i in items.size():
		if items[i].is_empty():
			continue
		_draw_card(font, items[i], _card_rect(i), i)
	_draw_pages()
	for s in _sparks:
		var a: float = clampf(s["life"] * 2.0, 0.0, 1.0)
		_star(s["pos"], 7.0, Color(s["col"], a), Color(DARK, a * 0.6))


## The page arrows (only where there is a page that way) and one acorn
## a page under the cards, the page showing lit.
func _draw_pages() -> void:
	var n := pages()
	if n < 2:
		return
	for k in ["prev", "next"]:
		var on: bool = page > 0 if k == "prev" else page < n - 1
		if not on:
			continue
		var r: Rect2 = PREV_RECT if k == "prev" else NEXT_RECT
		Oak.panel(self, r, Color(0.42, 0.36, 0.33))
		# a gentle nudge the way it goes, in whole pixels
		var nudge := roundf(sin(_t * 4.0) * 2.0) * (1.0 if k == "next" else -1.0)
		Oak.icon(self, "next", r.get_center() + Vector2(nudge, 0), k == "prev")
	for k in n:
		var c := Vector2(482 + (k - (n - 1) / 2.0) * 22, 529)
		Oak.icon(self, "acorn", c, false, false, Color.WHITE if k == page else Color(0.42, 0.4, 0.42))


func _draw_back(font: Font) -> void:
	var r := BACK_RECT
	Oak.panel(self, r, Color(0.42, 0.36, 0.33))
	Oak.icon(self, "back", r.position + Vector2(30, r.size.y / 2.0))
	var text_x := 46.0
	var avail_w := r.size.x - text_x - 16.0
	var size := 22
	while size > 14 and font.get_string_size("Back", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > avail_w:
		size -= 1
	draw_string(font, r.position + Vector2(text_x, r.size.y / 2.0 + size * 0.36), "Back",
			HORIZONTAL_ALIGNMENT_CENTER, avail_w, size, INK)


## Show a sword over a shield so the weapons tab is always recognizable.
func _draw_tabs() -> void:
	for k in TAB_RECTS:
		var r: Rect2 = TAB_RECTS[k]
		var on: bool = k == tab
		Oak.panel(self, r, Color(0.5, 0.4, 0.34) if on else Color(0.24, 0.19, 0.18))
		if k == "level":
			var ts := Trophy.size(3)
			Trophy.draw(self, r.get_center() - ts / 2.0, true, 3, 1.0 if on else 0.7)
		elif k == "weapon":
			var tint := Color.WHITE if on else Color(0.8, 0.8, 0.8)
			WeaponArt.icon(self, "acorn_shield", r.get_center() + Vector2(-6, -2), 40.0, tint)
			WeaponArt.icon(self, "sword", r.get_center() + Vector2(8, 0), 48.0, tint)
		elif k == "hero":
			var tex := Look.hero_texture()
			var s := minf(50.0 / tex.get_height(), 46.0 / tex.get_width())
			var size := tex.get_size() * s
			draw_texture_rect(tex, Rect2(r.get_center() - size / 2.0, size), false,
					Color.WHITE if on else Color(0.7, 0.7, 0.7))
		else:
			var m := Color.WHITE if on else Color(0.7, 0.7, 0.7)
			draw_texture_rect(DiceSkins.face(Look.dice_id, 5), Rect2(r.get_center() + Vector2(-23, -24), Vector2(30, 30)), false, m)
			draw_texture_rect(DiceSkins.face(Look.dice_id, 2, true), Rect2(r.get_center() + Vector2(-3, -5), Vector2(26, 26)), false, m)


## Every open currency's balance: gems, crystals and brooches on top,
## leaves and feathers under them, each with its icon.
func _draw_gems(font: Font) -> void:
	var r := GEMS_BOX
	Oak.panel(self, r, Color(0.1, 0.06, 0.1, 0.9))
	var ids := Store.open_currencies(cat)
	for k in ids.size():
		var cid: String = ids[k]
		var row := k / 3
		var col := k % 3
		var c := r.position + Vector2(32 + col * GEMS_STEP, 28 + row * 31)
		if not CurrencyIcon.draw(self, cid, c, 30.0):
			_currency_icon(cid, c, 26.0)
		var v: float = shown.get(cid, float(Store.balance(save, cid)))
		if cid == "gems":
			v = shown_gems
		var n := str(roundi(v))
		var at := c + Vector2(17, 9)
		draw_string_outline(font, at, n, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, DARK)
		draw_string(font, at, n, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.86, 0.5))


func _draw_card(font: Font, it: Dictionary, r: Rect2, i: int) -> void:
	var id: String = it["id"]
	var st := Store.state(cat, save, id)
	if _shake.has(id):
		var k: float = _shake[id] / SHAKE_S
		r.position.x += sin(_shake[id] * 60.0) * 9.0 * k
	var pop := 0.0
	if _pop.has(id):
		pop = sin(clampf(1.0 - _pop[id] / 0.6, 0.0, 1.0) * PI) * 0.12
	var bg: Color = CARD_COL[st]
	Oak.panel(self, r, bg)
	# the picture, standing on the card's middle line
	var pic := Rect2(r.position + Vector2(12, 13), Vector2(r.size.x - 24, 118))
	var tint := Color.WHITE
	if st == Store.LOCKED or st == Store.LEVEL:
		# dim, but still easy to make out: something to look forward to
		tint = Color(0.55, 0.53, 0.62) if it["kind"] == "hero" else Color(0.78, 0.76, 0.84)
	elif st == Store.SHORT:
		tint = Color(0.85, 0.85, 0.85)
	if it["kind"] == "weapon":
		_draw_weapon(font, it, r, pop, tint, st, i)
		return
	elif it["kind"] == "hero":
		var tex := Look.hero_texture(id)
		# on the one character grid, never shrunk to fit (Look.CHAR_PX)
		var s := Look.CHAR_PX * (1.0 + pop)
		var bob := 0.0
		if st == Store.EQUIPPED:
			bob = absf(sin(_t * 2.4)) * 3.0
		var size := tex.get_size() * s
		var feet := Vector2(pic.get_center().x, pic.end.y - bob)
		draw_texture_rect(tex, Rect2(feet - Vector2(size.x / 2.0, size.y), size), false, tint)
	elif it["kind"] == "topper":
		# the topper big (placeholder look), bobbing once it is in use
		var bob := absf(sin(_t * 2.4)) * 3.0 if st == Store.EQUIPPED else 0.0
		var bottom := Vector2(pic.get_center().x, pic.get_center().y + 30 - bob)
		if HeadTopper.grid(id).is_empty():
			draw_string(font, Vector2(r.position.x, pic.get_center().y + 12), "None", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 32, INK)
		else:
			HeadTopper.draw_at(self, id, bottom, 6.0 * (1.0 + pop), tint)
	else:
		var big := 64.0 * (1.0 + pop)
		var c := pic.get_center() + Vector2(-10, -20)
		var theme: String = DiceEffects.THEMES.get(id, "")
		var idle := DiceEffects.idle_kind(id)
		if idle != "":
			draw_set_transform(c, 0.0, Vector2.ONE * big / DiceSkins.SIZE)
			DiceEffects.draw_idle_back(self, idle, _t + i * 0.31)
			draw_set_transform(Vector2.ZERO)
		draw_texture_rect(DiceSkins.face(id, 5, false), Rect2(c - Vector2(big, big) / 2.0, Vector2(big, big)), false, tint)
		if idle != "":
			draw_set_transform(c, 0.0, Vector2.ONE * big / DiceSkins.SIZE)
			DiceEffects.draw_idle_front(self, idle, _t + i * 0.31)
			draw_set_transform(Vector2.ZERO)
		# Stagger the previews. A tap replays the selected effect immediately.
		var preview := fposmod(_t + i * 0.47, 3.8) / DiceEffects.DURATION
		if _pop.has(id) or _shake.has(id):
			preview = 1.0 - maxf(_pop.get(id, 0.0), _shake.get(id, 0.0)) / DiceEffects.DURATION
		if not theme.is_empty() and preview < 1.0:
			draw_set_transform(c, 0.0, Vector2.ONE * big / DiceSkins.SIZE)
			DiceEffects.draw(self, theme, preview)
			draw_set_transform(Vector2.ZERO)
		var small := 40.0 * (1.0 + pop)
		var c2 := c + Vector2(34, 12)
		draw_texture_rect(DiceSkins.face(id, 2, true), Rect2(c2 - Vector2(small, small) / 2.0, Vector2(small, small)), false, tint)
		# the skin's own ROLL badge on the dice faces, 1:1
		DiceSkins.draw_roll_badge(self, id, Vector2(r.get_center().x, pic.end.y - 30), 1, tint)
	# what a tap does
	var mid := r.position.x + r.size.x / 2.0
	match st:
		Store.EQUIPPED:
			Oak.icon(self, "check", Vector2(mid, r.position.y + 166))
		Store.OWNED:
			_pill(font, Rect2(r.position + Vector2(14, 148), Vector2(r.size.x - 29, 42)), USE_BLUE, "Use", INK)
		Store.LEVEL:
			# no price: a lock and the Level that wins it
			Oak.icon(self, "padlock", Vector2(mid, r.position.y + 146))
			var at := Vector2(r.position.x, r.position.y + 183)
			var words := "Level %d" % Store.reward_level(it)
			draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, 6, DARK)
			draw_string(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, GOLD)
		_:
			_draw_price(font, it["price"], Vector2(mid, r.position.y + 151), st == Store.LOCKED)
			var pr := Rect2(r.position + Vector2(22, 157), Vector2(r.size.x - 45, 34))
			if st == Store.LOCKED:
				Oak.icon(self, "padlock", Vector2(mid, pr.get_center().y))
			elif st == Store.SHORT:
				_pill(font, pr, Color(0.5, 0.48, 0.48), "Buy", Color(0.62, 0.6, 0.6))
			elif selected == id:
				_draw_buy_button(font, _buy_rect(i))
			else:
				_pill(font, pr, BUY_GREEN, "Buy", INK)


func _draw_weapon(font: Font, it: Dictionary, r: Rect2, pop: float, tint: Color, st: String, i: int) -> void:
	draw_string(font, r.position + Vector2(0, 32), it["name"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, INK)
	# the art's own height (1:1) for most; the tall staff and the small shields fit the card
	var h := float(WeaponArt.texture(it.id).get_height())
	match it.id:
		"basic_shield", "acorn_shield":
			h = 60.0
		"magic_staff":
			h = 60.0
	WeaponArt.icon(self, it["id"], r.get_center() - Vector2(0, 36), h * (1.0 + pop * 0.5), tint)
	for j in it["rules"].size():
		var at := r.position + Vector2(0, 111 + 18 * j)
		draw_string(font, at, it["rules"][j], HORIZONTAL_ALIGNMENT_CENTER, r.size.x,
				15 if j == 0 else 13, GOLD if j == 0 else INK)
	match st:
		Store.EQUIPPED:
			Oak.icon(self, "check", r.get_center() + Vector2(0, 70))
		Store.OWNED:
			_pill(font, Rect2(r.position + Vector2(20, 152), Vector2(130, 40)), USE_BLUE, "Use", INK)
		_:
			_draw_price(font, it.price, r.position + Vector2(44, 184), st == Store.LOCKED)
			var buy := _buy_rect(i)
			if st == Store.LOCKED:
				Oak.icon(self, "padlock", buy.get_center())
			elif st == Store.SHORT:
				_pill(font, buy, Color(0.5, 0.48, 0.48), "Buy", Color(0.75, 0.72, 0.72))
			elif selected == it.id:
				_draw_buy_button(font, buy)
			else:
				_pill(font, buy, BUY_GREEN, "Buy", INK)


## The price: the currency's icon and the amount.
func _draw_price(font: Font, price: Dictionary, c: Vector2, dim: bool) -> void:
	var n := str(price["amount"])
	var w := font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var left := c.x - (26.0 + 4.0 + w) / 2.0
	_currency_icon(price["currency"], Vector2(left + 13, c.y - 9), 26.0)
	draw_string(font, Vector2(left + 30, c.y), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 26,
			Color(0.75, 0.72, 0.72) if dim else INK)


## A small plank button; no colour is the art's own leaf green.
func _pill(font: Font, r: Rect2, col: Color, text: String, ink: Color, size := 24) -> void:
	Oak.plank(self, r, col)
	var at := Vector2(r.position.x, r.get_center().y + size * 0.33)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, 5, DARK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, ink)


## The Buy button a first tap brings up: wider, with bigger letters, and
## glowing gold and green in turn. It never changes size (one pixel grid).
func _draw_buy_button(font: Font, r: Rect2) -> void:
	var lit := sin(_t * 5.0) > 0.0
	_pill(font, r, Color(0.98, 0.78, 0.25) if lit else BUY_GREEN, "Buy", INK, 32)


## Currency icons, drawn from the catalog's icon spec (shape and colours),
## so a new currency needs only data. Gems use the gem art.
func _currency_icon(cid: String, c: Vector2, size: float) -> void:
	var icon: Dictionary = cat["currencies"].get(cid, {}).get("icon", {})
	var col := Color(icon.get("color", "#cccccc"))
	var light := Color(icon.get("light", "#ffffff"))
	var h := size / 2.0
	if CurrencyIcon.draw(self, cid, c, size * 1.15):
		return
	match str(icon.get("shape", "")):
		"gem":
			draw_texture_rect(GEM_TEX, Rect2((c - GEM_TEX.get_size() / 2.0).round(), GEM_TEX.get_size()), false)
		"crystal":
			var p := PackedVector2Array([c + Vector2(0, -h), c + Vector2(h * 0.55, -h * 0.45), c + Vector2(h * 0.55, h * 0.55),
					c + Vector2(0, h), c + Vector2(-h * 0.55, h * 0.55), c + Vector2(-h * 0.55, -h * 0.45)])
			_shape(p, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h), c + Vector2(-h * 0.55, -h * 0.45), c + Vector2(-h * 0.55, h * 0.55),
					c + Vector2(0, h)]), light)
		"leaf":
			var p := PackedVector2Array()
			for k in 16:
				var t := TAU * k / 16.0
				p.append(c + Vector2(sin(t) * h * 0.55 * (1.0 - 0.3 * cos(t)), -cos(t) * h).rotated(0.5))
			_shape(p, col)
			draw_line(c + Vector2(0, h).rotated(0.5), c + Vector2(0, -h * 0.7).rotated(0.5), light, 2.0)
		"feather":
			var p := PackedVector2Array()
			for k in 16:
				var t := TAU * k / 16.0
				p.append(c + Vector2(sin(t) * h * 0.4, -cos(t) * h).rotated(-0.6))
			_shape(p, light)
			draw_line(c + Vector2(0, h * 1.1).rotated(-0.6), c + Vector2(0, -h * 0.8).rotated(-0.6), col, 2.5)
		"star":
			_star(c, h, col, DARK)
			draw_circle(c + Vector2(-h * 0.2, -h * 0.2), h * 0.18, light)
		_:
			draw_circle(c, h, col)


func _shape(p: PackedVector2Array, col: Color) -> void:
	draw_colored_polygon(p, col)
	var ring := p.duplicate()
	ring.append(p[0])
	draw_polyline(ring, DARK, 2.0, true)


func _star(c: Vector2, r: float, col: Color, rim: Color) -> void:
	var p := PackedVector2Array()
	for k in 10:
		var a := -PI / 2.0 + PI * k / 5.0
		p.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	draw_colored_polygon(p, col)
	var ring := p.duplicate()
	ring.append(p[0])
	draw_polyline(ring, rim, 1.5, true)
