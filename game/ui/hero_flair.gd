## A profile's boss trophies follow whichever hero is equipped. No new save keys.
## Draw before the sprite, using the same coordinate system as its feet.
extends RefCounted

const Look := preload("res://game/ui/look.gd")
const MILESTONES := [1, 5, 15, 30]
const GOLD := Color("#ffcf54")
const MINT := Color("#63f6d5")


static func rank_for(marks: Dictionary) -> int:
	var trophies := 0
	for ids in marks.values():
		trophies += ids.size()
	var earned := 0
	for threshold in MILESTONES:
		if trophies >= threshold:
			earned += 1
	return earned


static func draw(ci: CanvasItem, feet: Vector2, size: Vector2, t: float) -> void:
	var rank := rank_for(Look.hero_marks)
	if rank == 0:
		return
	var center := feet - Vector2(0, size.y * 0.48)
	var radius := maxf(size.x, size.y) * 0.55
	# One cup lights a spark, five add a tail of sparks, fifteen add a
	# gold halo. All thirty light a second, counter-rotating ring.
	if rank >= 3:
		ci.draw_circle(center, radius, Color(GOLD, 0.12))
		ci.draw_arc(center, radius, 0.0, TAU, 48, Color(GOLD, 0.68), 2.0)
	for ring in (2 if rank == 4 else 1):
		var color := MINT if ring == 1 else GOLD
		for k in (7 if rank >= 2 else 1):
			var angle := (t * 1.9 - k * 0.16) * (-1 if ring else 1)
			var p := center + Vector2.from_angle(angle) * (radius + ring * 7.0)
			var width := 8 - k
			ci.draw_rect(Rect2((p - Vector2.ONE * width * 0.5).round(), Vector2.ONE * width), color)
			if k == 0:
				ci.draw_rect(Rect2(p.round() - Vector2(2, 6), Vector2(4, 12)), Color.WHITE)
				ci.draw_rect(Rect2(p.round() - Vector2(6, 2), Vector2(12, 4)), Color.WHITE)
