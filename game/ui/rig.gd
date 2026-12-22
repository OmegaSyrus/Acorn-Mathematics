## Weapon slots (2026-12-21, Terrence: "prepare for weapons getting
## integrated. like the shield, it's just a kind of weapon").
##
## Every hero sprite is drawn in the same pose (docs/character-art.md): side
## view facing right, the front arm reaching forward at chest height with an
## empty hand. content/rigs.json says where that hand is on each sprite
## ("grip", art pixels from the sprite's top-left). content/weapons.json says,
## for each weapon, which art pixel the hand holds ("grip") and whether it is
## drawn over or behind the body ("layer"). A weapon is drawn 1:1 like every
## character (Look.CHAR_PX) and never scaled, so its grip lands on the hero's
## grip at whole units.
##
## Raising a weapon (block, bash) moves it forward and up by "raise" units;
## it never grows. A hero with no rig entry holds the weapon at DEFAULT_GRIP,
## a share of the sprite's size, so a new hero still draws something sensible
## until it is measured.
extends RefCounted

const Look := preload("res://game/ui/look.gd")
const ContentPack := preload("res://game/content_pack.gd")
const Store := preload("res://logic/core/store.gd")

const RIGS_PATH := "res://content/rigs.json"
const WEAPONS_PATH := "res://content/weapons.json"
## Where the grip hand sits when a sprite has no rig entry, as a share of the
## sprite's width and height from its top-left.
const DEFAULT_GRIP := Vector2(0.78, 0.56)
const DEFAULT_WEAPON := "shield"

## The weapon the hero holds. Only the shield exists in play for now; the shop
## can set this once weapons are sold.
static var weapon_id := DEFAULT_WEAPON

static var _rigs := {}
static var _weapons := {}
static var _tex := {}


static func _load(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


static func rigs() -> Dictionary:
	if _rigs.is_empty():
		_rigs = _load(RIGS_PATH).get("rigs", {})
	return _rigs


static func weapons() -> Dictionary:
	if _weapons.is_empty():
		_weapons = _load(WEAPONS_PATH).get("weapons", {})
	return _weapons


## The rig key for a hero id: the art file's base name, so the Bolt colours
## (one sprite, painted in code) share one rig.
static func rig_key(hero_id := "") -> String:
	if hero_id == "":
		hero_id = Look.hero_id
	var it := Store.item(Store.catalog(), hero_id)
	if it.is_empty() or it.get("kind", "") != "hero":
		it = Store.item(Store.catalog(), Look.DEFAULT_HERO)
	return str(it.get("art", "")).get_file().get_basename()


## The grip hand on the sprite, in art pixels from its top-left.
static func grip(hero_id := "", size := Vector2.ZERO) -> Vector2:
	var r: Dictionary = rigs().get(rig_key(hero_id), {})
	if r.has("grip"):
		return Vector2(r["grip"][0], r["grip"][1])
	return (size * DEFAULT_GRIP).round()


static func weapon(id := "") -> Dictionary:
	if id == "":
		id = weapon_id
	return weapons().get(id, weapons().get(DEFAULT_WEAPON, {}))


static func weapon_texture(id := "") -> Texture2D:
	var w := weapon(id)
	var p := str(w.get("art", ""))
	if p == "":
		return null
	if not _tex.has(p):
		_tex[p] = load(p)
	return _tex[p]


## Where the weapon texture's top-left goes when a hero sprite of art_size
## art pixels is drawn into sprite_rect (a squashed rect moves the hand with
## it). raise 0..1 moves the weapon out by the weapon's "raise".
static func weapon_pos(sprite_rect: Rect2, art_size: Vector2, raise := 0.0, hero_id := "", id := "") -> Vector2:
	var w := weapon(id)
	var g := grip(hero_id, art_size)
	var k := sprite_rect.size / art_size if art_size.x > 0 and art_size.y > 0 else Vector2.ONE
	var wg := Vector2(w.get("grip", [0, 0])[0], w.get("grip", [0, 0])[1])
	var up := Vector2(w.get("raise", [0, 0])[0], w.get("raise", [0, 0])[1])
	return (sprite_rect.position + g * k - wg * Look.CHAR_PX + up * raise).round()


## True when the weapon is drawn behind the hero's body.
static func behind(id := "") -> bool:
	return str(weapon(id).get("layer", "front")) == "back"


## Draws the weapon held by a hero sprite of art_size drawn into sprite_rect
## (unmirrored). tint is the hero's tint, so it blinks and fades with him.
static func draw_weapon(ci: CanvasItem, sprite_rect: Rect2, art_size: Vector2, raise := 0.0, tint := Color.WHITE, hero_id := "", id := "") -> void:
	var tex := weapon_texture(id)
	if tex == null:
		return
	tex = ContentPack.fitted("weapon", "basic_shield" if id in ["", "shield"] else id, tex)
	var at := weapon_pos(sprite_rect, art_size, raise, hero_id, id)
	ci.draw_texture_rect(tex, Rect2(at, tex.get_size() * Look.CHAR_PX), false, tint)
