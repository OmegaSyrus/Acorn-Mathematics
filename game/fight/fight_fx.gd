## Weapon impacts, projectiles, expressions and answer streaks in a fight
## (2026-12-21, Terrence's list: 1 enemy attack and damage animations,
## 3 weapon-specific impacts and projectiles, 4 enemy expressions and
## low-health animations, 5 answer streak effects).
##
## Everything is drawn from elapsed time (like ShieldImpact), so nothing
## here touches the fight's RNG and a retry leaves nothing behind.
##
## Weapons come from content/fighter_anims.json ("weapons"): a "melee"
## weapon lands where the fighter lunges; a "projectile" weapon flies from
## the fighter's hand to the hero's shield or body. Each names an impact
## style and its sounds.
##
## Impacts and cast flashes are PixelLab VFX strips (2026-12-27, Terrence:
## "effects that are missing pixellations from pixellab"): art/fx/impact/
## <weapon>.png, art/fx/cast/<weapon>.png, art/fx/hero/block.png, listed with
## their frame counts in content/fight_fx.json (tools/art/fx_strip.py). A
## weapon without a strip falls back to the impact style drawn here in code.
## A family's approved pack can give an enemy its own shot and impact frames
## (ContentPack.effect), which win over both.
extends RefCounted

const FighterAnim := preload("res://game/fight/fighter_anim.gd")
const ContentPack := preload("res://game/content_pack.gd")
const STRIPS_PATH := "res://content/fight_fx.json"
static var _strips := {}

const EMOTES := {
	"anger": "res://art/fx/emote/anger.png",
	"sweat": "res://art/fx/emote/sweat.png",
	"dizzy": "res://art/fx/emote/dizzy.png",
	"laugh": "res://art/fx/emote/laugh.png",
	"flame": "res://art/fx/emote/flame.png",
	"star": "res://art/fx/emote/bigstar.png",
	"puff": "res://art/fx/emote/puff.png",
	"heart": "res://art/fx/emote/heartcrack.png",
}
## How long a shot flies, before the fight's SLOW.
const FLIGHT := 0.34
## Streak words, short sight words a five-year-old can read.
const STREAK_WORDS := {3: "Wow!", 5: "Super!", 8: "Amazing!", 10: "WOW!"}

var slow := 1.0
var shots: Array = []
var bursts: Array = []
var pops: Array = []
## Emotes over a fighter's head: key "hero" or "foe" -> {icon, start, dur}
var emotes := {}
var _tex := {}

# --- the answer streak -------------------------------------------------------
## Right answers in a row. It carries from fight to fight in one sitting and
## is set back by a wrong answer (static: the next FightScreen picks it up).
static var streak_count := 0
var streak_start := -10.0  # when the streak last grew (for the pulse)
var streak_lost_at := -10.0
var streak_lost_from := 0


func _init(slow_by := 1.0) -> void:
	slow = slow_by


## The fighter's weapon, with "id" (the weapon) and "who" (the fighter) added
## so its strips and a family pack's frames can be found.
static func weapon(id: String) -> Dictionary:
	var w: String = str(FighterAnim.entry(id).get("weapon", ""))
	var d: Dictionary = FighterAnim.data().get("weapons", {}).get(w, {}).duplicate()
	if not d.is_empty() or ContentPack.effect(id, "impact").size() > 0:
		d["id"] = w
		d["who"] = id
	return d


