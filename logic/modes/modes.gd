## The modes on the main menu (Phase 6 of the ship plan, 2026-11-28): the
## Arena (fights only, logic/modes/arena_run.gd). It opens as the child meets
## monsters on the path (logic/core/book.gd) and pays small, so the path
## stays the way forward. (Bounce, the beaten bosses' boards again, was
## removed 2026-12-08: Terrence, "it doesn't work". An old save may still
## list "bounce" in modes_seen; nothing reads it.)
##
## A mode that has just opened shows "New!" on its button until it is first
## tapped: save["modes_seen"] = ["arena", ...].
extends RefCounted

const Book := preload("res://logic/core/book.gd")

const ARENA := "arena"
const SEEN_KEY := "modes_seen"


static func is_open(save: Dictionary, mode: String) -> bool:
	match mode:
		ARENA:
			return Book.arena_open(save)
	return false


## Open and not tapped yet: the button wears "New!".
static func is_new(save: Dictionary, mode: String) -> bool:
	return is_open(save, mode) and not seen(save).has(mode)


static func seen(save: Dictionary) -> Array:
	var s = save.get(SEEN_KEY, [])
	return s if s is Array else []


## The button was tapped while open: "New!" comes off for good.
static func mark_seen(save: Dictionary, mode: String) -> void:
	var s := seen(save).duplicate()
	if not s.has(mode):
		s.append(mode)
	save[SEEN_KEY] = s
