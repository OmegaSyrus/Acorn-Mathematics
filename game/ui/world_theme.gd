## How each world looks (Terrence 2026-11-08: Crystal Mines and the Bog are
## playable with their own art). An area file names its world; the crossing,
## the fights and the boss look that world up here. Art from PixelLab, picked
## by Terrence (art/crystal/README.md, art/bog/README.md). Every character is
## drawn 1 art pixel = 1 unit (Look.CHAR_PX); backdrops are 480x270 at 2x.
extends RefCounted

const ContentPack := preload("res://game/content_pack.gd")

const DEFAULT := "lava_caves"

## Monster art by monster id, for the crossing, fights and duels.
const MONSTER_ART := {
	"blorp": "res://art/lava/blorp-idle.png",
	"craggy": "res://art/lava/craggy.png",
	"surtling": "res://art/lava/surtling.png",
	"mimic": "res://art/lava/mimic.png",
	"lava_miniboss": "res://art/lava/surtling-chief.png",
	"knocker": "res://art/crystal/knocker.png",
	"gem_dwarf": "res://art/crystal/gem-dwarf.png",
	"svartalf": "res://art/crystal/svartalf.png",
	"crystal_miniboss": "res://art/crystal/lantern-lord.png",
	"wispling": "res://art/bog/wispling.png",
	"nixie": "res://art/bog/nixie.png",
	"draugr": "res://art/bog/draugr.png",
	"tiddy_mun": "res://art/bog/tiddy-mun.png",
	"bog_miniboss": "res://art/bog/wisp-pair.png",
	"pixie": "res://art/mushroom/pixie.png",
	"hobgoblin": "res://art/mushroom/hobgoblin.png",
	"boggart": "res://art/mushroom/boggart.png",
	"mushroom_miniboss": "res://art/mushroom/hedley-kow.png",
	"star_squirrel": "res://art/space/star-squirrel.png",
	"moon_hobgoblin": "res://art/space/moon-hobgoblin.png",
	"fenrir_pup": "res://art/space/fenrir-pup.png",
	"space_miniboss": "res://art/space/ratatoskr.png",
}