static func strips() -> Dictionary:
	if _strips.is_empty():
		var f := FileAccess.open(STRIPS_PATH, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_strips = d.get("strips", {}) if d is Dictionary else {"": {}}
	return _strips


## A strip's entry ({frames, size, fps}) with its "path", or {} when missing.
static func strip(key: String) -> Dictionary:
	var e: Dictionary = strips().get(key, {})
	if e.is_empty():
		return {}
	var path := "res://art/fx/%s.png" % key
	if not ResourceLoader.exists(path):
		return {}
	var d := e.duplicate()
	d["path"] = path
	return d


static func is_projectile(id: String) -> bool:
	return str(weapon(id).get("kind", "")) == "projectile"


func tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


static func color_of(w: Dictionary, fallback := Color(1.0, 0.6, 0.25)) -> Color:
	var c := str(w.get("color", ""))
	return Color(c) if c != "" else fallback


## A shot from `from` to `to`, landing FLIGHT * slow seconds after `now`.
## blocked: it glances off the shield and spins away instead of bursting.
func shoot(w: Dictionary, now: float, from: Vector2, to: Vector2, blocked: bool) -> float:
	var dur := FLIGHT * slow * float(w.get("flight", 1.0))
	shots.append({"w": w, "start": now, "dur": dur, "from": from, "to": to, "blocked": blocked})
	# the flash where it leaves the hand
	var cast := strip("cast/" + str(w.get("id", "")))
	if not cast.is_empty():
		bursts.append({"strip": cast, "start": now, "at": from})
	return dur


## An impact burst in the weapon's style: the family pack's frames, else the
## weapon's PixelLab strip, else the style drawn in code. A block adds the
## shield's golden flash.
func burst(w: Dictionary, now: float, at: Vector2, blocked: bool) -> void:
	var b := {"style": str(w.get("impact", "smash")), "color": color_of(w), "start": now, "at": at,
			"blocked": blocked}
	var own: Array = ContentPack.effect(str(w.get("who", "")), "impact")
	if not own.is_empty():
		b["frames"] = own
	else:
		var st := strip("impact/" + str(w.get("id", "")))
		if not st.is_empty():
			b["strip"] = st
	if blocked:
		var bl := strip("hero/block")
		if not bl.is_empty():
			bursts.append({"strip": bl, "start": now, "at": at})
			b["blocked"] = false
	bursts.append(b)


## A strip at `at` (centred), started at `now`, e.g. the hero's weapon hit.
func play_strip(key: String, now: float, at: Vector2) -> bool:
	var st := strip(key)
	if st.is_empty():
		return false
	bursts.append({"strip": st, "start": now, "at": at})
	return true


## An emote over a head for `dur` seconds (0 = until replaced or cleared).
func emote(who: String, icon: String, now: float, dur := 1.2) -> void:
	if not EMOTES.has(icon):
		return
	emotes[who] = {"icon": icon, "start": now, "dur": dur * slow}


func clear_emote(who: String) -> void:
	emotes.erase(who)


func emote_of(who: String) -> String:
	return str(emotes.get(who, {}).get("icon", ""))


## A word that pops up and floats away (streak words, "Ouch!").
func pop(text: String, at: Vector2, now: float, color := Color(1.0, 0.86, 0.3), size := 44) -> void:
	pops.append({"text": text, "at": at, "start": now, "color": color, "size": size})


## A right or wrong answer moves the streak; returns the streak word to show
## ("" for none).
func answer(right: bool, now: float) -> String:
	if right:
		streak_count += 1
		streak_start = now
		return str(STREAK_WORDS.get(streak_count, "Super!" if streak_count > 10 and streak_count % 5 == 0 else ""))
	if streak_count >= 2:
		streak_lost_at = now
		streak_lost_from = streak_count
	streak_count = 0
	return ""


## 0..1: how strong the streak glow is (none below two in a row, full at five).
static func streak_power() -> float:
	return clampf((streak_count - 1) / 4.0, 0.0, 1.0)


## The sound for a streak step.
static func streak_sound() -> String:
	if streak_count >= 5:
		return "streak_max" if streak_count % 5 == 0 else "streak_3"
	return ["", "", "streak_1", "streak_2", "streak_3"][mini(streak_count, 4)]


# --- drawing -----------------------------------------------------------------

## Shots in flight and impact bursts (drawn over the fighters).
func draw(ci: CanvasItem, now: float) -> void:
	var keep: Array = []
	for s in shots:
		var p: float = (now - float(s["start"])) / float(s["dur"])
		if s["blocked"] and p > 1.0 and p < 2.0:
			_draw_glance(ci, s, p - 1.0)
			keep.append(s)
		elif p <= 1.0:
			_draw_shot(ci, s, p, now)
			keep.append(s)
	shots = keep
	keep = []
	for b in bursts:
		if b.has("frames"):
			var fr: Array = b["frames"]
			var i := int((now - float(b["start"])) * 12.0 / slow)
			if i < fr.size():
				var t: Texture2D = fr[i]
				ci.draw_texture(t, (b["at"] - t.get_size() / 2.0).round())
				keep.append(b)
			continue
		if b.has("strip"):
			if _draw_strip(ci, b, now):
				keep.append(b)
			continue
		var p: float = (now - float(b["start"])) / (0.55 * slow)
		if p < 1.0:
			_draw_burst(ci, b, p)
			keep.append(b)
	bursts = keep
	keep = []
	var font := ThemeDB.fallback_font
	for w in pops:
		var p: float = (now - float(w["start"])) / (1.3 * slow)
		if p >= 1.0:
			continue
		keep.append(w)
		var rise := 50.0 * (1.0 - pow(1.0 - p, 2.0))
		var hop := 1.0 + 0.35 * maxf(0.0, 1.0 - p * 5.0)
		var a := 1.0 - smoothstep(0.7, 1.0, p)
		var fs := int(int(w["size"]) * hop)
		var pos: Vector2 = (w["at"] as Vector2) + Vector2(-150, -rise)
		ci.draw_string_outline(font, pos.round(), str(w["text"]), HORIZONTAL_ALIGNMENT_CENTER, 300, fs, 8,
				Color(0.08, 0.03, 0.05, a))
		ci.draw_string(font, pos.round(), str(w["text"]), HORIZONTAL_ALIGNMENT_CENTER, 300, fs, Color(w["color"], a))
	pops = keep


## One frame of a strip, 1:1 and centred; false once it has played out.
func _draw_strip(ci: CanvasItem, b: Dictionary, now: float) -> bool:
	var st: Dictionary = b["strip"]
	var i := int((now - float(b["start"])) * float(st.get("fps", 12)) / slow)
	if i >= int(st.get("frames", 1)):
		return false
	return draw_frame(ci, st, i, b["at"])


## Frame i of a strip with its centre (its "center", else the middle of the
## frame) on `at`, at a whole-pixel scale.
func draw_frame(ci: CanvasItem, st: Dictionary, i: int, at: Vector2, scale := 1) -> bool:
	var t := tex(str(st.get("path", "")))
	if t == null:
		return false
	var n := int(st.get("frames", 1))
	var fw := t.get_width() / n
	var fh := t.get_height()
	var c: Array = st.get("center", [fw / 2, fh / 2])
	var pos := (at - Vector2(float(c[0]), float(c[1])) * scale).round()
	ci.draw_texture_rect_region(t, Rect2(pos, Vector2(fw, fh) * scale), Rect2(fw * (i % n), 0, fw, fh))
	return true


func _shot_tex(w: Dictionary, now: float) -> Texture2D:
	var own: Array = ContentPack.effect(str(w.get("who", "")), "shot")
	if not own.is_empty():
		return own[int(now * 12.0) % own.size()]
	var arts: Array = w.get("art", [])
	if arts.is_empty():
		return null
	return tex(str(arts[int(now * 12.0) % arts.size()]))


func _draw_shot(ci: CanvasItem, s: Dictionary, p: float, now: float) -> void:
	var w: Dictionary = s["w"]
	var from: Vector2 = s["from"]
	var to: Vector2 = s["to"]
	var pos := from.lerp(to, p)
	pos.y -= float(w.get("arc", 0.0)) * 4.0 * p * (1.0 - p)
	pos.y += sin(p * TAU * 1.5) * float(w.get("wobble", 0.0))
	var col := color_of(w)
	# a short trail of whole-pixel dots behind it
	for k in 5:
		var q := maxf(0.0, p - 0.05 * (k + 1))
		var tp := from.lerp(to, q)
		tp.y -= float(w.get("arc", 0.0)) * 4.0 * q * (1.0 - q)
		tp.y += sin(q * TAU * 1.5) * float(w.get("wobble", 0.0))
		var sz := 8 - k
		ci.draw_rect(Rect2((tp - Vector2(sz, sz) / 2.0).round(), Vector2(sz, sz)), Color(col, 0.55 - k * 0.1))
	var t := _shot_tex(w, now)
	if t == null:
		ci.draw_circle(pos.round(), 10.0, col)
		return
	var sz2 := t.get_size()
	# shots fly toward the hero on the left; the art flies right, so mirror it
	var spin := float(w.get("spin", 0.0))
	if spin != 0.0:
		# a quarter-turn steps keep the pixels on the grid
		var steps := int(p * spin * 4.0) % 4
		ci.draw_set_transform(pos.round(), steps * PI / 2.0)
		ci.draw_texture_rect(t, Rect2(-sz2 / 2.0, sz2), false)
		ci.draw_set_transform(Vector2.ZERO)
	else:
		ci.draw_texture_rect(t, Rect2((pos - sz2 / 2.0).round(), Vector2(-sz2.x, sz2.y)), false)


## Blocked: the shot bounces up and back off the shield, tumbling and fading.
func _draw_glance(ci: CanvasItem, s: Dictionary, q: float) -> void:
	var w: Dictionary = s["w"]
	var t := _shot_tex(w, 0.0)
	var to: Vector2 = s["to"]
	var pos := to + Vector2(90.0 * q, -120.0 * q + 160.0 * q * q)
	var a := 1.0 - q
	if t == null:
		ci.draw_circle(pos.round(), 8.0, Color(color_of(w), a))
		return
	var sz := t.get_size()
	ci.draw_set_transform(pos.round(), int(q * 8.0) * PI / 2.0)
	ci.draw_texture_rect(t, Rect2(-sz / 2.0, sz), false, Color(1, 1, 1, a))
	ci.draw_set_transform(Vector2.ZERO)


## The impact, by style. p 0..1 over the burst.
func _draw_burst(ci: CanvasItem, b: Dictionary, p: float) -> void:
	var at: Vector2 = b["at"]
	var col: Color = b["color"]
	var a := 1.0 - smoothstep(0.45, 1.0, p)
	var light := col.lerp(Color.WHITE, 0.55)
	var ez := 1.0 - pow(1.0 - p, 3.0)
	var blocked: bool = b["blocked"]
	# every impact gets a white contact flash first
	if p < 0.18:
		var r := 10.0 + 60.0 * p
		ci.draw_circle(at, r, Color(1, 1, 1, 0.8 * (1.0 - p / 0.18)))
	match str(b["style"]):
		"fire":
			for i in 12:
				var d := Vector2.from_angle(TAU * i / 12.0 + 0.3) * ez * (40.0 + (i % 3) * 16.0)
				d.y -= ez * 40.0
				var sz := 10 - int(p * 8.0)
				ci.draw_rect(Rect2((at + d - Vector2(sz, sz) / 2.0).round(), Vector2(sz, sz)), Color(light if i % 2 else col, a))
		"shatter":
			for i in 9:
				var d := Vector2.from_angle(TAU * i / 9.0) * ez * 70.0
				d.y += p * p * 60.0
				var tip := at + d
				ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(6, 10).rotated(i), tip + Vector2(-6, 10).rotated(i)]), Color(light if i % 2 else col, a))
		"splash":
			for i in 14:
				var ang := PI + PI * i / 13.0
				var d := Vector2.from_angle(ang) * ez * (50.0 + (i % 3) * 14.0)
				d.y += p * p * 120.0
				ci.draw_rect(Rect2((at + d - Vector2(4, 4)).round(), Vector2(8, 8)), Color(light if i % 3 == 0 else col, a))
		"puff":
			for i in 7:
				var d := Vector2.from_angle(TAU * i / 7.0) * ez * 46.0
				ci.draw_circle((at + d).round(), 16.0 * (1.0 - p * 0.6), Color(col.lerp(Color.WHITE, 0.3), a * 0.8))
		"sparkle":
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0 + p * 2.0) * ez * 64.0
				var c := (at + d).round()
				var s := 10.0 * (1.0 - p)
				ci.draw_rect(Rect2(c - Vector2(s, 2), Vector2(s * 2, 4)), Color(light, a))
				ci.draw_rect(Rect2(c - Vector2(2, s), Vector2(4, s * 2)), Color(light, a))
		"zap":
			for i in 6:
				var ang := TAU * i / 6.0 + 0.4
				var pts := PackedVector2Array()
				for k in 4:
					var r := 14.0 + k * 18.0 * ez
					pts.append((at + Vector2.from_angle(ang + (0.25 if k % 2 else -0.25)) * r).round())
				ci.draw_polyline(pts, Color(light if i % 2 else col, a), 4.0)
		"slash":
			for i in 3:
				var o := Vector2(-18 + i * 18, 0)
				var ln := 80.0 * minf(1.0, p * 3.0)
				ci.draw_line((at + o + Vector2(20, -40)).round(), (at + o + Vector2(20, -40) + Vector2(-0.45, 1).normalized() * ln).round(), Color(light, a), 6.0)
		"bite":
			var close := minf(1.0, p * 3.0)
			for side: float in [-1.0, 1.0]:
				var y := at.y + side * (40.0 - 34.0 * close)
				for k in 4:
					var x := at.x - 36.0 + k * 24.0
					ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 10, y), Vector2(x + 10, y), Vector2(x, y - side * 18.0)]), Color(1, 1, 0.92, a))
		_:  # smash: a star burst and speed lines
			for i in 10:
				var d := Vector2.from_angle(TAU * i / 10.0) * ez * 70.0
				ci.draw_line((at + d * 0.45).round(), (at + d).round(), Color(light if i % 2 else col, a), 5.0)
	if blocked:
		# the shield's ring of light
		ci.draw_arc(at, 20.0 + ez * 50.0, 0, TAU, 28, Color(1, 1, 0.85, a), 4.0)


