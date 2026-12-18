## One short-lived effect per fight. Draw from elapsed time so the effect
## neither advances the gameplay RNG nor leaves particles behind on retry.
extends RefCounted

const COLORS := {
	"lava_caves": Color("ff8031"),
	"crystal_mines": Color("bc91ff"),
	"bog": Color("75eecc"),
	"mushroom_forest": Color("ff9bad"),
	"space": Color("87cdff"),
}
## Older art used until a world's own particle is in art/fx/combat/
## (paths, not preloads: a missing file must never stop a fight loading).
const PLACEHOLDERS := {
	"crystal_mines": "res://art/crystal/crystal-24.png",
	"mushroom_forest": "res://art/mushroom/half/cap-rose.png",
}
const HOLD := 0.065

var world := ""
var sprite: Texture2D
var streak := 0
var center := Vector2.ZERO
var start := -10.0
var bash := false
var finish := false


func setup(world_id: String) -> void:
	world = world_id
	var path := "res://art/fx/combat/%s.png" % world
	sprite = load(path) if ResourceLoader.exists(path) else null
	if sprite == null or sprite.get_size() != Vector2(24, 24):
		var old: String = PLACEHOLDERS.get(world, "")
		sprite = load(old) if old != "" and ResourceLoader.exists(old) else null


func answer(right: bool) -> void:
	streak = mini(streak + 1, 5) if right else 0


func burst(now: float, at: Vector2, attacking: bool, final := false) -> void:
	start = now
	center = at
	bash = attacking
	finish = final


## Move only the room and actors, leaving hearts, dice and controls steady.
func shake(now: float) -> Vector2:
	var p := (now - start) / 0.18
	if p >= 1.0 or not bash:
		return Vector2.ZERO
	var distance := (4.0 if finish else 2.0) * (1.0 - p)
	return (Vector2(sin(p * TAU * 3.0), sin(p * TAU * 2.0)) * distance).round()


## A hit rocks the active foe back. On defeat, bounce once before sinking.
func recoil(now: float) -> Vector2:
	if not bash:
		return Vector2.ZERO
	var p := clampf((now - start - HOLD) / (1.14 if finish else 0.44), 0.0, 1.0)
	if finish:
		return Vector2(38.0 * sin(p * TAU), -112.0 * absf(sin(p * TAU)) * (1.0 - p)).round()
	return Vector2(26.0, -14.0) * sin(p * PI)


func draw(ci: CanvasItem, now: float) -> void:
	var p := (now - start) / (1.18 if finish else 0.48)
	if p >= 1.0:
		return
	var color: Color = COLORS.get(world, Color.GOLD)
	var power := 1.7 if finish else 0.7 + 0.1 * streak
	var radius := (1.0 - pow(1.0 - p, 3.0)) * 92.0 * power
	var opacity := 1.0 - smoothstep(0.48, 1.0, p)
	# Bright rim on contact, dispersing quickly into world-specific sparks.
	if p < 0.4:
		ci.draw_arc(center, 8.0 + radius, 0, TAU, 24, Color(color, 1.0 - p / 0.4), 4)
	var count := 6 + 3 * streak + (10 if finish else 0)
	for i in count:
		var dir := Vector2.from_angle(TAU * i / count)
		var d := dir * radius * (0.58 + 0.14 * (i % 4))
		var tint := Color(color.lerp(Color.WHITE, (i % 3) * 0.35), opacity)
		match world:
			"lava_caves":
				d.y -= radius * (1.3 - p)
			"crystal_mines":
				tint = Color.from_hsv(float(i) / count, 0.48, 1.0, opacity)
			"bog":
				d.y = -absf(d.y) - radius * (0.75 - p)
			"mushroom_forest":
				d.y = -absf(d.y) * absf(sin(p * TAU)) * 1.3
			"space":
				d = d.rotated(p * 0.5)
		var pos := (center + d).round()
		if sprite != null and i % 4 == 0:
			ci.draw_texture(sprite, (pos - sprite.get_size() / 2.0).round(), tint)
		elif world == "space" or (streak == 5 and i % 3 == 0):
			ci.draw_rect(Rect2(pos - Vector2(7, 2), Vector2(14, 4)), tint)
			ci.draw_rect(Rect2(pos - Vector2(2, 7), Vector2(4, 14)), tint)
		else:
			ci.draw_line(pos - d * 0.18, pos, tint, 4)
