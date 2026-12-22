## Shared shop and battle art. Weapons rotate around their grips.
extends RefCounted

const ContentPack := preload("res://game/content_pack.gd")

const SHIELD := preload("res://art/weapons/shield.png")
const ACORN_SHIELD := preload("res://art/weapons/acorn_shield.png")
## PixelLab art, 1:1 like the heroes (docs/character-art.md). Each held
## weapon is drawn upright in its png; GRIPS is the art pixel the hand holds
## and POSES the angle it rests at and swings to (radians, clockwise, so a
## positive angle tips the top toward the monster on the right).
const TEX := {
	"sword": preload("res://art/weapons/sword.png"),
	"bow": preload("res://art/weapons/bow.png"),
	"warhammer": preload("res://art/weapons/warhammer.png"),
	"frost_wand": preload("res://art/weapons/frost_wand.png"),
	"magic_staff": preload("res://art/weapons/magic_staff.png"),
	"boomerang": preload("res://art/weapons/boomerang.png"),
}
const ARROW_TEX := preload("res://art/weapons/arrow.png")
const GRIPS := {
	"sword": Vector2(14, 47), "bow": Vector2(18, 32), "warhammer": Vector2(21, 44),
	"frost_wand": Vector2(15, 48), "magic_staff": Vector2(15, 62), "boomerang": Vector2(8, 31),
}
## [rest angle, swung angle, lift at the swing in units (forward, up)]
const POSES := {
	# held ready, tip up and forward; slashes down across the monster
	"sword": [0.38, 2.0, Vector2(10, -6)],
	# heavy: rests nearly upright, slams forward and down
	"warhammer": [0.18, 1.85, Vector2(8, -4)],
	# points forward and up, flicks toward the monster to cast
	"frost_wand": [0.55, 1.25, Vector2(8, -6)],
	# the staff stands upright in the hand, ready, and lifts to cast
	"magic_staff": [0.05, 0.32, Vector2(4, -12)],
	# the bow stays upright; drawing pulls the string back
	"bow": [0.0, 0.0, Vector2(8, 0)],
	# held by one wing, cocked back to throw
	"boomerang": [-0.45, -1.3, Vector2(-4, -8)],
}
## The bow string's ends on bow.png (its string is drawn in code so it can pull).
const BOW_TIPS := [Vector2(3, 10), Vector2(3, 55)]
const BOW_STRING := Color("e8dcc0")
const STAFF_GEM := Vector2(15, 9)
const WAND_GEM := Vector2(15, 10)


static func texture(id: String) -> Texture2D:
	if TEX.has(id):
		return TEX[id]
	return ACORN_SHIELD if id == "acorn_shield" else SHIELD


## Shop and tab icons: the art fitted to `height`.
static func icon(ci: CanvasItem, id: String, center: Vector2, height: float, tint: Color) -> void:
	var custom := ContentPack.weapon(id)
	if custom != null:
		var dims := custom.get_size() * (height / maxf(custom.get_width(), custom.get_height()))
		ci.draw_texture_rect(custom, Rect2((center - dims / 2).round(), dims), false, tint)
		return
	var tex := texture(id)
	var size := (tex.get_size() * height / tex.get_height()).round()
	ci.draw_texture_rect(tex, Rect2((center - size / 2).round(), size), false, tint)


## The weapon in the hero's grip hand. `raised` 0..1 is the swing (the fight
## screen's shield_up), `time` drives the idle sway and glints, `loaded`
## draws the bow pulled with an arrow on the string.
static func held(ci: CanvasItem, id: String, grip: Vector2, raised: float, tint: Color, loaded: bool,
		time := 0.0) -> void:
	if not TEX.has(id):
		return
	var custom := ContentPack.weapon(id)
	if custom != null:
		_held_custom(ci, id, custom, grip, raised, tint)
		return
	var pose: Array = POSES[id]
	var e := ease(clampf(raised, 0.0, 1.0), 0.6)
	var angle: float = lerpf(pose[0], pose[1], e)
	var at: Vector2 = grip + (pose[2] as Vector2) * e
	match id:
		"magic_staff":
			# a slow breath of the staff while it waits
			at.y += roundf(sin(time * 1.7) * 1.0) * (1.0 - e)
		"warhammer":
			# a heavy wind-up: tips back first, then comes down
			angle -= sin(e * PI) * 0.55
		"sword":
			angle -= sin(e * PI) * 0.35
	var tex: Texture2D = TEX[id]
	var g: Vector2 = GRIPS[id]
	ci.draw_set_transform(at.round(), angle, Vector2.ONE)
	ci.draw_texture(tex, -g, tint)
	if id == "bow":
		var pull := 10.0 if loaded else 0.0
		var nock := Vector2(BOW_TIPS[0].x - pull, g.y) - g
		var a: Vector2 = BOW_TIPS[0] - g
		var b: Vector2 = BOW_TIPS[1] - g
		ci.draw_line(a, nock, BOW_STRING * tint, 1.0)
		ci.draw_line(nock, b, BOW_STRING * tint, 1.0)
		if loaded:
			# the arrow lies across the bow, nocked on the string, point forward
			ci.draw_set_transform((at + nock + Vector2(ARROW_TEX.get_height() / 2.0 - 3.0, 0)).round(), -PI / 2, Vector2.ONE)
			ci.draw_texture(ARROW_TEX, -ARROW_TEX.get_size() / 2, tint)
	elif id == "magic_staff" or id == "frost_wand":
		var gem: Vector2 = (STAFF_GEM if id == "magic_staff" else WAND_GEM) - g
		var col := Color("d58cff") if id == "magic_staff" else Color("7fe9ff")
		var pulse := 0.5 + 0.5 * sin(time * 3.0)
		ci.draw_circle(gem, 9.0 + 3.0 * pulse + 6.0 * e, Color(col, (0.16 + 0.1 * pulse + 0.3 * e) * tint.a))
		# a twinkle that walks around the tip
		var tw := gem + Vector2.from_angle(time * 2.3) * 11.0
		ci.draw_rect(Rect2(tw.round() - Vector2.ONE, Vector2(2, 2)), Color(1, 1, 1, (0.4 + 0.6 * pulse) * tint.a))
	ci.draw_set_transform(Vector2.ZERO)