## An emote over a head; `head` is the top-middle of the sprite.
func draw_emote(ci: CanvasItem, who: String, head: Vector2, now: float) -> void:
	if not emotes.has(who):
		return
	var e: Dictionary = emotes[who]
	var el := now - float(e["start"])
	var dur := float(e["dur"])
	if dur > 0.0 and el > dur:
		emotes.erase(who)
		return
	var t := tex(EMOTES[str(e["icon"])])
	if t == null:
		return
	# pops up from the head, then bobs; whole pixels only
	var up := minf(1.0, el / (0.18 * slow))
	var bob := roundf(sin(el * 6.0) * 2.0)
	var a := 1.0
	if dur > 0.0:
		a = 1.0 - smoothstep(dur - 0.2 * slow, dur, el)
	var sz := t.get_size()
	var pos := head + Vector2(18.0, -10.0 - 22.0 * up + bob)
	if str(e["icon"]) == "sweat":
		# a drop that slides down the side of the head and comes again
		var q := fmod(el, 1.2 * slow) / (1.2 * slow)
		pos = head + Vector2(26.0, 6.0 + q * 26.0)
		a *= 1.0 - q * 0.7
	ci.draw_texture_rect(t, Rect2((pos - sz / 2.0).round(), sz), false, Color(1, 1, 1, a))


