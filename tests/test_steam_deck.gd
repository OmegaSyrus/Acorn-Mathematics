## Steam Deck: telling a Deck from other machines, and the letters for typing
## a name without a keyboard. (The controller, touch and every screen at the
## Deck's size: tools/deck_check.)
extends "res://tests/support/test_case.gd"

const SteamDeck := preload("res://game/steam_deck.gd")
const NameKeys := preload("res://game/ui/name_keys.gd")
const M3 := preload("res://game/ui/m3.gd")


func test_knows_a_deck() -> bool:
	check(SteamDeck.deck_from("1", "", ""), "Steam says it is a Deck")
	check(SteamDeck.deck_from("", "Valve", "Jupiter"), "the LCD Deck outside Steam")
	check(SteamDeck.deck_from("", "Valve", "Galileo"), "the OLED Deck outside Steam")
	check(not SteamDeck.deck_from("0", "", ""), "SteamDeck=0 is no Deck")
	check(not SteamDeck.deck_from("", "Valve", "Index"), "another Valve machine")
	check(not SteamDeck.deck_from("", "ASUS", "Jupiter"), "another maker's Jupiter")
	return failures.is_empty()


func _typed(keys: NameKeys, ids: Array) -> String:
	for id in ids:
		keys.press(id)
	return keys.text


func test_types_a_name() -> bool:
	var k := NameKeys.new()
	k.open("Player 1", 12)
	eq(_typed(k, ["Z", "O", "E"]), "Zoe", "the first letter replaces the old name, then small letters")
	eq(_typed(k, [NameKeys.SPACE, "M", "A"]), "Zoe Ma", "a new word starts big")
	eq(_typed(k, [NameKeys.DELETE, NameKeys.DELETE]), "Zoe ", "Delete takes one letter")
	eq(_typed(k, ["J", NameKeys.SHIFT, "J"]), "Zoe JJ", "Shift makes the next one big")
	eq(_typed(k, ["K"]), "Zoe JJk", "and only the next one")
	k.open("Mary-Ann", 12)
	eq(_typed(k, [NameKeys.DELETE]), "", "the first Delete clears the old name")
	eq(_typed(k, [NameKeys.SPACE]), "", "a name does not start with a space")
	eq(_typed(k, "ABCDEFGHIJKLMN".split("")), "Abcdefghijkl", "never more than 12 letters")
	k.free()
	return failures.is_empty()


func test_keys_are_big_and_apart() -> bool:
	var k := NameKeys.new()
	var rects := k.pad_targets()
	eq(rects.size(), 32, "26 letters, Shift, Delete, ', -, Space and Done")
	for i in rects.size():
		var r: Rect2 = rects[i]
		check(r.size.x >= M3.TARGET and r.size.y >= M3.TARGET, "key %d is %s" % [i, r.size])
		check(M3.SAFE.grow(8).encloses(r), "key %d leaves the band: %s" % [i, r])
		for j in range(i + 1, rects.size()):
			check(not r.intersects(rects[j]), "keys %d and %d overlap" % [i, j])
	k.free()
	return failures.is_empty()
