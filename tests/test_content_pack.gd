extends "res://tests/support/test_case.gd"

const Pack := preload("res://game/content_pack.gd")
const HeroSwing := preload("res://game/ui/hero_swing.gd")
const FighterAnim := preload("res://game/fight/fighter_anim.gd")
const Look := preload("res://game/ui/look.gd")
const FightFx := preload("res://game/fight/fight_fx.gd")
const MUSHROOM := "grumpy giant mushroom"


func _body(sprites: Array, v := 2) -> Dictionary:
	return {"game": "acorn-math", "v": v, "name": "Test", "sprites": sprites}


func _sprite() -> Dictionary:
	return {"kind": "enemy", "target": "blorp", "palette": ["#ff4422"], "rows": [
			"00011000", "00111100", "01111110", "11111111", "00011000", "00011000", "00111100", "00000000"]}


func _clip(ms: int) -> String:
	var bytes := PackedByteArray()
	bytes.resize(ms * 32)
	bytes.encode_s16(0, -32768)
	bytes.encode_s16(2, 32767)
	return Marshalls.raw_to_base64(bytes)


func test_visual_v1_and_content_v2() -> bool:
	var sprite := _sprite()
	var original := Image.create(96, 120, false, Image.FORMAT_RGBA8)
	original.fill_rect(Rect2i(16, 12, 64, 96), Color.WHITE)
	var tex := ImageTexture.create_from_image(original)
	Pack.receive({"active": {"id": "one", "pack": _body([sprite], 1)}})
	Pack.commit()
	var custom := Pack.fitted("enemy", "blorp", tex)
	check(custom != tex and custom.get_size() == tex.get_size(), "preserved footprint")
	eq(custom.get_image().get_used_rect().end.y, 108, "feet aligned")
	check(Pack.fitted("enemy", "craggy", tex) == tex, "only the approved target")
	Pack.receive({"active": {"id": "two", "pack": _body([{"kind": "enemy", "target": "blorp",
			"display_name": MUSHROOM, "sounds": {"hit": _clip(50)}}])}})
	check(Pack.fitted("enemy", "blorp", tex) == custom, "staged until safe")
	Pack.commit()
	check(Pack.fitted("enemy", "blorp", tex) == tex, "omitted image returns to original")
	eq(Pack.enemy_name("blorp", "old"), MUSHROOM, "display name")
	var wav := Pack.sound("blorp", "hit")
	check(wav != null and not wav.stereo and wav.mix_rate == 16000 and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, "mono one-shot")
	eq([wav.data.decode_s16(0), wav.data.decode_s16(2)], [-8192, 8191], "same gain as parent")
	check(not Pack.sound("blorp", "defeat"), "omitted event keeps its original")
	Pack.receive({"active": null})
	check(Pack.sound("blorp", "hit") == null and Pack.enemy_name("blorp", "old") == "old", "all parts restored")
	return true


func test_malformed_content_is_never_partly_applied() -> bool:
	var good := _sprite()
	var other := {"kind": "enemy", "target": "craggy"}
	var sound := _clip(2000)
	for fields in [{}, {"display_name": ""}, {"display_name": "[img]"}, {"display_name": "a".repeat(25)},
			{"display_name": "Bad\nname"}, {"display_name": "Ok", "stats": {}}, {"script": "res://bad.gd"},
			{"rows": []}, {"rows": good.rows, "palette": []}, {"rows": good.rows, "palette": ["#FFFFFFFF"]},
			{"rows": ["00000000"].duplicate(), "palette": good.palette}, {"sounds": {}}, {"sounds": {"voice": sound}},
			{"sounds": {"hit": "https://invalid"}}, {"sounds": {"attack": _clip(49)}}, {"sounds": {"attack": _clip(2001)}},
			{"sounds": {"hit": "X".repeat(2135) + "!"}}, {"sounds": {"hit": null}}]:
		var bad := other.duplicate()
		bad.merge(fields)
		check(Pack.decode(_body([good, bad])).is_empty(), "bad second entry rejected")
	var full := {"appear": sound, "hit": sound, "attack": sound, "defeat": sound}
	other["sounds"] = full
	check(not Pack.decode(_body([other])).is_empty(), "eight seconds accepted")
	good["sounds"] = {"hit": sound}
	check(Pack.decode(_body([good, other])).is_empty(), "aggregate audio bound")
	check(Pack.decode(_body([good], 1)).is_empty(), "no v2 fields on v1")
	for pack in [_body([good], 4), _body([good, good]), _body([null]), _body([{"kind":"enemy", "target":"../blorp", "display_name":"a"}]),
			_body([{"kind":"weapon", "target":"sword", "display_name":"a"}]), _body([good]).merged({"game":"other"}, true)]:
		check(Pack.decode(pack).is_empty(), "invalid package rejected")
	Pack.receive({"active": {"id": "ok", "pack": _body([good])}})
	Pack.receive({"active": {"id": "bad", "pack": _body([good, other])}})
	Pack.commit()
	check(Pack.sound("blorp", "hit") == null, "failed update discards pending work")
	Pack.clear()
	return true