## Per world:
##   backdrop:   a seamless 480x270 tile path, drawn at 2x (art grid plan 2026-11-24);
##               "strip" still draws the old mirrored lava strip
##   stones:     sprites cycled along the crossing
##   stone_top:  true = the sprite's top row is where the hero stands (the
##               stalagmites rise out of the pit); false = the sprite's
##               waterline row `waterline` sits on the water line (rocks, tussocks)
##   sink_depth: how far a wrong stone drops (a stalagmite collapses all the way)
##   ceiling:    sprites hung from the top of the screen, each `ceiling_step` wide
##   glow:       the lava shimmer over the bottom of the screen
##   ledge_tint: the start and far-shore ledges (basalt tile) tinted to fit
##   monsters:   ids that belong to this world (picks the fight room)
##   boss:       the boss's fighter id (its duel ends the crossing, 2026-12-08)
##   boss_body:  the boss standing whole in its treasure room for its duel, 1:1
##               (Terrence 2026-12-21: no floating heads)
##   boss_head:  the old head picture, only the Book's face window crops it
##   sky:        (Space) the colour above the backdrop at half size, in place
##               of the cave roof, with twinkling stars drawn over it
##   stars:      twinkling stars over the whole crossing
##   stone_word: what the hero hops on, in the talk box ("Which rock is
##               safe?") and Ellwynn's stand-in voice (Terrence 2026-12-13)
##   panel_rim:  the rim of the see-through dice and talk boxes on the crossing
const THEMES := {
	"lava_caves": {
		"stone_word": "rock", "panel_rim": Color(0.95, 0.55, 0.2),
		"backdrop": "res://art/lava/strip.png",
		"stones": ["res://art/lava/rock-1.png", "res://art/lava/rock-2.png", "res://art/lava/rock-3.png"],
		"stone_top": false, "waterline": 64.0, "sink_depth": 46.0,
		"ceiling": [], "ceiling_step": 0.0,
		"glow": true, "ledge_tint": Color(1, 1, 1),
		"boss": "skeleton_dragon", "monsters": ["blorp", "craggy", "surtling", "mimic", "lava_miniboss"],
		"fight_bg": "res://art/lava/fight-bg.png",
		"boss_body": "res://art/boss/skeleton-dragon-body.png", "boss_head": "res://art/boss/skeleton-dragon.png",
		"treasure": "res://art/boss/treasure-cave.png", "boss_label": "Dragon",
	},
	"crystal_mines": {
		"stone_word": "stalagmite", "panel_rim": Color(0.7, 0.62, 1.0),
		"backdrop": "res://art/crystal/cave-bg.png",
		"stones": ["res://art/crystal/stalagmite-1.png", "res://art/crystal/stalagmite-wide.png", "res://art/crystal/stalagmite-0.png"],
		"stone_top": true, "waterline": 0.0, "sink_depth": 150.0,
		"ceiling": ["res://art/crystal/ceiling-0.png", "res://art/crystal/ceiling-1.png",
				"res://art/crystal/ceiling-2.png", "res://art/crystal/ceiling-3.png"],
		"ceiling_step": 240.0,
		"glow": false, "ledge_tint": Color(0.62, 0.72, 0.95),
		"boss": "knocker_king", "monsters": ["knocker", "gem_dwarf", "svartalf", "crystal_miniboss"],
		"fight_bg": "res://art/crystal/fight-bg.png",
		"boss_body": "res://art/crystal/knocker-king-body.png", "boss_head": "res://art/crystal/knocker-king.png",
		"treasure": "res://art/crystal/treasure-room.png", "boss_label": "Knocker King",
	},
	"bog": {
		"stone_word": "tussock", "panel_rim": Color(0.62, 0.8, 0.42),
		"backdrop": "res://art/bog/bog-bg.png",
		"stones": ["res://art/bog/tussock-0.png", "res://art/bog/log-0.png", "res://art/bog/peat-1.png",
				"res://art/bog/tussock-1.png", "res://art/bog/log-1.png", "res://art/bog/peat-0.png"],
		"stone_top": false, "waterline": 58.0, "sink_depth": 46.0,
		"ceiling": [], "ceiling_step": 0.0,
		"glow": false, "ledge_tint": Color(0.6, 0.62, 0.45),
		"boss": "jenny_greenteeth", "monsters": ["wispling", "nixie", "draugr", "tiddy_mun", "bog_miniboss"],
		"fight_bg": "res://art/bog/fight-bg.png",
		"boss_body": "res://art/bog/jenny-greenteeth-body.png", "boss_head": "res://art/bog/jenny-greenteeth.png",
		"treasure": "res://art/bog/treasure-room.png", "boss_label": "Jenny",
		"bubble": Color(0.65, 0.8, 0.5),
	},
	# Mushroom Forest (2026-11-12): giant mushroom caps seen side-on, the
	# stems running off the bottom; a wrong cap drops into the leaf litter.
	"mushroom_forest": {
		"stone_word": "mushroom", "panel_rim": Color(0.95, 0.72, 0.5),
		"backdrop": "res://art/mushroom/forest-bg.png",
		"stones": ["res://art/mushroom/cap-rose.png", "res://art/mushroom/cap-brown.png", "res://art/mushroom/cap-red.png"],
		"stone_top": true, "waterline": 0.0, "sink_depth": 150.0,
		"ceiling": [], "ceiling_step": 0.0,
		"glow": false, "ledge_tint": Color(0.55, 0.7, 0.4),
		"boss": "green_man", "monsters": ["pixie", "hobgoblin", "boggart", "mushroom_miniboss"],
		"fight_bg": "res://art/mushroom/fight-bg.png",
		"boss_body": "res://art/mushroom/green-man-body.png", "boss_head": "res://art/mushroom/green-man.png",
		"treasure": "res://art/mushroom/treasure-room.png", "boss_label": "Green Man",
		"bubble": Color(0.95, 0.9, 0.7),
	},
	# Space (2026-11-12): star stones float over the clouds; a wrong one falls
	# away into the dark with the hero on it (like a stalagmite, no water)
	"space": {
		"stone_word": "star", "panel_rim": Color(1.0, 0.86, 0.4),
		"backdrop": "res://art/space/space-bg.png",
		"stones": ["res://art/space/stone-0.png", "res://art/space/stone-1.png", "res://art/space/stone-2.png"],
		"stone_top": true, "waterline": 0.0, "sink_depth": 170.0,
		"ceiling": [], "ceiling_step": 0.0,
		"glow": false, "ledge_tint": Color(0.5, 0.45, 0.95),
		"sky": Color(0.027, 0.024, 0.1), "stars": true,
		"boss": "fenrir", "monsters": ["star_squirrel", "moon_hobgoblin", "fenrir_pup", "space_miniboss"],
		"fight_bg": "res://art/space/fight-bg.png",
		"boss_body": "res://art/space/fenrir-body.png", "boss_head": "res://art/space/fenrir.png",
		"treasure": "res://art/space/treasure-room.png", "boss_label": "Fenrir",
	},
}


## What the hero hops on in this world, for "Which ___ is safe?".
static func stone_word(world_id: String) -> String:
	return str(get_theme(world_id).get("stone_word", "stone"))


static func get_theme(world_id: String) -> Dictionary:
	return THEMES.get(world_id, THEMES[DEFAULT])


## The world a monster belongs to (its fight room), Lava Caves if unknown.
static func world_of_monster(monster_id: String) -> String:
	for w in THEMES:
		if THEMES[w]["monsters"].has(monster_id) or THEMES[w].get("boss", "") == monster_id:
			return w
	return DEFAULT


## Most fighter art faces right and is mirrored on screen so it faces the
## hero on its left. These were drawn already facing left, so they are drawn
## as they are (Terrence 2026-12-13: whoever you fight always faces you).
## Checked by eye against every crossing, fight, miniboss and boss sprite;
## the boss heads are drawn unmirrored and all face left already.
const FACES_LEFT := ["gem_dwarf", "wispling", "nixie", "hobgoblin", "wisp_queen", "star_squirrel", "moon_hobgoblin", "pixie",
		"mushroom_miniboss"]


## -1.0 when the fighter's art must be mirrored to face left (toward the
## hero), 1.0 when it already does. Multiply a draw rect's width by it.
static func face_left_sign(monster_id: String) -> float:
	return 1.0 if FACES_LEFT.has(monster_id) else -1.0


static func monster_texture(monster_id: String) -> Texture2D:
	var original: Texture2D = load(MONSTER_ART.get(monster_id, MONSTER_ART["blorp"]))
	return ContentPack.fitted("enemy", monster_id, original)
