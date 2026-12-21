extends "res://tests/fight/fight_test_base.gd"

const Fight := preload("res://logic/fight/fight.gd")
const Duel := preload("res://logic/fight/duel.gd")
const Rng := preload("res://logic/core/rng.gd")
const SaveData := preload("res://logic/core/save_data.gd")


func _fight(weapon: String) -> Fight:
	return Fight.new(Rng.new(42), 1, "test", 12, false, weapon)


func _roll(f: Fight, right: bool) -> Dictionary:
	var index: int = f.attack.answer_index
	var out := f.choose(index if right else (index + 1) % 4)
	if not f.is_over():
		f.next_exchange()
	return out


func test_acorn_shield_earns_exactly_one_extra_bash() -> bool:
	var f := _fight("acorn_shield")
	for success in [true, false, true]:
		check(_roll(f, success).phase == Fight.Phase.BLOCK, "block first")
		check(_roll(f, true).phase == Fight.Phase.BASH, "one regular bash")
		if success:
			check(_roll(f, false).phase == Fight.Phase.BASH, "extra bash earned")
		check(f.phase == Fight.Phase.BLOCK, "return to defence")
	check(f.hero_hearts == 2 and f.monster_hearts == 9, "only failed blocks hurt")
	return true


func test_bow_draw_and_release() -> bool:
	var f := _fight("bow")
	check(_roll(f, false).hero_hit and f.phase == Fight.Phase.DRAW, "failed draw hurts")
	check(_roll(f, true).damage == 0 and f.phase == Fight.Phase.SHOOT, "draw does no damage")
	check(_roll(f, false).hero_hit and f.phase == Fight.Phase.DRAW, "failed shot hurts and resets")
	_roll(f, true)
	check(_roll(f, true).damage == 3 and f.phase == Fight.Phase.DRAW, "shot deals three then resets")
	check(f.hero_hearts == 1 and f.monster_hearts == 9, "no other damage")
	return true


func test_bow_damage_across_foes_and_retry() -> bool:
	var f := Duel.new(Rng.new(42), 1, "bog_miniboss", 4, "bow")
	_roll(f, true)
	_roll(f, true)
	check(f.monster_hearts == 1 and f.foe == 1 and f.foes[0].hearts == 0 and f.foes[1].hearts == 1,
			"extra damage reaches the second foe")
	_roll(f, true)
	check(_roll(f, true).damage == 1 and f.state == Fight.State.WON, "final shot capped at one")
	f.restart()
	check(f.phase == Fight.Phase.DRAW and f.foe == 0, "rematch needs a new draw")
	return true


func test_hammer_combo_breaks_on_miss() -> bool:
	var f := _fight("warhammer")
	var hits := []
	for right in [true, false, true, true, true]:
		hits.append(_roll(f, right).damage)
	check(hits == [1, 0, 1, 2, 1] and f.hero_hearts == 2, "three damage per pair")
	return true


func test_frost_absorbs_one_miss() -> bool:
	var f := _fight("frost_wand")
	for i in 3:
		_roll(f, true)
	check(f.charge == 2, "freeze holds without stacking")
	check(_roll(f, false).absorbed and f.hero_hearts == 3 and f.charge == 0, "safe miss")
	check(_roll(f, false).hero_hit and f.hero_hearts == 2, "only one free miss")
	return true


func test_boomerang_has_one_safe_return() -> bool:
	var f := _fight("boomerang")
	check(_roll(f, false).hero_hit and f.phase == Fight.Phase.STRIKE, "missed throw hurts")
	check(_roll(f, true).damage == 1 and f.phase == Fight.Phase.BONUS, "hit earns return")
	check(not _roll(f, false).hero_hit and f.phase == Fight.Phase.STRIKE, "missed return safe")
	_roll(f, true)
	check(_roll(f, true).damage == 1 and f.phase == Fight.Phase.STRIKE, "no bonus chain")
	check(f.hero_hearts == 2 and f.monster_hearts == 9, "correct damage")
	return true


func test_staff_charge_survives_misses_and_heals_at_three() -> bool:
	var f := _fight("magic_staff")
	_roll(f, true)
	_roll(f, false)
	_roll(f, true)
	check(f.charge == 2 and f.hero_hearts == 2, "a miss does not spend charges")
	check(_roll(f, true).healed and f.hero_hearts == 3 and f.charge == 0, "third hit heals")
	check(f.took_damage, "a heal does not restore a perfect run")
	for i in 3:
		_roll(f, true)
	check(f.hero_hearts == 3 and f.charge == 0, "no overhealing")
	var d := Duel.new(Rng.new(1), 1, "lava_miniboss", 4, "magic_staff")
	_roll(d, true)
	d.restart()
	check(d.charge == 1, "a rematch keeps staff charge")
	return true


func test_staff_charge_save_and_merge() -> bool:
	var a := SaveData.new_profile("a")
	var b := SaveData.new_profile("a")
	a.staff_charge = 2
	b.staff_charge = 1
	var merged := SaveData.merge([{"save": a, "saved_at": 1}, {"save": b, "saved_at": 2}], "a")
	check(merged.staff_charge == 1, "latest charge wins even after spending")
	check(SaveData.from_text('{"staff_charge":8}', "a").staff_charge == 0, "invalid charge resets")
	return true
