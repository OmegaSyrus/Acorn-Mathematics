## The menu button at the top right, beside the gems (Terrence 2026-11-05).
## Tapping it pauses the game and opens a small menu: "Main Menu" goes back
## to the main menu (a crossing in progress stays saved, so "Go" there picks
## it up again), "Play" closes the menu. Lives in the 960x540 design space,
## above every screen; main.gd shows it while a level is being played.
##
## On a crossing, a fight or a boss (ask_first, set by main.gd) "Main Menu"
## asks first (Terrence 2026-12-18): "Leave the game?" with "Unsaved
## progress will be lost.", Yes leaves, No goes back to playing.
extends Node2D

signal home
## Quit (PC builds only): main.gd saves and closes the game.
signal quit_game

const Pointer := preload("res://game/ui/pointer.gd")
const FramePicker := preload("res://game/ui/frame_rate_picker.gd")
const RoundBox := preload("res://game/ui/round_box.gd")

const SIZE := 52.0
const MARGIN := 8.0
## Extra tap area round the button, so a small finger still hits it.
const TAP_PAD := 14.0
const PANEL := Rect2(300, 120, 360, 300)
const RATE_PANEL := Rect2(300, 56, 360, 370)
const RATE_RECT := Rect2(340, 120, 280, 62)
const HOME_RECT := Rect2(340, 196, 280, 88)
const PLAY_RECT := Rect2(340, 302, 280, 88)
const YES_RECT := Rect2(330, 312, 140, 84)
const NO_RECT := Rect2(490, 312, 140, 84)
## On a PC the panel grows by a Quit row under Play.
const QUIT_RECT := Rect2(340, 406, 280, 72)
const QUIT_GROW := 92.0
const INK := Color(0.96, 0.94, 0.9)
const DARK := Color(0.07, 0.04, 0.08)

var is_open := false
var frame_picker: FramePicker
## "Main Menu" asks "Leave the game?" first (a fight or crossing in progress).
var ask_first := false
## A Quit button (Windows and Linux; a tablet app is closed by the system).
var can_quit := OS.has_feature("pc")
## The question is up instead of the menu.
var asking := false
var _panel_time := 0.0


func _ready() -> void:
	add_to_group(&"pad_menu")
	add_to_group(&"pad_modal")
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 100
	get_viewport().size_changed.connect(queue_redraw)


## Top right of what the screen shows (x 840 on a 4:3 tablet, 912 on 16:10,
## 960 on 16:9), so it always sits in the corner. Screens put the gems just
## left of it.
static func button_rect(vp: Viewport) -> Rect2:
	var shown_w := vp.get_visible_rect().size.x
	var right := minf(960.0, 480.0 + shown_w / 2.0) - MARGIN
	return Rect2(right - SIZE, MARGIN, SIZE, SIZE)


## The controller cursor's targets (game/pad_cursor.gd): the corner button,
## or the open panel's buttons (and nothing else while it is open).
func pad_targets() -> Array:
	if not is_open:
		return [button_rect(get_viewport())]
	if asking:
		return [YES_RECT, NO_RECT]
	var out := [HOME_RECT, PLAY_RECT]
	if frame_picker != null:
		out.push_front(RATE_RECT)
	if can_quit:
		out.append(QUIT_RECT)
	return out


func pad_modal() -> bool:
	return is_open and not _picking_rate()


## Where the hand starts: No in the question, else Play (back to the game).
func pad_focus() -> Rect2:
	return NO_RECT if asking else PLAY_RECT


## The frame rate picker is open on top of the menu.
func _picking_rate() -> bool:
	return frame_picker != null and frame_picker.visible


func open() -> void:
	if is_open:
		return
	is_open = true
	_panel_time = Time.get_ticks_msec() / 1000.0
	get_tree().paused = true
	# timers made with create_timer keep running while paused; this stops them
	Engine.time_scale = 0.0
	queue_redraw()


