## Reached exclusively from Grown-ups. Payment runs in the platform's native sheet.
extends Node2D

signal back
const Access := preload("res://game/billing/game_access.gd")
const Choice := preload("res://game/ui/choice_widget.gd")
const RoundBox := preload("res://game/ui/round_box.gd")
const BACK := Rect2(138, 24, 126, 58)
const BUY := Rect2(170, 318, 348, 76)
const RESTORE := Rect2(536, 318, 254, 76)
const INK := Color("fff7e3")
const MUTED := Color("cbbfd7")
const GOLD := Color("ffd069")
const GREY := Color("433953")
const TEAL := Color("13645d")

var access: Access
var choice: Choice
var restored := false
var _actions := []


func _ready() -> void:
	choice = Choice.new()
	add_child(choice)
	access.changed.connect(_update)
	choice.picked.connect(_choose)
	_update()
	access.restore()


func _exit_tree() -> void:
	# Closing the panel during a price recheck cancels the request to open checkout.
	if access.store != null and access.store.has_method("leave"):
		access.store.leave()


func _update() -> void:
	var targets := [BACK]
	_actions = ["back"]
	if access.can_buy():
		targets.append(BUY)
		_actions.append("buy")
	if not access.busy() and access.store != null:
		targets.append(RESTORE)
		_actions.append("restore")
	choice.present(targets)
	queue_redraw()


func _choose(index: int) -> void:
	match _actions[index]:
		"back":
			back.emit()
		"buy":
			restored = false
			access.buy()
		"restore":
			restored = true
			access.restore()


func _status() -> String:
	match access.state:
		"checking": return "Checking purchases…"
		"verifying": return "Verifying your purchase…"
		"revoked": return "Purchase no longer active. Restore to check again."
		"checkout": return "Complete your purchase in " + access.store_name + "."
		"confirming": return "Confirming your purchase…"
		"pending": return "Payment pending. Access starts when payment clears."
		"cancelled": return "Purchase cancelled."
		"offline": return "Store unavailable. Try Restore when connected."
		"unavailable": return "The full game is unavailable in the store."
		"unconfigured": return "Billing setup is incomplete for this build."
		"failed": return "Purchase interrupted. Restore to check before retrying."
		"unverified": return "Could not verify purchase. Try Restore or contact support."
		"retry_ack": return "Confirmation failed. Use Restore to retry."
		"owned": return "Purchase restored." if restored else "Your purchase is active."
		"available":
			if restored:
				return "No purchase found for this store account."
	return "You can review the total before paying."


func _draw() -> void:
	draw_rect(Rect2(-480, -100, 1920, 740), Color("19132a"))
	_button(BACK, "Back", GREY)
	_text(Rect2(268, 26, 424, 54), "Full game", 36, GOLD)
	RoundBox.fill(self, Rect2(140, 108, 680, 314), Color("2d233f"), 24)
	_text(Rect2(156, 126, 648, 52), "Acorn Math: Arithmetic", 33, INK)
	_text(Rect2(156, 188, 648, 34),
			"All five worlds and ten levels are included." if access.full else "Lava Caves level 1 is free to play and replay.", 23, INK)
	_text(Rect2(156, 229, 648, 32),
			"All players on this device can use the full game." if access.full else "One purchase includes all five worlds and ten levels for everyone here.", 21, MUTED)
	_text(Rect2(156, 266, 648, 32), access.store_name + "  ·  No subscription", 20, GOLD)
	if access.full:
		_button(BUY, "Full game unlocked", TEAL)
	elif access.can_buy():
		_button(BUY, "Buy  ·  " + access.price, TEAL)
	else:
		_button(BUY, "Payment pending" if access.state == "pending" else "Buy", GREY, MUTED)
	_button(RESTORE, "Restore purchase", Color("464572") if "restore" in _actions else GREY,
			INK if "restore" in _actions else MUTED)
	_text(Rect2(132, 431, 696, 38), _status(), 22, GOLD)
	_text(Rect2(132, 478, 696, 34), "Restore with the same store account. Saved progress is separate.", 19, MUTED)


func _button(rect: Rect2, label: String, color: Color, ink := INK) -> void:
	RoundBox.fill(self, rect, color, 15)
	_text(rect, label, 24, ink)


func _text(rect: Rect2, label: String, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	while size > 14 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > rect.size.x - 14:
		size -= 1
	var y := rect.get_center().y + (font.get_ascent(size) - font.get_descent(size)) / 2
	draw_string(font, Vector2(rect.position.x, y), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size, color)