## The streak glow under the hero, its counter and the puff when it breaks.
## feet: the hero's feet; size: the hero sprite's size.
func draw_streak_aura(ci: CanvasItem, feet: Vector2, size: Vector2, now: float) -> void:
	var pw := streak_power()
	if pw <= 0.0:
		return
	var c := feet - Vector2(0, size.y * 0.5)
	var pulse := maxf(0.0, 1.0 - (now - streak_start) / (0.5 * slow))
	var gold := Color(1.0, 0.78, 0.25)
	var col := Color(1.0, 0.55, 0.2).lerp(gold, pw)
	var r := size.y * (0.5 + 0.12 * pw) + pulse * 16.0
	ci.draw_circle(c, r, Color(col, 0.10 + 0.12 * pw))
	ci.draw_arc(c, r, 0.0, TAU, 40, Color(col, 0.35 + 0.4 * pw), 3.0)
	# rising embers, more for a longer streak
	var n := 4 + int(pw * 10.0)
	for i in n:
		var ph := fmod(now * 0.7 + i * 0.618, 1.0)
		var x := c.x + sin(i * 2.3 + now) * size.x * 0.45
		var y := feet.y - ph * size.y * 1.2
		var s := 6 if i % 3 == 0 else 4
		ci.draw_rect(Rect2(Vector2(x, y).round(), Vector2(s, s)), Color(col.lerp(Color.WHITE, 0.4 * (i % 2)), 1.0 - ph))