func close() -> void:
	if not is_open:
		return
	if frame_picker != null:
		frame_picker.close()
	is_open = false
	asking = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var press := Pointer.is_press(event)
	if is_open:
		# the menu takes every tap while it is up
		if press or Pointer.is_release(event) or Pointer.is_drag(event):
			get_viewport().set_input_as_handled()
		if not press:
			return
		var pos := Pointer.local_pos(self, event)
		if asking:
			if YES_RECT.has_point(pos):
				close()
				home.emit()
			elif NO_RECT.has_point(pos) or not PANEL.has_point(pos):
				close()
			return
		if frame_picker != null and RATE_RECT.has_point(pos):
			frame_picker.open()
		elif HOME_RECT.has_point(pos):
			if ask_first:
				asking = true
				queue_redraw()
				return
			close()
			home.emit()
		elif can_quit and QUIT_RECT.has_point(pos):
			close()
			quit_game.emit()
		elif PLAY_RECT.has_point(pos) or not _menu_panel().has_point(pos):
			close()
		return
	if press and button_rect(get_viewport()).grow(TAP_PAD).has_point(Pointer.local_pos(self, event)):
		get_viewport().set_input_as_handled()
		open()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		pad_toggle()
		get_viewport().set_input_as_handled()


## Escape, or a controller's Start (game/pad_cursor.gd): a question steps
## back, an open menu closes, a closed one opens.
func pad_toggle() -> void:
	if not visible or _picking_rate():
		return
	if asking:
		asking = false
		queue_redraw()
	elif is_open:
		close()
	else:
		open()


## A controller's B (or Luna's Back): steps back out of the menu. False when
## there was nothing here to step out of.
func pad_back() -> bool:
	if not visible or not is_open or _picking_rate():
		return false
	pad_toggle()
	return true


func _menu_panel() -> Rect2:
	if asking:
		return PANEL
	var p := RATE_PANEL if frame_picker != null else PANEL
	if can_quit:
		p.size.y += QUIT_GROW
	return p


func _draw() -> void:
	if not visible:
		return
	_draw_button(button_rect(get_viewport()))
	if not is_open:
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(-480, -100, 1920, 740), Color(0, 0, 0, 0.6))
	var panel := _menu_panel()
	RoundBox.fire(self, panel, _panel_time, 24.0)
	if asking:
		_label(font, Vector2(PANEL.position.x, PANEL.position.y + 60), PANEL.size.x, "Leave the game?", 36)
		_label(font, Vector2(PANEL.position.x, PANEL.position.y + 116), PANEL.size.x, "Unsaved progress", 28)
		_label(font, Vector2(PANEL.position.x, PANEL.position.y + 152), PANEL.size.x, "will be lost.", 28)
		RoundBox.button(self, YES_RECT, Color(0.62, 0.2, 0.16), 18.0)
		_label(font, YES_RECT.position + Vector2(0, 56), YES_RECT.size.x, "Yes", 40)
		RoundBox.button(self, NO_RECT, Color(0.2, 0.62, 0.3), 18.0)
		_label(font, NO_RECT.position + Vector2(0, 56), NO_RECT.size.x, "No", 40)
		return
	_label(font, Vector2(panel.position.x, panel.position.y + 50), panel.size.x, "Menu", 40)
	if frame_picker != null:
		frame_picker.draw_button(self, RATE_RECT)
	RoundBox.button(self, HOME_RECT, Color(0.42, 0.36, 0.33), 18.0)
	_label(font, HOME_RECT.position + Vector2(0, 58), HOME_RECT.size.x, "Main Menu", 40)
	RoundBox.button(self, PLAY_RECT, Color(0.2, 0.62, 0.3), 18.0)
	_label(font, PLAY_RECT.position + Vector2(0, 58), PLAY_RECT.size.x, "Play", 40)
	if can_quit:
		RoundBox.button(self, QUIT_RECT, Color(0.62, 0.2, 0.16), 18.0)
		_label(font, QUIT_RECT.position + Vector2(0, 50), QUIT_RECT.size.x, "Quit", 36)


## A round dark button with three bars, in the fiery boxes' rim colour.
func _draw_button(r: Rect2) -> void:
	RoundBox.button(self, r, Color(0.12, 0.05, 0.07, 0.9), 14.0)
	RoundBox.frame(self, r, RoundBox.FIRE_RIM, 3.0, 14.0)
	for k in 3:
		var y := r.position.y + 15.0 + k * 11.0
		RoundBox.fill(self, Rect2(r.position.x + 13, y, r.size.x - 26, 6), INK, 3.0)


func _label(font: Font, at: Vector2, w: float, text: String, size: int) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 7, DARK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, INK)