## A family's own weapon art has no known grip: it is held near the bottom of
## its handle, or by the middle for the bow and boomerang.
static func _held_custom(ci: CanvasItem, id: String, tex: Texture2D, grip: Vector2, raised: float, tint: Color) -> void:
	var dims := tex.get_size() * (56.0 / maxf(tex.get_width(), tex.get_height()))
	var middle := id in ["bow", "boomerang"]
	var anchor := dims / 2 if middle else Vector2(minf(dims.x / 2, 8), dims.y * 0.88)
	ci.draw_set_transform(grip.round(), 0.0 if middle else raised)
	ci.draw_texture_rect(tex, Rect2(-anchor, dims), false, tint)
	ci.draw_set_transform(Vector2.ZERO)


static func projectile(ci: CanvasItem, id: String, at: Vector2, angle: float) -> void:
	if id == "boomerang" and ContentPack.weapon(id) != null:
		var tex := ContentPack.weapon(id)
		var dims := tex.get_size() * (52.0 / maxf(tex.get_width(), tex.get_height()))
		ci.draw_set_transform(at.round(), angle)
		ci.draw_texture_rect(tex, Rect2(-dims / 2, dims), false)
		ci.draw_set_transform(Vector2.ZERO)
		return
	if id == "bow":
		ci.draw_set_transform(at.round(), -PI / 2, Vector2.ONE)
		ci.draw_texture(ARROW_TEX, -ARROW_TEX.get_size() / 2)
	elif id == "boomerang":
		var tex: Texture2D = TEX["boomerang"]
		ci.draw_set_transform(at.round(), angle, Vector2.ONE)
		ci.draw_texture(tex, -tex.get_size() / 2)
	else:
		ci.draw_set_transform(at.round(), angle, Vector2.ONE)
		var col := Color("68edff") if id == "frost_wand" else Color("db85ff")
		ci.draw_circle(Vector2.ZERO, 12, Color(col, 0.25))
		ci.draw_circle(Vector2.ZERO, 8, Color(col, 0.5))
		ci.draw_circle(Vector2.ZERO, 5, col)
		ci.draw_circle(Vector2.ZERO, 3, Color.WHITE)
	ci.draw_set_transform(Vector2.ZERO)


## Fill each socket with a growing light. On discharge the three lights
## fan out, sweep up to the healed heart and fade into sparks.
static func lights(ci: CanvasItem, center: Vector2, count: int, amount: float, col: Color,
		release: float, heart: Vector2, time: float) -> void:
	for i in count:
		var offset := i - (count - 1) / 2.0
		var pos := (center + Vector2(offset * 27, 0)).round()
		ci.draw_circle(pos, 12, Color("160e23"))
		ci.draw_circle(pos, 10, Color("ac8c67"))
		ci.draw_circle(pos, 8, Color("392a43"))
		var fill := clampf(amount - i, 0.0, 1.0)
		if fill <= 0:
			continue
		var p := maxf(0.0, release)
		pos = pos.lerp(heart, p * p) + Vector2(offset * 42, -42) * sin(p * PI)
		var radius := (8.0 + sin(time * 5 + i) * 0.8) * fill * (1.0 - p)
		ci.draw_circle(pos, radius * 1.9, Color(col, 0.26))
		ci.draw_circle(pos, radius, col)
		ci.draw_circle(pos - Vector2.ONE * radius * 0.25, radius * 0.5, Color.WHITE)
		if p > 0:
			for j in 5:
				var d := Vector2.from_angle(TAU * j / 5 + p * 3) * (7 + 20 * p)
				ci.draw_rect(Rect2(pos + d, Vector2.ONE * 4), Color(col, 1.0 - p))
