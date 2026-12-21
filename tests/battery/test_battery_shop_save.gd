## Battery: every shop item and the save file, exhaustively.
##   TEST_FILTER=battery godot --headless --path . --script tests/run_tests.gd
## The shop: every item in content/store.json is drawn (hero art, all six
## dice faces), and buying runs the full path for each one: too little,
## exactly enough, bought, in use, never charged twice, Level heroes never
## for sale. The save: every field survives a write and a read, broken or
## half-written files never crash and never lose the last good save, and a
## save that was read and written again is unchanged.
extends "res://tests/support/test_case.gd"

const Store := preload("res://logic/core/store.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const SaveStore := preload("res://game/save_store.gd")
const Content := preload("res://logic/core/content.gd")
const AreaFlow := preload("res://logic/path/area_flow.gd")
const Look := preload("res://game/ui/look.gd")
const DiceSkins := preload("res://game/ui/dice_skins.gd")
const WeaponArt := preload("res://game/ui/weapon_art.gd")
const HeadTopper := preload("res://game/ui/head_topper.gd")

const TMP := "user://battery_saves/"


func _fresh() -> Dictionary:
	return SaveData.new_profile("battery")


func test_every_item_is_drawn() -> bool:
	var cat := Store.catalog()
	for it in cat["items"]:
		var id := str(it["id"])
		if it["kind"] == "hero":
			check(it.has("art") and ResourceLoader.exists(str(it["art"])), "%s: hero art %s exists" % [id, it.get("art", "?")])
			var tex := Look.hero_texture(id)
			check(tex != null and tex.get_width() > 0, "%s: hero texture draws" % id)
			var half := Look.hero_texture_half(id)
			check(half != null and half.get_width() > 0, "%s: half-size crossing texture draws" % id)
		elif it["kind"] == "dice":
			for v in range(1, 7):
				var f := DiceSkins.face(id, v)
				check(f != null and f.get_width() > 0, "%s: die face %d draws" % [id, v])
		elif it["kind"] == "weapon":
			if id in ["basic_shield", "acorn_shield"]:
				var tex := WeaponArt.SHIELD if id == "basic_shield" else WeaponArt.ACORN_SHIELD
				check(tex.get_width() > 0, "%s: shield texture draws" % id)
			else:
				check(WeaponArt.texture(id).get_width() > 0, "%s: weapon art draws" % id)
				check(WeaponArt.GRIPS.has(id) and WeaponArt.POSES.has(id), "%s: weapon has a grip and a pose" % id)
		elif it["kind"] == "topper":
			# Level toppers (PR #72) are code-drawn pixel grids; "None" has none
			if id == Store.default_id(cat, "topper"):
				check(HeadTopper.grid(id).is_empty(), "%s: the free topper draws nothing" % id)
			else:
				check(not HeadTopper.grid(id).is_empty(), "%s: topper has a pixel grid" % id)
				check(HeadTopper.size_of(id).x > 0, "%s: topper has a size" % id)
		else:
			check(false, "%s: unknown kind %s" % [id, it["kind"]])
		check(str(it.get("name", "")) != "", "%s: has a name for its card" % id)
	return true


func test_every_item_buys_exactly_once() -> bool:
	var cat := Store.catalog()
	var ids := {}
	for it in cat["items"]:
		var id := str(it["id"])
		check(not ids.has(id), "%s: id is unique" % id)
		ids[id] = true
		var s := _fresh()
		if not it.has("price"):
			if Store.reward_level(it) > 0:
				eq(Store.state(cat, s, id), Store.LEVEL, "%s: Level hero waits for its Level" % id)
				check(not Store.buy(cat, s, id), "%s: a Level hero can't be bought" % id)
			else:
				check(Store.owns(cat, s, id), "%s: free item owned from the start" % id)
			continue
		var p: Dictionary = it["price"]
		var cur := str(p["currency"])
		var amount := int(p["amount"])
		check(amount > 0, "%s: price above zero" % id)
		check(cat["currencies"].has(cur), "%s: priced in a real currency (%s)" % [id, cur])
		if not Store.is_open(cat, cur):
			eq(Store.state(cat, s, id), Store.LOCKED, "%s: closed currency locks it" % id)
			continue
		Store.add(s, cur, amount - 1)
		eq(Store.state(cat, s, id), Store.SHORT, "%s: one short is greyed" % id)
		check(not Store.buy(cat, s, id), "%s: can't buy one short" % id)
		eq(Store.balance(s, cur), amount - 1, "%s: nothing taken when short" % id)
		Store.add(s, cur, 1)
		eq(Store.state(cat, s, id), Store.BUY, "%s: exactly enough is Buy" % id)
		check(Store.buy(cat, s, id), "%s: bought" % id)
		eq(Store.balance(s, cur), 0, "%s: exactly the price spent" % id)
		eq(Store.state(cat, s, id), Store.OWNED, "%s: owned after buying" % id)
		Store.add(s, cur, amount * 3)
		check(not Store.buy(cat, s, id), "%s: can't buy twice" % id)
		eq(Store.balance(s, cur), amount * 3, "%s: never charged twice" % id)
		check(Store.equip(cat, s, id), "%s: equips" % id)
		eq(Store.state(cat, s, id), Store.EQUIPPED, "%s: in use" % id)
		# what was bought survives the save file
		var back := SaveData.from_text(SaveData.to_text(s), "battery")
		check(Store.owns(cat, back, id), "%s: still owned after save and load" % id)
		eq(Store.equipped(cat, back, str(it["kind"])), id, "%s: still in use after save and load" % id)
	for kind in Store.KINDS:
		var d := Store.default_id(cat, kind)
		check(d != "" and Store.owns(cat, _fresh(), d), "%s: a fresh child owns the default %s" % [kind, d])
	return true


func test_shop_has_items_for_every_open_currency() -> bool:
	var cat := Store.catalog()
	for cur in Store.open_currencies(cat):
		var n := 0
		for it in cat["items"]:
			if it.has("price") and str(it["price"]["currency"]) == str(cur):
				n += 1
		check(n > 0, "currency %s can be spent on something" % cur)
	return true


func test_save_round_trips_a_full_play() -> bool:
	var s := _fresh()
	var cat := Store.catalog()
	# beat every world at every Level, earn and spend in every currency
	for w in Content.worlds():
		for lv in range(1, Content.LEVEL_COUNT + 1):
			var gid := Content.level_id(str(w["id"]), lv)
			SaveData.add_mark(s, str(w["id"]), gid)
			SaveData.add_star(s, str(w["id"]), gid)
	for cur in cat["currencies"]:
		Store.add(s, str(cur), 500)
	for it in cat["items"]:
		Store.buy(cat, s, str(it["id"]))
	SaveData.add_gems(s, 77)
	var text := SaveData.to_text(s)
	var back := SaveData.from_text(text, "battery")
	for k in s:
		if k in ["schema", "version", "game", "profile", "parent_open"]:
			continue
		eq(back.get(k), s[k], "field %s survives save and load" % k)
	eq(SaveData.to_text(back), SaveData.to_text(SaveData.from_text(SaveData.to_text(back), "battery")), "a reloaded save is stable")
	for lv in range(1, Content.LEVEL_COUNT + 1):
		check(AreaFlow.level_beaten(back, Content.worlds(), lv), "Level %d still beaten after reload" % lv)
	return true


func test_broken_save_text_never_crashes() -> bool:
	var good := SaveData.to_text(_fresh())
	var cases := ["", "{", "null", "[]", "42", "\"text\"", "{\"gems\": \"lots\"}",
			"{\"owned\": 5, \"hero\": [], \"dice\": {}, \"marks\": \"x\"}",
			"{\"currencies\": {\"gems\": -5}}", "{\"version\": \"9\"}",
			good.left(good.length() / 2), good + "garbage", "\u0000\u0001\u0002"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 40:
		# random cuts and byte flips of a real save
		var t := good.left(rng.randi_range(0, good.length()))
		if t.length() > 3:
			var at := rng.randi_range(0, t.length() - 1)
			t = t.left(at) + char(rng.randi_range(32, 126)) + t.substr(at + 1)
		cases.append(t)
	var cat := Store.catalog()
	for t in cases:
		var s := SaveData.from_text(t, "battery")
		check(s is Dictionary and s.get("profile") == "battery", "loads something for %s" % t.left(40).c_escape())
		check(typeof(s.get("gems")) == TYPE_INT, "gems is a number for %s" % t.left(40).c_escape())
		check(s.get("owned") is Array and s.get("marks") is Dictionary, "lists are lists for %s" % t.left(40).c_escape())
		for kind in Store.KINDS:
			check(Store.owns(cat, s, Store.equipped(cat, s, kind)), "%s in use is owned for %s" % [kind, t.left(40).c_escape()])
	return true


func test_save_file_write_and_read() -> bool:
	var old_dir := SaveStore.dir
	var old_profile := SaveStore.profile
	DirAccess.make_dir_recursive_absolute(TMP)
	SaveStore.dir = TMP
	SaveStore.profile = "battery"
	var s := _fresh()
	SaveData.add_gems(s, 9)
	SaveStore.write(s)
	var back := SaveStore.read()
	eq(back.get("gems"), 9, "gems read back from the file")
	check(not FileAccess.file_exists(SaveStore.path() + ".tmp"), "no temp file left after a write")
	# the game was closed between writing the temp file and replacing the
	# save: the temp file is a whole save, so it must not be lost
	var p := SaveStore.path()
	SaveData.add_gems(s, 1)
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	f.store_string(SaveData.to_text(s))
	f.close()
	DirAccess.remove_absolute(p)
	eq(SaveStore.read().get("gems"), 10, "a save caught between temp file and rename is read from the temp file")
	# a half-written temp file next to a good save: the good save wins
	SaveStore.write(s)
	f = FileAccess.open(p + ".tmp", FileAccess.WRITE)
	f.store_string("{\"gems\": 99")
	f.close()
	eq(SaveStore.read().get("gems"), 10, "a broken temp file never replaces a good save")
	DirAccess.remove_absolute(p + ".tmp")
	DirAccess.remove_absolute(p)
	SaveStore.dir = old_dir
	SaveStore.profile = old_profile
	return true


func test_roster_survives_a_close_mid_write() -> bool:
	var ProfileStore = load("res://game/profile_store.gd")
	var old_dir := SaveStore.dir
	var old_profile := SaveStore.profile
	DirAccess.make_dir_recursive_absolute(TMP + "roster/")
	SaveStore.dir = TMP + "roster/"
	ProfileStore.load_roster()
	ProfileStore.finish_setup("Robin", "")
	var id := str(ProfileStore.active()["id"])
	# closed after the old roster was removed, before the rename
	var p: String = ProfileStore.path()
	DirAccess.copy_absolute(p, p + ".tmp")
	DirAccess.remove_absolute(p)
	ProfileStore.load_roster()
	eq(str(ProfileStore.active()["id"]), id, "the same child comes back from the temp roster")
	eq(str(ProfileStore.active().get("nickname", ProfileStore.active().get("name", ""))), "Robin", "with their name")
	for f in DirAccess.get_files_at(SaveStore.dir):
		DirAccess.remove_absolute(SaveStore.dir.path_join(f))
	SaveStore.dir = old_dir
	SaveStore.profile = old_profile
	return true