## The full-body hero swings and the enemy attack strips are drawings of the
## shipped art, so they stand aside for a slot with its own picture.
func test_clips_of_the_shipped_art_stand_aside() -> bool:
	var was := Look.hero_id
	Look.hero_id = "fox"
	var plain := func(what: String) -> void:
		check(HeroSwing.has("fox", "sword") and HeroSwing.has("fox", "bow"), what + ": hero clips play")
		check(FighterAnim.new("blorp").has("attack"), what + ": enemy clips play")
	plain.call("shipped art")
	for slot in [["character", "fox"], ["weapon", "bow"], ["enemy", "blorp"]]:
		var s := _sprite()
		s.kind = slot[0]
		s.target = slot[1]
		Pack.receive({"active": {"id": slot[0], "pack": _body([s], 1)}})
		Pack.commit()
		eq(HeroSwing.has("fox", "sword"), slot[0] != "character", "%s: sword clip" % slot[0])
		eq(HeroSwing.has("fox", "bow"), slot[0] == "enemy", "%s: bow clip" % slot[0])
		eq(HeroSwing.release("fox", "bow") > 0.0, slot[0] == "enemy", "%s: the arrow waits for the draw" % slot[0])
		eq(FighterAnim.new("blorp").has("attack"), slot[0] != "enemy", "%s: enemy clip" % slot[0])
	Pack.receive({"active": {"id": "words", "pack": _body([{"kind": "enemy", "target": "blorp", "display_name": MUSHROOM}])}})
	Pack.commit()
	plain.call("only a new name")
	Pack.clear()
	plain.call("restored")
	Look.hero_id = was
	return true


func _frame(n: int, fill := "1") -> Array:
	var rows := []
	for y in n:
		rows.append(fill.repeat(n) if y == n / 2 else "0".repeat(n))
	return rows


## v3 (2026-12-27): an enemy's own attack effect, its shot and its impact.
func test_enemy_effect_v3() -> bool:
	var effect := {"palette": ["#ff8031", "#ffe066"], "shot": [_frame(16)], "impact": [_frame(32), _frame(32, "2")]}
	var sprite := {"kind": "enemy", "target": "surtling", "effect": effect}
	check(Pack.decode(_body([sprite], 2)).is_empty(), "no effect before v3")
	check(not Pack.decode(_body([sprite], 3)).is_empty(), "v3 effect accepted")
	for bad in [{}, {"palette": effect.palette}, {"palette": [], "impact": effect.impact},
			{"palette": effect.palette, "impact": [_frame(32)]}, {"palette": effect.palette, "impact": [_frame(32), _frame(16)]},
			{"palette": effect.palette, "shot": [_frame(40)]}, {"palette": effect.palette, "impact": [_frame(16, "0"), _frame(16, "0")]},
			{"palette": effect.palette, "impact": [_frame(16, "3"), _frame(16)]}, {"palette": effect.palette, "sparks": effect.impact}]:
		check(Pack.decode(_body([{"kind": "enemy", "target": "surtling", "effect": bad}], 3)).is_empty(), "bad effect rejected")
	check(Pack.decode(_body([{"kind": "weapon", "target": "sword", "effect": effect}], 3)).is_empty(), "enemies only")
	Pack.receive({"active": {"id": "fx", "pack": _body([sprite], 3)}})
	Pack.commit()
	eq(Pack.effect("surtling", "impact").size(), 2, "impact frames")
	eq(Pack.effect("surtling", "shot")[0].get_size(), Vector2(16, 16), "shot keeps its canvas")
	check(Pack.effect("craggy", "impact").is_empty(), "only that enemy")
	var fx := FightFx.new()
	var w := FightFx.weapon("surtling")
	fx.burst(w, 0.0, Vector2(100, 100), false)
	check(fx.bursts.back().has("frames"), "the family's impact wins over the shipped strip")
	fx.burst(FightFx.weapon("craggy"), 0.0, Vector2(100, 100), false)
	check(fx.bursts.back().has("strip"), "others keep the shipped strip")
	Pack.clear()
	check(Pack.effect("surtling", "impact").is_empty(), "restored")
	return true

