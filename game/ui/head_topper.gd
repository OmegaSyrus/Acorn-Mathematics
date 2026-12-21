## The Level topper (2026-12-21, Terrence: "effects that are granted on a
## level completion, like something that floats above the character's head,
## each of the 6 levels should grant something"): a small thing that bobs
## over the hero's head on every screen that draws the hero.
##
## PLACEHOLDER LOOK. Each topper is a little pixel grid drawn in code, on a
## whole-unit grid, until the real effects are made. To swap one for art,
## give its store item an "art" path and draw that here instead; the
## rules (logic/core/store.gd) and the save ("topper") don't change.
extends RefCounted

const Look := preload("res://game/ui/look.gd")

## How many frame units one grid cell is in play (the hero is 1:1, so a
## 9-wide topper is 27 units, about a third of Bolt's width).
const PX := 3.0
## Gap between the top of the hero's sprite and the topper's bottom, and
## how far it bobs.
const LIFT := 10.0
const BOB := 3.0

const COLORS := {
	"k": Color("#2a1a12"),  # dark outline
	"c": Color("#6b4423"), "C": Color("#9a6a3a"),  # acorn cap
	"a": Color("#b86f2c"), "A": Color("#e0a050"),  # acorn nut
	"g": Color("#2f7d3a"), "G": Color("#6cc24a"),  # leaf
	"y": Color("#d89a1c"), "Y": Color("#ffe066"),  # gold / star
	"r": Color("#c2321b"), "O": Color("#ff8a1f"),  # flame
	"p": Color("#5b2fa0"), "P": Color("#a66bff"),  # crystal
	"W": Color("#ffffff"),
	"R": Color("#e23a52"),  # crown jewel
}

const GRIDS := {
	"topper_acorn": [
		"....k....",
		"..kckck..",
		".kcCCCck.",
		".kccccck.",
		"..kaAak..",
		"..kaAak..",
		"...kak...",
		"....k....",
	],
	"topper_leaf": [
		"......kk.",
		"....kkGGk",
		"...kGGGgk",
		"..kGGGgk.",
		".kGGgkk..",
		".kggk....",
		"k.kk.....",
	],
	"topper_star": [
		"....k....",
		"...kYk...",
		"kkkkYkkkk",
		"kYYYYYYYk",
		".kyYYYyk.",
		"..kYyYk..",
		".kyk.kyk.",
		".kk...kk.",
	],
	"topper_flame": [
		"....k....",
		"...krk...",
		"...krOk..",
		"..krOOrk.",
		"..rOYOrk.",
		".krOYYOrk",
		".krOYYOrk",
		"..krOOrk.",
		"...kkkk..",
	],
	"topper_crystal": [
		"....k....",
		"...kPk...",
		"..kPWPk..",
		"..kPPpk..",
		"..kPPpk..",
		"..kPPpk..",
		"...kpk...",
		"....k....",
	],
	"topper_crown": [
		"k...k...k",
		"kYk.kYk.k",
		"kYYkYkYYk",
		"kYYYRYYYk",
		"kyyyyyyyk",
		"kkkkkkkkk",
	],
}


## The grid of a topper id ([] for none or an unknown id).
static func grid(id: String) -> Array:
	return GRIDS.get(id, [])


## The topper's size in units at a cell size.
static func size_of(id: String, px := PX) -> Vector2:
	var g := grid(id)
	if g.is_empty():
		return Vector2.ZERO
	return Vector2(String(g[0]).length(), g.size()) * px


## Draws a topper with its bottom middle at `bottom` (no bob), each grid
## cell px units, in whole units so it stays on the pixel grid.
static func draw_at(ci: CanvasItem, id: String, bottom: Vector2, px := PX, tint := Color.WHITE) -> void:
	var g := grid(id)
	if g.is_empty():
		return
	var s := size_of(id, px)
	var top_left := (bottom - Vector2(s.x / 2.0, s.y)).round()
	for row in g.size():
		var line: String = g[row]
		for col in line.length():
			var ch := line[col]
			if not COLORS.has(ch):
				continue
			ci.draw_rect(Rect2(top_left + Vector2(col, row) * px, Vector2(px, px)), COLORS[ch] * tint)


## The equipped topper (Look.topper_id) bobbing over a hero whose sprite
## top is at `head_top` (its middle). t is the screen's clock. A little
## twinkle shows it is magic; the real effect comes later.
static func draw(ci: CanvasItem, head_top: Vector2, t: float, id := "", alpha := 1.0) -> void:
	if id == "":
		id = Look.topper_id
	if grid(id).is_empty() or alpha <= 0.01:
		return
	var bottom := head_top - Vector2(0, LIFT + roundf(BOB * (0.5 + 0.5 * sin(t * 2.6))))
	var tint := Color(1, 1, 1, alpha)
	draw_at(ci, id, bottom, PX, tint)
	# a twinkle that walks round the topper
	var s := size_of(id)
	var ph := fmod(t * 0.9, 1.0)
	var at := (bottom + Vector2((ph - 0.5) * s.x * 1.3, -s.y * (0.3 + 0.6 * absf(sin(ph * PI))))).round()
	var a := alpha * sin(ph * PI)
	ci.draw_rect(Rect2(at - Vector2(1, 4), Vector2(2, 8)), Color(1, 1, 1, a))
	ci.draw_rect(Rect2(at - Vector2(4, 1), Vector2(8, 2)), Color(1, 1, 1, a))
