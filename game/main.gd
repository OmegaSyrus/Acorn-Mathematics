## Root: keeps the 960x540 design space centered in whatever width the
## screen shows (960 on 16:9, 864 on 16:10, 720 on 4:3) and swaps screens.
extends Node2D

const BuildInfo := preload("res://logic/core/build_info.gd")
const InputSetup := preload("res://game/input_setup.gd")
const GameAccess := preload("res://game/billing/game_access.gd")
const FullGameScreen := preload("res://game/billing/full_game_screen.gd")
const ContentPack := preload("res://game/content_pack.gd")
const Content := preload("res://logic/core/content.gd")
const AreaRun := preload("res://logic/path/area_run.gd")
const SaveStore := preload("res://game/save_store.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const MapScreen := preload("res://game/map_screen.gd")
const AreaScreen := preload("res://game/area_screen.gd")
const ScrollRun := preload("res://logic/path/scroll_run.gd")
const ScrollScreen := preload("res://game/scroll_screen.gd")
const StoreScreen := preload("res://game/store_screen.gd")
const GameMenu := preload("res://game/ui/game_menu.gd")
const AreaFlow := preload("res://logic/path/area_flow.gd")
const SeededRng := preload("res://logic/core/rng.gd")
const FightScreen := preload("res://game/fight/fight_screen.gd")
const LevelLook := preload("res://logic/fight/level_look.gd")
## The Arena mode (Phase 6): its screens and flow.
const ModesFlow := preload("res://game/modes_flow.gd")
const WorldMapScreen := preload("res://game/world_map_screen.gd")
const DebugScreen := preload("res://game/debug_screen.gd")
const GrownUpsScreen := preload("res://game/grownups_screen.gd")
const PlayLog := preload("res://game/play_log.gd")
const AppLife := preload("res://game/app_life.gd")
const FramePacing := preload("res://game/frame_pacing.gd")
const FramePicker := preload("res://game/ui/frame_rate_picker.gd")
const DeviceId := preload("res://game/device_id.gd")
const DesktopQuit := preload("res://game/desktop_quit.gd")
const ProfileStore := preload("res://game/profile_store.gd")
const Profiles := preload("res://logic/core/profiles.gd")
const WhoScreen := preload("res://game/who_screen.gd")
const PinScreen := preload("res://game/pin_screen.gd")
const ProfileScreen := preload("res://game/profile_screen.gd")
const ProfileFlow := preload("res://game/profile_flow.gd")
const Store := preload("res://logic/core/store.gd")
const Book := preload("res://logic/core/book.gd")
const BookScreen := preload("res://game/book_screen.gd")
const FamilyConfig := preload("res://addons/acorn_family/family_config.gd")
const FamilyGlue := preload("res://game/family_glue.gd")
const FamilyScreen := preload("res://game/family_screen.gd")
const RestScreen := preload("res://game/rest_screen.gd")
## The create and edit screen (profile plan P3). Until it lands the stub with
## the same signals stands in, so the wiring here already runs.
const PROFILE_EDIT := "res://game/profile_edit_screen.gd"
const PROFILE_EDIT_STUB := "res://game/profile_edit_stub.gd"

const DESIGN := Vector2(960, 540)
const DEFAULT_AREA := "lava_scroll"

var stage: Node2D
var screen: Node2D
var menu: GameMenu
var pacing: FramePacing
var frame_picker: FramePicker
var save: Dictionary
var grades: Dictionary
var _family_enabled := false
var debug_on := false
var _in_debug_jump := false
var area_id := DEFAULT_AREA
var play_grade := 1  # the main menu's difficulty (level 1 to 10), for the next area picked on the map
var levels: Dictionary
var modes = ModesFlow.new(self)
var access := GameAccess.new()
var _was_full := true
## Seconds to the next look at the parent's limits on a menu screen.
var _limit_check := 1.0
## The file whose appearance means "save and close" (tools/desktop/acorn-math),
## "" when the game was not started that way.
var _quit_file := ""
var _quit_check := 0.25


func _ready() -> void:
	InputSetup.register()
	access.start()
	_was_full = access.full
	access.changed.connect(_access_changed)
	RenderingServer.set_default_clear_color(Color(0.05, 0.03, 0.03))
	stage = Node2D.new()
	add_child(stage)
	menu = GameMenu.new()
	menu.visible = false
	menu.home.connect(show_map)
	menu.quit_game.connect(quit_game)
	# PC launchers (MAXX on tester1) ask the game to close by making a file
	_quit_file = DesktopQuit.file_from_args(OS.get_cmdline_user_args())
	DesktopQuit.fill_screen.call_deferred(get_tree())
	stage.add_child(menu)
	get_viewport().size_changed.connect(_layout)
	_layout()
	area_id = _area_from_args()
	grades = Content.grades()
	levels = Content.levels()
	# this install's id, then who plays here (docs/contract); no account needed
	var device := DeviceId.load_and_count()
	SaveData.device = DeviceId.dev()
	PlayLog.start(DeviceId.dev(), int(device["boot"]))
	ProfileStore.load_roster()
	save = SaveStore.read()
	play_grade = clampi(int(save.get("difficulty", 1)), 1, AreaFlow.level_reached(save, Content.worlds()))
	PlayLog.set_profile(SaveStore.profile)
	var life := AppLife.new()
	life.save_now = func(): SaveStore.write(save)
	life.pause_music = Music.pause
	life.resume_music = Music.resume
	add_child(life)
	# Desktop test harnesses embed Main in their own scene and control the clock.
	var interactive := get_parent() == get_tree().root and DisplayServer.get_name() != "headless"
	if interactive or OS.has_feature("mobile") or "--mobile-pacing" in OS.get_cmdline_user_args():
		pacing = FramePacing.new()
		pacing.life = life
		add_child(pacing)
		var layer := CanvasLayer.new()
		layer.layer = 30  # also cover Ellwynn's portrait
		add_child(layer)
		frame_picker = FramePicker.new()
		frame_picker.position = stage.position
		frame_picker.pacing = pacing
		layer.add_child(frame_picker)
		menu.frame_picker = frame_picker
		pacing.changed.connect(menu.queue_redraw)
	# the family add-on: idle until a grown-up pairs the tablet (Grown-ups, Family)
	_family_enabled = not FamilyConfig.base_url().is_empty()
	var fam := _family()
	if fam != null:
		SaveStore.written = fam.save_written
		fam.configure(FamilyGlue.hooks(DeviceId.dev(), func(): return save, _replace_save))
	if Profiles.is_fresh(ProfileStore.roster):
		# a new install: the create flow makes the first child (no PIN)
		show_create(true, show_map)
	elif Profiles.needs_picker(ProfileStore.roster):
		show_who(false)
	else:
		show_map()


## "Who is playing?" (S1): at launch when two or more children share the
## tablet (no back arrow), and from Swap on the profile page. A pick loads
## that player's save and opens the main menu. "New" opens the create flow,
## behind the parent PIN when one is set (plan D2). With manage on (the
## Grown-ups panel's Children, already behind the PIN) Guest is left out, a
## child's card opens their edit screen and "New" asks no PIN again.
## back_to is where the back arrow goes (the main menu by default).
func show_who(with_back: bool, manage := false, back_to := Callable()) -> void:
	if not back_to.is_valid():
		back_to = _show_grown_ups_panel if manage else show_map
	var again := func(): show_who(with_back, manage, back_to)
	var w := WhoScreen.new()
	w.setup(ProfileStore.roster, with_back, manage)
	w.picked.connect(func(id: String):
		_use_profile(id)
		# she just said hello (K2): no welcome on top of it
		_menu_greet = ["-", true]
		show_map.call_deferred())
	w.add.connect(func():
		if manage:
			show_create.call_deferred(false, again, true)
		else:
			_new_profile.call_deferred(again))
	w.edit.connect(func(id: String): _show_edit.call_deferred(id, again))
	w.back.connect(func(): back_to.call_deferred())
	_swap.call_deferred(w)
	menu.visible = false
	Music.play_menu()


## "New" on the switcher in play mode: the parent PIN first when one is set
## (D2), then the create flow. A wrong PIN or Back returns to back_to.
func _new_profile(back_to: Callable) -> void:
	if not Profiles.can_add(ProfileStore.roster):
		Beeper.bad()
		back_to.call()
		return
	if not Profiles.add_needs_pin(ProfileStore.roster):
		show_create(false, back_to)
		return
	_show_pin(PinScreen.Mode.ENTER, func(ok: bool):
		if ok:
			ProfileStore.write()  # Forgot PIN may have cleared it
			show_create(false, back_to)
		else:
			back_to.call())


## A new create or edit screen (P3's, or the stub until it lands).
func _edit_screen() -> Node2D:
	var path := PROFILE_EDIT if ResourceLoader.exists(PROFILE_EDIT) else PROFILE_EDIT_STUB
	return load(path).new()


## The create flow (S2). "Yes" makes the child (on a fresh install, the
## first child takes the name and picture), makes them the player and opens
## the main menu. From the Grown-ups Children list (stay) it goes back to
## that list instead, so a grown-up can add several children in a row; the
## player stays who it was. Back goes to back_to; on a fresh install Back
## still finishes setup, keeping "Player 1".
func show_create(first_run: bool, back_to: Callable, stay := false) -> void:
	var e := _edit_screen()
	e.setup(ProfileStore.roster, 0, "", first_run)  # Mode.CREATE
	# a child making their own picture hears what to do (K3, K4); a
	# grown-up adding children from the Grown-ups panel does not
	e.voice = not stay
	e.created.connect(func(nickname: String, picture: String):
		var id := ProfileFlow.create(nickname, picture, first_run)
		if id == "":
			Beeper.bad()
			back_to.call_deferred()
			return
		PlayLog.event("profile_created", {"first": first_run})
		if _family() != null:
			_family().profiles_changed()
		if stay:
			back_to.call_deferred()
			return
		_use_profile(id)
		Ellwynn.use_save(save)
		Ellwynn.cue_play("K5")
		_menu_greet = ["-", true]
		show_map.call_deferred())
	e.back.connect(func():
		if first_run:
			ProfileFlow.create("", "", true)
			show_map.call_deferred()
		else:
			back_to.call_deferred())
	_swap.call_deferred(e)
	menu.visible = false
	Music.play_menu()


## The edit screen (S4) for one child, after the PIN. Save and Remove change
## the roster here (ProfileFlow); removing the player loads the save of the
## child who plays on. Every way out goes to back_to.
func _show_edit(id: String, back_to: Callable) -> void:
	var p := Profiles.find(ProfileStore.roster, id)
	if p.is_empty() or bool(p.get("guest", false)):
		back_to.call()
		return
	var e := _edit_screen()
	e.setup(ProfileStore.roster, 1, id, false)  # Mode.EDIT
	e.saved.connect(func(pid: String, nickname: String, picture: String):
		ProfileFlow.save_edit(pid, nickname, picture)
		if _family() != null:
			_family().profiles_changed()
		back_to.call_deferred())
	e.removed.connect(func(pid: String):
		if ProfileFlow.remove(pid):
			PlayLog.event("profile_removed")
			_reload_if_switched()
		else:
			Beeper.bad()
		back_to.call_deferred())
	e.back.connect(func(): back_to.call_deferred())
	_swap.call_deferred(e)
	menu.visible = false


## The avatar picker for a child (no PIN required): lets them change their
## profile picture without touching their name or Delete.
func _show_avatar_pick(id: String, back_to: Callable) -> void:
	var p := Profiles.find(ProfileStore.roster, id)
	if p.is_empty() or bool(p.get("guest", false)):
		back_to.call()
		return
	var e := _edit_screen()
	e.setup(ProfileStore.roster, 2, id, false)  # Mode.AVATAR
	e.voice = true
	e.saved.connect(func(pid: String, nickname: String, picture: String):
		ProfileFlow.save_edit(pid, nickname, picture)
		if _family() != null:
			_family().profiles_changed()
		back_to.call_deferred())
	e.back.connect(func(): back_to.call_deferred())
	_swap.call_deferred(e)
	menu.visible = false


## The profile page (S3), from the main menu's player button: the player's
## picture, name and numbers. Play goes on to the world map, Swap to "Who is
## playing?", Edit to the PIN and then the edit screen (not for Guest), and
## tapping the avatar opens the picture picker directly (no PIN).
func show_profile() -> void:
	SaveStore.write(save)
	var p := ProfileStore.active()
	var s := ProfileScreen.new()
	s.setup({"id": p.get("id", ""), "nickname": p.get("nickname", ""), "picture": p.get("picture", ""),
			"guest": bool(p.get("guest", false))}, Profiles.stats(save))
	s.play.connect(func(): _on_play(play_grade, false))
	s.swap.connect(func(): show_who.call_deferred(true, false, show_profile))
	s.pick_avatar.connect(func(): _show_avatar_pick.call_deferred(str(ProfileStore.active()["id"]), show_profile))
	s.edit.connect(func():
		var mode := PinScreen.Mode.ENTER if Profiles.has_pin(ProfileStore.roster) else PinScreen.Mode.SET
		_show_pin.call_deferred(mode, func(ok: bool):
			if ok:
				ProfileStore.write()
				_show_edit(str(ProfileStore.active()["id"]), show_profile)
			else:
				show_profile()))
	s.back.connect(func(): show_map.call_deferred())
	_swap.call_deferred(s)
	menu.visible = false
	Music.play_menu()


## After a removal: if the player was removed, the child who plays on (the
## roster's new active one) has their save loaded.
func _reload_if_switched() -> void:
	if str(save.get("profile", "")) == SaveStore.profile:
		return
	if _family() != null:
		_family().player_changed()
	var next := SaveStore.read()
	save.clear()
	save.merge(next)
	play_grade = clampi(int(save.get("difficulty", 1)), 1, Content.LEVEL_COUNT)
	PlayLog.set_profile(SaveStore.profile)


func _use_profile(id: String) -> void:
	if id == WhoScreen.GUEST:
		id = str(Profiles.ensure_guest(ProfileStore.roster, int(Time.get_unix_time_from_system()))["id"])
	if id == SaveStore.profile:
		return
	SaveStore.write(save)
	ProfileStore.use(id)
	if _family() != null:
		_family().player_changed()
	var next := SaveStore.read()
	save.clear()
	save.merge(next)
	play_grade = clampi(int(save.get("difficulty", 1)), 1, Content.LEVEL_COUNT)
	PlayLog.set_profile(id)
	PlayLog.event("profile_picked", {"guest": bool(ProfileStore.active().get("guest", false))})


## The family add-on (autoload Family), or null where it is not loaded.
func _family() -> Node:
	return get_node_or_null("/root/Family") if _family_enabled else null


## A restore (Family screen) merged the player's save from the family's
## other tablets: the screens use the merged one from now on.
func _replace_save(merged: Dictionary) -> void:
	save.clear()
	save.merge(merged)
	SaveStore.write(save)


## The parent's limits (daily minutes, bedtime; addons/acorn_family): at a
## safe point (a menu, the map, before a level or the next part of one)
## the save is written and the rest screen shows. True when it did.
func _rest_if_due() -> bool:
	var fam := _family()
	if fam == null:
		return false
	var why: String = fam.stop_reason(SaveStore.profile)
	if why == "":
		return false
	SaveStore.write(save)
	show_rest(why)
	return true


## "Time to rest! Come back tomorrow." Grown-ups asks for the parent PIN (a
## grown-up sum when none is set); a yes lets this player go on until the
## morning.
func show_rest(why: String) -> void:
	PlayLog.event("rest_shown", {"why": why})
	var r := RestScreen.new()
	r.setup(why, str(ProfileStore.active().get("picture", "")))
	r.grown_up.connect(func():
		var s := PinScreen.new()
		if Profiles.has_pin(ProfileStore.roster):
			s.setup(ProfileStore.roster, PinScreen.Mode.ENTER)
		else:
			s.setup_sum(ProfileStore.roster)
		s.done.connect(func(ok: bool):
			if ok:
				_family().grant_pass(SaveStore.profile)
				PlayLog.event("rest_passed", {"why": why})
				show_map.call_deferred()
			else:
				show_rest.call_deferred(why))
		_swap.call_deferred(s))
	_swap.call_deferred(r)
	menu.visible = false
	Music.play_menu()


## The Family screen (Grown-ups, Family): pairing, who is who, sending on or off.
func show_family() -> void:
	var fam := _family()
	if fam == null:
		_show_grown_ups_panel()
		return
	var f := FamilyScreen.new()
	f.setup(fam, FamilyGlue.roster())
	f.back.connect(func(): _show_grown_ups_panel.call_deferred())
	_swap.call_deferred(f)
	menu.visible = false


## The play log's place: this area at this level (game/play_log.gd).
func _log_place(area: Dictionary, grade_id: int) -> void:
	PlayLog.set_place(area, grade_id, int(_grade(grade_id).get("num", grade_id)))
	# the Debug fight switch, on every line (Phase 2: the log notes it)
	PlayLog.place["fights"] = ScrollRun.fights_setting(save)


## `godot --path . -- --area=lava_1_fights` plays another area file.
func _area_from_args() -> String:
	if not BuildInfo.test_tools():
		return DEFAULT_AREA
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--area="):
			var id := arg.substr(7)
			if Content.area_ids().has(id):
				return id
			push_error("unknown area %s, using %s" % [id, DEFAULT_AREA])
	return DEFAULT_AREA


func _layout() -> void:
	var shown := get_viewport_rect().size
	stage.position = ((shown - DESIGN) / 2.0).round()
	Ellwynn.offset = stage.position
	if frame_picker != null:
		frame_picker.position = stage.position
		frame_picker.queue_redraw()


func _process(delta: float) -> void:
	if _quit_file != "":
		_quit_check -= delta / maxf(Engine.time_scale, 0.0001)
		if _quit_check <= 0.0:
			_quit_check = 0.25
			if FileAccess.file_exists(_quit_file):
				quit_game()
				return
	# limits reached on a menu screen stop play at once (in a level, at the next part)
	_limit_check -= delta
	if _limit_check <= 0.0:
		_limit_check = 1.0
		if is_instance_valid(screen) and (screen is MapScreen or screen is WorldMapScreen or screen is StoreScreen or screen is ProfileScreen):
			_rest_if_due()
	if Input.is_action_just_pressed("fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


## Quit from the in-game menu (PC), the window's close button, or the
## launcher's stop: save this player, then close with code 0.
func quit_game() -> void:
	if is_queued_for_deletion():
		return
	SaveStore.write(save)
	PlayLog.event("app_quit")
	get_tree().quit(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveStore.write(save)


func _swap(next: Node2D) -> void:
	# a new screen is the safe moment to bring in newly approved art
	ContentPack.commit()
	# a new screen says its own prompt; a tap on the old one's talk text
	# must not bring the old one back
	Ellwynn.clear_prompt()
	if _parents_only(next):
		Ellwynn.stop_voice()
	if screen != null:
		if "debug_on" in screen:
			debug_on = screen.get("debug_on")
		screen.queue_free()
	screen = next
	if pacing != null:
		frame_picker.close()
		pacing.show_screen(next)
	var fam := _family()
	if fam != null:
		# minutes count while a child plays, not on the grown-up screens
		fam.counting = not (next is GrownUpsScreen or next is PinScreen or next is FamilyScreen or next is RestScreen or next is FullGameScreen)
	if not (next is MapScreen):
		Ellwynn.menu_leave()
	stage.add_child(screen)
	stage.move_child(menu, -1)
	# leaving a crossing or a fight midway loses it: the menu asks first
	menu.ask_first = next is ScrollScreen or next is FightScreen or next is AreaScreen


## The grown-up screens are silent: she stops when one opens.
func _parents_only(next: Node2D) -> bool:
	if next is DebugScreen or next is GrownUpsScreen or next is PinScreen or next is FullGameScreen:
		return true
	if next is WhoScreen and next.manage:
		return true
	# the create and edit screen with its voice off (a grown-up's)
	return "voice" in next and next.get("voice") == false


## How the next show_map greets: [instead, wait] for Ellwynn.menu_enter
## (back from the Shop, just greeted by K2/K5). Used once.
var _menu_greet := ["", false]


## Reconcile a purchase, account switch or refund without changing earned progress.
func _access_changed() -> void:
	if _was_full == access.full:
		return
	_was_full = access.full
	if access.full:
		play_grade = int(save.get("difficulty", play_grade))
	if screen is MapScreen:
		show_map()
	elif screen is WorldMapScreen:
		show_world_map()
	elif screen is GrownUpsScreen:
		_show_grown_ups_panel()


func show_map() -> void:
	_in_debug_jump = false
	var fam := _family()
	if fam != null:
		fam.poke()
	if _rest_if_due():
		return
	# the menu's Level (Phase 1, 2026-11-16): the child's Level, or any
	# Level before it to replay; never one past it
	var reached := AreaFlow.level_reached(save, Content.worlds()) if access.full else 1
	play_grade = clampi(play_grade, 1, reached)
	if access.full:
		save["difficulty"] = play_grade
	var shown := {}
	for n in range(1, reached + 1):
		shown[n] = {"id": n, "name": str(n), "available": true}
	var m := MapScreen.new()
	m.full_game = access.full
	m.setup(save, shown, area_id)
	m.frame_picker = frame_picker
	m.can_reset = Profiles.has_pin(ProfileStore.roster)
	m.start.connect(_on_play)
	m.quit_game.connect(quit_game)
	m.level_changed.connect(func(grade_id: int):
		play_grade = grade_id
		save["difficulty"] = grade_id
		SaveStore.write(save))
	m.shop.connect(func():
		Ellwynn.menu_tap("shop")
		show_store())
	m.reset_save.connect(_confirm_reset)
	m.debug.connect(show_debug)
	m.grown_ups.connect(show_grown_ups)
	m.who.connect(show_profile)
	m.book.connect(show_book)
	m.arena.connect(modes.arena)
	var p := ProfileStore.active()
	m.player = {"nickname": p.get("nickname", ""), "picture": p.get("picture", "")}
	_swap(m)
	menu.visible = false
	Music.play_menu()
	var greet: Array = _menu_greet
	_menu_greet = ["", false]
	Ellwynn.menu_enter(save, greet[0], greet[1])


## The main menu's Reset, held through its question: a fresh save (gems,
## purchases, marks, the saved run, Ellwynn's intro), then the menu again.
func _confirm_reset() -> void:
	if not Profiles.has_pin(ProfileStore.roster):
		show_map.call_deferred()
		return
	var player := SaveStore.profile
	var pad := PinScreen.new()
	pad.setup(ProfileStore.roster, PinScreen.Mode.ENTER)
	pad.for_reset = true
	pad.done.connect(func(ok: bool):
		if ok and player == SaveStore.profile and Profiles.has_pin(ProfileStore.roster):
			_reset_save()
		else:
			show_map.call_deferred(), CONNECT_ONE_SHOT)
	_swap.call_deferred(pad)


func _reset_save() -> void:
	SaveStore.clear_parked(SaveStore.profile)
	var fresh := SaveData.new_profile(SaveStore.profile)
	save.clear()
	save.merge(fresh)
	SaveStore.write(save)
	Ellwynn.stop_voice()
	show_map.call_deferred()


## The Debug screen, from the main menu's Debug button: jump straight to any
## world's crossing, miniboss or boss at any level, or open every world on
## the map. Back returns to the main menu.
func show_debug() -> void:
	if not BuildInfo.test_tools():
		return
	var d := DebugScreen.new()
	d.setup(save, Content.worlds())
	d.back.connect(func():
		SaveStore.write(save)
		show_map.call_deferred())
	d.jump.connect(_debug_jump)
	d.teach_again.connect(func():
		# the taught first turn plays again for this child (no Reset)
		save.erase("taught")
		SaveStore.write(save)
		Ellwynn.use_save(save))
	_swap.call_deferred(d)
	menu.visible = false


## A Debug jump: a fresh crossing, duel or boss in that world at that level
## number (any saved run is dropped). What follows plays as usual.
func _debug_jump(to_area: String, level: int, stage: String) -> void:
	if not BuildInfo.test_tools():
		return
	var area := Content.area(to_area)
	var grade_id := Content.level_id(str(area.get("world", "lava_caves")), level)
	if not access.allows(to_area, grade_id):
		show_map()
		return
	_in_debug_jump = true
	area_id = to_area
	play_grade = level
	save["difficulty"] = level
	save["run"] = null
	if stage == "":
		_on_start(grade_id, false, area)
	else:
		_play_level_music(area)
		menu.visible = true
		_start_stage(area, grade_id, stage)


## The Grown-ups panel, from the main menu's Grown-ups button (a tap,
## Terrence 2026-11-17): the child's Level, which a grown-up can change
## there, and the worlds done at it. Back returns to the main menu.
## The parent PIN comes first (pin_screen.gd); with none set yet, the
## grown-up makes one first, so a child can't walk in afterwards.
func show_grown_ups() -> void:
	var mode := PinScreen.Mode.ENTER if Profiles.has_pin(ProfileStore.roster) else PinScreen.Mode.SET
	_show_pin(mode, func(ok: bool):
		if ok:
			ProfileStore.write()  # a new PIN, or Forgot PIN cleared it
			_show_grown_ups_panel()
		else:
			show_map())


func _show_grown_ups_panel() -> void:
	var g := GrownUpsScreen.new()
	g.access = access
	g.setup(save, Content.worlds(), ProfileStore.active())
	g.has_pin = Profiles.has_pin(ProfileStore.roster)
	g.family_enabled = _family() != null
	g.full_game.connect(func():
		SaveStore.write(save)
		_show_full_game.call_deferred())
	g.back.connect(func():
		play_grade = clampi(int(save.get("difficulty", play_grade)), 1, Content.LEVEL_COUNT)
		SaveStore.write(save)
		show_map.call_deferred())
	g.children.connect(func():
		SaveStore.write(save)
		show_who.call_deferred(true, true))
	g.family.connect(func():
		SaveStore.write(save)
		show_family.call_deferred())
	g.pin.connect(func():
		SaveStore.write(save)
		_show_pin.call_deferred(PinScreen.Mode.SET, func(ok: bool):
			if ok:
				ProfileStore.write()
			_show_grown_ups_panel()))
	_swap.call_deferred(g)
	menu.visible = false


func _show_full_game() -> void:
	if not access.managed:
		return
	if not Profiles.has_pin(ProfileStore.roster):
		show_grown_ups()
		return
	var panel := FullGameScreen.new()
	panel.access = access
	panel.back.connect(_show_grown_ups_panel, CONNECT_ONE_SHOT)
	_swap(panel)
	menu.visible = false


func _show_pin(mode: int, then: Callable) -> void:
	var s := PinScreen.new()
	s.setup(ProfileStore.roster, mode)
	s.done.connect(func(ok: bool): then.call_deferred(ok))
	_swap.call_deferred(s)
	menu.visible = false


## The store, from the map's Shop button; Back returns to the map. The menu
## song keeps playing.
func show_store() -> void:
	var st := StoreScreen.new()
	st.setup(save)
	st.back.connect(func():
		_menu_greet = ["M6", false]
		show_map())
	_swap.call_deferred(st)
	menu.visible = false
	Music.play_menu()


## The monster book (Phase 6), from the main menu's Book button; Back
## returns to the main menu.
func show_book() -> void:
	var b := BookScreen.new()
	b.setup(save)
	b.back.connect(func(): show_map.call_deferred())
	_swap.call_deferred(b)
	menu.visible = false
	Music.play_menu()


## The main menu's Play: on to the map with the difficulty picked there
## (Terrence 2026-11-07).
func _on_play(grade_id: int, _resume: bool) -> void:
	Ellwynn.menu_tap("play")
	play_grade = grade_id if access.full else 1
	SaveStore.write(save)
	show_world_map()


## A world tapped on the map: its saved run picks up again (the crossing, or
## the duel or boss after its door), else a new run at the menu's Level
## (or the area's first grade, if it isn't built for that one).
func _enter_area() -> void:
	_in_debug_jump = false
	if _rest_if_due():
		return
	var area := Content.area(area_id)
	var grade_id := play_grade
	if area.has("world") and levels.size() > 0:
		# the menu's level number in this world (Lava 1 keeps id 1)
		grade_id = Content.level_id(str(area["world"]), play_grade)
	if not access.allows(area_id, grade_id):
		show_world_map()
		return
	if not access.full and not SaveStore.park_if_needed(save, area_id, grade_id):
		show_world_map()
		return
	if access.full and SaveStore.resume_parked(save, area_id, grade_id):
		_on_start(grade_id, true, area)
		return
	var saved = save.get("run")
	if saved is Dictionary and saved.get("area") == area_id:
		# Only a run at the menu's Level picks up again. A run kept from
		# another Level (a Lava 2 crossing after Level 1 was picked) showed
		# that Level's dice (Terrence 2026-12-19: "Level 1 lava crossing has
		# 3 dice"), so it is dropped and the picked Level starts fresh.
		if int(saved["grade"]) == grade_id or not (area.has("world") and levels.size() > 0):
			_on_start(int(saved["grade"]), true, area)
			return
		save["run"] = null
	if area.has("grades") and not area["grades"].has(grade_id) and not area["grades"].is_empty():
		grade_id = int(area["grades"][0])
	_on_start(grade_id, false, area)


## A level (content/levels.json) or an old graybox grade.
func _grade(id: int) -> Dictionary:
	return levels.get(id, grades.get(id, grades[1]))


## The fight rule and top for a level: its "fight" entry, else the grade itself.
func _fight_of(id: int) -> Dictionary:
	return _grade(id).get("fight", {"grade": id, "top": 0})


func _on_start(grade_id: int, resume: bool, area: Dictionary = {}) -> void:
	if area.is_empty():
		area = Content.area(area_id)
	if not access.allows(str(area.get("id", "")), grade_id):
		show_world_map()
		return
	_log_place(area, grade_id)
	PlayLog.event("run_resume" if resume else "run_start")
	_play_level_music(area)
	menu.visible = true
	if resume and AreaFlow.is_stage_run(save["run"]):
		_start_stage(area, grade_id, save["run"]["stage"])
		return
	if area.get("type") == "scroll":
		_start_scroll(area, grade_id, resume)
		return
	var run: AreaRun
	if resume:
		var data: Dictionary = save["run"]
		run = AreaRun.new(area, grades[grade_id], Content.stickers(), data["seed"])
		run.restore(data)
	else:
		var seed_value := (int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()) & 0xFFFFFFFF
		run = AreaRun.new(area, grades[grade_id], Content.stickers(), seed_value)
		save["run"] = run.to_save()
		SaveStore.write(save)
	var a := AreaScreen.new()
	a.setup(run, save, debug_on)
	a.finished.connect(show_map)
	_swap.call_deferred(a)


## The world's own songs (game/music.gd WORLD_SONGS; the Lava ones until
## a world has its own).
func _play_level_music(area: Dictionary) -> void:
	Music.play_world(str(area.get("world", "lava_caves")))


## `-- --seed=123` makes new runs repeatable (demos, bug reports).
func _new_seed() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			return arg.substr(7).to_int() & 0xFFFFFFFF
	return (int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()) & 0xFFFFFFFF


func _start_scroll(area: Dictionary, grade_id: int, resume: bool) -> void:
	var run: ScrollRun
	if resume:
		var data: Dictionary = save["run"]
		run = ScrollRun.new(area, _grade(grade_id), data["seed"])
		run.restore(data)
	else:
		run = ScrollRun.new(area, _grade(grade_id), _new_seed())
		save["run"] = run.to_save()
		SaveStore.write(save)
	run.fight_math = ScrollRun.fights_setting(save)
	var s := ScrollScreen.new()
	s.debug_jump = _in_debug_jump
	s.setup(run, save, debug_on)
	# through the door: the boss, then the mini map
	s.finished.connect(func():
		# no heart lost on the way: the level's star (beside its clear mark)
		if not run.hurt:
			SaveData.add_star(save, str(area.get("world", area["id"])), grade_id)
		_start_stage(area, grade_id, AreaFlow.next_stage(area, "")))
	_swap.call_deferred(s)


## One step after the crossing (AreaFlow): the boss duel (a miniboss duel
## if an area still names one) or the mini map. The step is saved before it starts, so the map's "Go"
## (after the app closes) opens the same step again.
func _start_stage(area: Dictionary, grade_id: int, stage: String) -> void:
	if not access.allows(str(area.get("id", "")), grade_id):
		show_map.call_deferred()
		return
	stage = AreaFlow.live_stage(area, stage)  # an old save's miniboss duel: the boss
	var level := int(_grade(grade_id).get("num", play_grade))
	_unlocked_before = AreaFlow.unlocked_list(save, Content.worlds(), level)
	_beaten_before = AreaFlow.level_beaten(save, Content.worlds(), level)
	_log_place(area, grade_id)
	if stage != AreaFlow.MAP:
		PlayLog.event(stage + "_start")
	AreaFlow.enter(save, area, grade_id, stage)
	SaveStore.write(save)
	# between the parts of a level: the step is saved, so Go picks it up tomorrow
	if stage != AreaFlow.MAP and _rest_if_due():
		return
	match stage:
		AreaFlow.DUEL:
			_start_duel(area, grade_id)
		AreaFlow.BOSS:
			_start_boss(area, grade_id)
		_:
			# finishing the pass (every world beaten at this Level, even one
			# lower than a grown-up picked) moves on: the next Level at Lava
			var next := AreaFlow.move_on_level(save, Content.worlds(), level, _beaten_before) if access.full else 0
			# the first full pass of a Level wins its hero ("New hero!" on the map)
			var heroes := Store.grant_level_rewards(Store.catalog(), save, Content.worlds())
			if not heroes.is_empty():
				PlayLog.event("hero_won", {"heroes": heroes})
				SaveStore.write(save)
			var won := _boss_win
			_boss_win = ""
			if next > 0:
				play_grade = next
				save["difficulty"] = next
				SaveStore.write(save)
				show_world_map.call_deferred(0, heroes, Ellwynn.after_boss_lines(won, true, false, level))
			else:
				play_grade = level
				var unlocked := _newly_unlocked(level) if access.full else -1
				# The last Level still gets its congratulations even without a next Level.
				show_world_map.call_deferred(unlocked, heroes, Ellwynn.after_boss_lines(won, won == "pass", unlocked >= 0, level))


## The miniboss duel. A loss restarts the duel by itself (FightScreen), so
## it only ends in a win, which leads to the boss.
func _start_duel(area: Dictionary, grade_id: int) -> void:
	_play_level_music(area)
	menu.visible = true
	var f := FightScreen.new()
	f.save = save
	var fg := LevelLook.miniboss_fight(_grade(grade_id), _fight_of(grade_id))
	f.setup(SeededRng.new(_new_seed()), int(fg["grade"]), area["miniboss"], false, true, debug_on)
	f.fight.set_math(fg)
	LevelLook.apply(f.fight, _grade(grade_id))
	f.done.connect(func(won: bool):
		if won and not _in_debug_jump:
			# the miniboss's card in the monster book (saved by _start_stage)
			Book.record(save, str(area["miniboss"]), int(_grade(grade_id).get("num", play_grade)))
		_start_stage(area, grade_id, AreaFlow.next_stage(area, AreaFlow.DUEL) if won else AreaFlow.DUEL))
	_swap.call_deferred(f)


## The boss fight: a duel with the world's boss, a step harder than the
## miniboss duels were (Terrence 2026-12-08: the Match Bounce boss is gone
## from the levels). A loss shows "Try again" and starts the duel over by
## itself (FightScreen), so it only ends in a win: the bucket of the world's
## currency (banked by the screen), then the mini map.
func _start_boss(area: Dictionary, grade_id: int) -> void:
	var world := str(area.get("world", "lava_caves"))
	Music.play_boss(world)
	menu.visible = true
	var f := FightScreen.new()
	f.save = save
	# the boss brings in the next world's idea (logic/fight/level_look.gd)
	var fg := LevelLook.boss_fight(_grade(grade_id), _fight_of(grade_id))
	f.setup(SeededRng.new(_new_seed()), int(fg["grade"]), str(area["boss"]), false, true, debug_on)
	f.fight.set_math(fg)
	LevelLook.apply(f.fight, _grade(grade_id), true)
	# big bonuses come once: the first clear of a world at a Level, the most
	# for the clear that finishes the Level; a replay pays small
	var bonus := AreaFlow.boss_bonus(save, Content.worlds(), world, grade_id)
	f.set_bonus(bonus)
	f.done.connect(func(won: bool):
		if won:
			_boss_win = bonus
		_start_stage(area, grade_id, AreaFlow.next_stage(area, AreaFlow.BOSS) if won else AreaFlow.BOSS))
	_swap.call_deferred(f)


var _unlocked_before := []
var _beaten_before := false
## The bonus of the boss just beaten ("first", "pass", "replay"), "" none.
var _boss_win := ""


## The world the boss just unlocked at this Level (its lock pops off on the
## map), or -1.
func _newly_unlocked(level: int) -> int:
	for i in AreaFlow.unlocked_list(save, Content.worlds(), level):
		if not _unlocked_before.has(i):
			return i
	return -1


## The map of the worlds at the menu's Level: Play on the main menu opens
## it, and it follows each boss. Tapping an open world plays it; locked
## worlds wait for the one before them to be beaten at this Level. The menu
## button leads back to the main menu.
func show_world_map(just_unlocked := -1, new_heroes := [], lines := []) -> void:
	var fam := _family()
	if fam != null:
		fam.poke()
	if _rest_if_due():
		return
	var w := WorldMapScreen.new()
	w.access = access
	if not access.full:
		play_grade = 1
		just_unlocked = -1
	w.setup(save, Content.worlds(), just_unlocked, play_grade, new_heroes)
	w.lines = lines
	w.open_world.connect(func(world: Dictionary):
		area_id = world["area"]
		_enter_area())
	_swap(w)
	menu.visible = true
	Music.play_menu()