## The streak counter beside the hero's hearts: a flame and the number.
func draw_streak_counter(ci: CanvasItem, at: Vector2, now: float) -> void:
	var font := ThemeDB.fallback_font
	if streak_count >= 2:
		var pulse := maxf(0.0, 1.0 - (now - streak_start) / (0.4 * slow))
		var t := tex(EMOTES["flame"])
		var bob := roundf(sin(now * 5.0) * 1.5)
		if t != null:
			var k := 2 if pulse > 0.3 else 1
			var sz := t.get_size() * k
			ci.draw_texture_rect(t, Rect2((at - sz / 2.0 + Vector2(0, bob)).round(), sz), false)
		var fs := 30 + int(pulse * 10.0)
		var pos := at + Vector2(20, 11)
		ci.draw_string_outline(font, pos, str(streak_count), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0.08, 0.03, 0.03))
		ci.draw_string(font, pos, str(streak_count), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.85, 0.35))
	var lost := (now - streak_lost_at) / (0.8 * slow)
	if lost >= 0.0 and lost < 1.0:
		var t2 := tex(EMOTES["puff"])
		if t2 != null:
			var sz2 := t2.get_size()
			ci.draw_texture_rect(t2, Rect2((at - sz2 / 2.0 + Vector2(0, -lost * 24.0)).round(), sz2), false, Color(1, 1, 1, 1.0 - lost))
