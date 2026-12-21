## The answer choices' backgrounds for each shop weapon (2026-12-21,
## Terrence: "each weapon needs the combat choices to have a pixellated
## background, like instead of the default shield with a number on it").
## PixelLab art 1:1 in art/ui/answers/, plus the weapon's state drawn over it:
##   Acorn Shield  two leaves light after a block, one goes out per bash
##   Sword         a diagonal slash sweeps across the picked answer
##   Bow           drawn: the rings tighten and an arrow hangs over each target
##   Warhammer     glowing orange cracks when the double hit is ready
##   Frost Wand    frost creeps round the edge as the foe freezes
##   Magic Staff   runes light with the staff's charges
##   Boomerang     the blades turn, and turn back during the bonus roll
## The basic shield keeps the studded shield (art/ui/shield.png).
extends RefCounted

const DIR := "res://art/ui/answers/"
const TEX := {
	"acorn_shield": preload(DIR + "acorn_shield.png"),
	"sword": preload(DIR + "sword.png"),
	"bow": preload(DIR + "bow.png"),
	"warhammer": preload(DIR + "warhammer.png"),
	"frost_wand": preload(DIR + "frost_wand.png"),
	"magic_staff": preload(DIR + "magic_staff.png"),
	"boomerang": preload(DIR + "boomerang.png"),
}
const LEAVES := [preload(DIR + "acorn_shield_leaf_r.png"), preload(DIR + "acorn_shield_leaf_l.png")]
const CRACKS := preload(DIR + "warhammer_cracks.png")
const FROST := [preload(DIR + "frost_wand_frost_1.png"), preload(DIR + "frost_wand_frost_2.png")]
const RUNES := [preload(DIR + "magic_staff_rune_0.png"), preload(DIR + "magic_staff_rune_1.png"),
	preload(DIR + "magic_staff_rune_2.png")]
const ARROW := preload(DIR + "arrow_small.png")
## Where the number sits, from the art's centre (the acorn crest takes the top).
const NUMBER_OFFSET := {"acorn_shield": Vector2(0, 8)}
const SLASH_TIME := 0.32


static func has(weapon: String) -> bool:
	return TEX.has(weapon)


static func number_center(weapon: String, center: Vector2) -> Vector2:
	return center + NUMBER_OFFSET.get(weapon, Vector2.ZERO)


## Light numerals with a dark outline on the dark purple crystal.
static func light_numbers(weapon: String) -> bool:
	return weapon == "magic_staff"


## st: time, lit (leaves or runes, a float so they fade), frost (0..2),
## ready (hammer), drawn (bow), reverse (boomerang bonus), slash (seconds
## since this answer was picked with the sword, or -1).
static func draw(ci: CanvasItem, weapon: String, center: Vector2, tint: Color, st: Dictionary) -> void:
	var tex: Texture2D = TEX[weapon]
	var t: float = st.get("time", 0.0)
	var pos := (center - tex.get_size() / 2.0).round()
	if weapon == "boomerang":
		# the blades turn slowly; the bonus roll sends them back the other way
		var spin := -1.6 * t if st.get("reverse", false) else 0.5 * t
		ci.draw_set_transform(center.round(), spin, Vector2.ONE)
		ci.draw_texture(tex, (-tex.get_size() / 2.0).round(), tint)
		ci.draw_set_transform(Vector2.ZERO)
		return
	ci.draw_texture(tex, pos, tint)
	var pulse := 0.8 + 0.2 * sin(t * 4.0)
	match weapon:
		"acorn_shield":
			var lit: float = st.get("lit", 0.0)
			for k in 2:
				var a := clampf(lit - k, 0.0, 1.0)
				if a > 0.0:
					ci.draw_texture(LEAVES[k], pos, Color(1, 1, 1, a * pulse * tint.a))
		"magic_staff":
			var lit: float = st.get("lit", 0.0)
			for k in 3:
				var a := clampf(lit - k, 0.0, 1.0)
				if a > 0.0:
					ci.draw_texture(RUNES[k], pos, Color(1, 1, 1, a * pulse * tint.a))
		"warhammer":
			if st.get("ready", false):
				ci.draw_texture(CRACKS, pos, Color(1, 1, 1, (0.65 + 0.35 * sin(t * 6.0)) * tint.a))
		"frost_wand":
			var f: float = st.get("frost", 0.0)
			for k in 2:
				var a := clampf(f - k, 0.0, 1.0)
				if a > 0.0:
					ci.draw_texture(FROST[k], pos, Color(1, 1, 1, a * tint.a))
		"bow":
			# a plain white bullseye under the number so it reads over the rings
			ci.draw_circle(center.round(), 27.0, Color(0.96, 0.93, 0.86, tint.a))
			ci.draw_arc(center.round(), 27.0, 0, TAU, 40, Color(0.55, 0.1, 0.08, tint.a), 2.0)
			if st.get("drawn", false):
				# a red ring closing in on the bullseye, over and over
				var p := fmod(t * 0.9, 1.0)
				var r := lerpf(46.0, 10.0, p)
				ci.draw_arc(center.round(), r, 0, TAU, 40, Color(1, 0.95, 0.85, (1.0 - p) * tint.a), 3.0)
				var bob := roundf(sin(t * 4.0) * 3.0)
				var ap := Vector2(center.x - ARROW.get_width() / 2.0, pos.y - ARROW.get_height() - 2 + bob)
				ci.draw_texture(ARROW, ap.round(), tint)
		"sword":
			var s: float = st.get("slash", -1.0)
			if s >= 0.0 and s <= SLASH_TIME + 0.25:
				_slash(ci, center, clampf(s / SLASH_TIME, 0.0, 1.0), clampf(1.0 - (s - SLASH_TIME) / 0.25, 0.0, 1.0))


## A bright cut from top right to bottom left: the head runs ahead and the
## trail thins behind it.
static func _slash(ci: CanvasItem, center: Vector2, p: float, fade: float) -> void:
	var a := center + Vector2(54, -54)
	var b := center + Vector2(-54, 54)
	var head := a.lerp(b, p)
	var tail := a.lerp(b, maxf(0.0, p - 0.7))
	var n := 8
	for i in n:
		var q0 := float(i) / n
		var q1 := float(i + 1) / n
		var w := lerpf(2.0, 9.0, q1)
		ci.draw_line(tail.lerp(head, q0), tail.lerp(head, q1), Color(0.75, 0.9, 1.0, 0.5 * fade), w + 6.0)
		ci.draw_line(tail.lerp(head, q0), tail.lerp(head, q1), Color(1, 1, 1, fade), w)
