## A fighter's reaction clips (2026-12-21, Terrence: "animate the enemies on
## hits and getting hit. Add low health phase with similar animations").
##
## content/fighter_anims.json lists, per fighter id, its clips ("attack",
## "hurt", "low", "gloat") as strips made by tools/art/pl_anim.py and
## tools/art/anim_strip.py from PixelLab animate-with-text frames, and the
## weapon it attacks with (see FightFx). Every frame is 1:1 art (Look.CHAR_PX,
## never scaled); "anchor" is where the still sprite's top-left sits inside
## a frame, so a frame lines up with the still art pixel for pixel.
##
## A boss is too big for the animator, so its clips are single poses
## ("frames": 1) held for "hold" seconds.
##
## One FighterAnim plays one clip at a time for one fighter. A fighter with
## no clip (or a missing file) is simply drawn still, as before.
extends RefCounted

const ContentPack := preload("res://game/content_pack.gd")

const PATH := "res://content/fighter_anims.json"
## Base frame rate; the fight's SLOW stretches it like every other move.
const FPS := 14.0

static var _data := {}
static var _available := {}

## A strip can be over 2 MiB decoded. Release this opponent's strips with
## the fight, while still reusing them for every exchange in the fight.
var _tex := {}

var id := ""
var kind := ""
var start := -100.0
var loop := false
var slow := 1.0


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_data = d
	return _data


static func entry(fighter: String) -> Dictionary:
	return data().get("fighters", {}).get(fighter, {})


## The clip, or {} when the fighter has none or its strip is missing.
static func clip(fighter: String, which: String) -> Dictionary:
	if ContentPack.has_image("enemy", fighter):
		return {}
	var c: Dictionary = entry(fighter).get(which, {})
	if c.is_empty():
		return {}
	# Shipped paths never change. Check family overrides above on every call.
	var path := str(c.get("strip", ""))
	if not _available.has(path):
		_available[path] = ResourceLoader.exists(path)
	return c if _available[path] else {}


func texture(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path)
	return _tex[path]


func _init(fighter := "", slow_by := 1.0) -> void:
	id = fighter
	slow = slow_by


func has(which: String) -> bool:
	return not clip(id, which).is_empty()


## Starts a clip; returns how long one pass takes (0 when there is none).
func play(which: String, now: float, looping := false) -> float:
	if not has(which):
		kind = ""
		return 0.0
	kind = which
	start = now
	loop = looping
	return length(which)


func stop() -> void:
	kind = ""


## Seconds for one pass of a clip.
func length(which: String) -> float:
	var c := clip(id, which)
	if c.is_empty():
		return 0.0
	if int(c.get("frames", 1)) <= 1:
		return float(c.get("hold", 0.6)) * slow
	return int(c["frames"]) / fps_of(c) * slow


## A clip's own frame rate ("fps"), else FPS: the tired and gloat loops run slower.
static func fps_of(c: Dictionary) -> float:
	return float(c.get("fps", FPS))


## Seconds from the clip's start to the frame where the blow lands (its
## "hit", else "reach", else two thirds through).
func contact_time(which: String) -> float:
	var c := clip(id, which)
	if c.is_empty():
		return 0.0
	if int(c.get("frames", 1)) <= 1:
		return 0.12 * slow
	var n := int(c["frames"])
	var f := int(c.get("hit", c.get("reach", int(n * 0.66))))
	return f / fps_of(c) * slow


## The frame on show at `now`, or -1 when the clip has ended (draw still).
func frame(now: float) -> int:
	if kind == "":
		return -1
	var c := clip(id, kind)
	if c.is_empty():
		return -1
	var n := int(c.get("frames", 1))
	var el := now - start
	if n <= 1:
		return 0 if (loop or el < length(kind)) else -1
	var f := int(floor(el * fps_of(c) / slow))
	if loop:
		return f % n
	return f if f < n else -1


func playing(now: float) -> bool:
	return frame(now) >= 0


## Two casting poses change direction within the strip. Keep the green
## slash and lantern beam aimed left, including the contact frame.
func mirror_frame(f: int, mirror_idle: bool) -> bool:
	if kind == "attack":
		if id == "wispling" and f >= 4 and f <= 7:
			return false
		if id == "crystal_miniboss" and f >= 3 and f <= 5:
			return true
	return mirror_idle


## Draws the frame on show over the still sprite's rect (top-left `tl`,
## art size `art`), mirrored when the art is drawn flipped to face the
## hero. Returns false (drawing nothing) when no clip is playing.
func draw(ci: CanvasItem, now: float, tl: Vector2, art: Vector2, mirror: bool, tint: Color) -> bool:
	var f := frame(now)
	if f < 0:
		return false
	var c := clip(id, kind)
	var tex := texture(str(c["strip"]))
	if tex == null:
		return false
	var fw := float(c["size"][0])
	var fh := float(c["size"][1])
	var ax := float(c["anchor"][0])
	var ay := float(c["anchor"][1])
	mirror = mirror_frame(f, mirror)
	var x := tl.x - ax
	if mirror:
		x = tl.x + art.x + ax - fw
	var dst := Rect2(Vector2(x, tl.y - ay).round(), Vector2(-fw if mirror else fw, fh))
	# Long clips wrap onto multiple rows to fit 2048-pixel texture limits.
	var columns := int(tex.get_width() / fw)
	var src := Rect2((f % columns) * fw, floorf(float(f) / columns) * fh, fw, fh)
	ci.draw_texture_rect_region(tex, dst, src, tint)
	return true
