extends "res://tests/support/test_case.gd"

const Access := preload("res://game/billing/game_access.gd")
const TestStore := preload("res://tools/billing_check/test_store.gd")
const SaveStore := preload("res://game/save_store.gd")
const SaveData := preload("res://logic/core/save_data.gd")
const Content := preload("res://logic/core/content.gd")
const Flow := preload("res://logic/path/area_flow.gd")


func test_only_lava_one_including_replays() -> bool:
	var a := Access.new()
	a.bind_store(null, "Missing")
	check(not a.full and not a.can_buy(), "missing provider fails closed")
	for world in Content.worlds():
		for level in range(1, 11):
			var free: bool = world.id == "lava_caves" and level == 1
			eq(a.allows_world(world, level), free, "world map boundary")
			eq(a.allows(world.area, Content.level_id(world.id, level)), free, "level entry boundary")
	check(not a.allows("crystal_scroll", 1), "no alternate area with free grade id")
	check(not a.allows("lava_scroll", 2), "no alternate grade")
	return true


func test_checkout_cancel_pending_approval_refund() -> bool:
	var a := Access.new()
	var store := TestStore.new()
	a.bind_store(store, "Test")
	check(a.can_buy(), "store offers permanent unlock")
	a.buy()
	a.buy()
	a.restore()
	eq([store.purchases, store.restores, store.last_price], [1, 1, "$4.99"], "one tap only, no concurrent restore")
	check(not a.full, "opening checkout never grants")
	store.store_updated.emit("cancelled", store.price)
	check(not a.full and a.can_buy(), "cancellation keeps a retry available without granting")
	for state in ["verifying", "unverified", "pending", "unconfigured", "offline", "failed", "revoked"]:
		store.store_updated.emit(state, store.price)
		check(not a.full and not a.can_buy(), "no grant or new charge on " + state)
	store.price = "£3.99"
	a.restore()
	a.buy()
	eq(store.last_price, "£3.99", "the native sheet gets the actual localized price")
	store.pending = true
	store.refresh()
	check(not a.full and not a.can_buy(), "no double buy of a pending order")
	store.complete()
	store.complete()
	check(a.full and not a.can_buy(), "delayed and repeated callbacks are idempotent")
	store.online = false
	a.restore()
	check(a.full, "offline preserves verified ownership")
	store.online = true
	store.entitled = false
	a.restore()
	check(not a.full, "refund or account switch removes access")
	return true


func test_entitlement_is_not_progress() -> bool:
	var a := Access.new()
	var store := TestStore.new()
	a.bind_store(store, "Test")
	var first := SaveData.new_profile("child-a")
	var sibling := SaveData.new_profile("child-b")
	Flow.pick_level(first, 10)
	first["debug_unlock"] = true
	first["full_game"] = true
	check(not a.allows_world(Content.worlds()[1], 1), "save and debug flags do not grant ownership")
	store.entitled = true
	a.restore()
	check(a.allows_world(Content.worlds()[1], 10), "restoring grants access")
	eq(Flow.level_reached(sibling, Content.worlds()), 1, "new sibling still starts at one")
	eq(Flow.grown_up_level(first), 10, "selected level preserved")
	var reinstall := Access.new()
	reinstall.bind_store(store, "Test")
	check(reinstall.full, "same store account restores without another purchase")
	eq(store.purchases, 0, "no billing flow on restore")
	return true


func test_locked_replay_preserves_paid_checkpoint() -> bool:
	var before := SaveStore.dir
	SaveStore.dir = "user://billing_test/"
	DirAccess.make_dir_recursive_absolute(SaveStore.dir)
	var save := SaveData.new_profile("check")
	var run := {"area": "lava_scroll", "grade": 12, "stage": "boss"}
	save.run = run
	check(SaveStore.park_if_needed(save, "lava_scroll", 1), "checkpoint parked")
	check(save.run == null, "free run can start")
	save.run = {"area": "lava_scroll", "grade": 1, "stage": "boss"}
	check(SaveStore.park_if_needed(save, "lava_scroll", 1), "free resume")
	check(not SaveStore.resume_parked(save, "lava_scroll", 1), "unrelated run unaffected")
	check(not SaveStore.resume_parked(SaveData.new_profile("b"), "lava_scroll", 12), "isolated per child")
	check(SaveStore.resume_parked(save, "lava_scroll", 12), "paid checkpoint returned")
	eq(save.run, run, "exact checkpoint")
	check(not SaveStore.resume_parked(save, "lava_scroll", 12), "only once")
	SaveStore.park_if_needed(save, "lava_scroll", 1)
	SaveStore.remove_profile("check")
	check(not SaveStore.resume_parked(save, "lava_scroll", 12), "deletion also clears held checkpoint")
	SaveStore.dir = before
	return true
