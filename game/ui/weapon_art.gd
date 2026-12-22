## Shared shop and battle art. Weapons rotate around their grips.
extends RefCounted

const SHIELD := preload("res://art/ui/shield.png")
const ContentPack := preload("res://game/content_pack.gd")
const PALETTE := {
	"x": Color("20192d"), "w": Color("f5ffff"), "s": Color("aedaf0"),
	"b": Color("5482aa"), "g": Color("ffc64b"), "d": Color("b76527"),
	"t": Color("39f0ce"), "r": Color("8c4533"), "h": Color("ffe997"),
	"f": Color("50dcff"), "i": Color("297bda"), "p": Color("bd65f9"),
	"v": Color("7433a3"), "l": Color("ffbafb"), "a": Color("ff6943"),
}
const BLADE := [
	"......x......",
	".....xwx.....",
	"....xwwsx....",
	"...xwwssbx...",
	"...xwwssbx...",
	"...xwsbsbx...",
	"...xwsbsbx...",
	"...xwsbsbx...",
	"...xwsbsbx...",
	"...xwsbsbx...",
	"...xwsbsbx...",
	"...xwsbsbx...",
	"...xwsbsbx...",
	"...xwsbsbx...",
	"...xwsbsbx...",
	"xx.xssbsbx.xx",
	"xgxxxssxxxggx",
	"xhghgxxxghggx",
	".xdgxtttxgdx.",
	"..xxxdtdxxx..",
	"....xxxxx....",
	"....xrdrx....",
	"....xdrdx....",
	"....xrdrx....",
	"....xdrdx....",
	"....xxxxx....",
	"....xhggx....",
	"....xgddx....",
	".....xxx.....",
]
const ACORN := [
	"......xx...",
	".....xrx...",
	"..xxxxxxx..",
	".xdrdrdrdx.",
	"xdrdrdrdrdx",
	"xxxxxxxxxxx",
	".xhgggggdx.",
	".xhgggggdx.",
	".xgggggddx.",
	"..xgggddx..",
	"...xxdxx...",
	".....x.....",
]


const BOW := [
	"..xxx..........",
	"..xggxx........",
	"..xsxdgxx......",
	"..xs.xdhgx.....",
	"..xs..xdhgx....",
	"..xs...xdgx....",
	"..xs....xdgx...",
	"..xs....xdhx...",
	"..xs....xrgx...",
	"..xs.....xrx...",
	"..xs.....xrx...",
	"..xs.....xrx...",
	"..xs....xrgx...",
	"..xs....xdhx...",
	"..xs....xdgx...",
	"..xs...xdgx....",
	"..xs..xdhgx....",
	"..xs.xdhgx.....",
	"..xsxdgxx......",
	"..xggxx........",
	"..xxx..........",
]
const ARROW := [
	"xx..............xx...",
	"xax.............xwx..",
	".xgxxxxxxxxxxxxxxwsx.",
	"..xghhgggggggggggssbx",
	".xdxxxxxxxxxxxxxxsbx.",
	"xax.............xbx..",
	"xx..............xx...",
]
const HAMMER := [
	"......xxxxxxx......",
	".xxxxxgggggggxxxxx.",
	"xwsxssxhhhdgxssxwsx",
	"xwsxbbxgggggxbbxwsx",
	"xssxssxgxaxgxssxssx",
	"xssxssgxahaxgssxssx",
	"xsbxbbxgxaxgxbbxsbx",
	"xbbxbbxdgggdxbbxbbx",
	".xxxxxdddddddxxxxx.",
	"......xxxxxxx......",
	".......xgrrx.......",
	".......xdrrx.......",
	".......xgggx.......",
	".......xrrdx.......",
	".......xrdrx.......",
	".......xdrrx.......",
	".......xrrdx.......",
	".......xrdrx.......",
	".......xdrrx.......",
	".......xrrdx.......",
	".......xgggx.......",
	".......xdddx.......",
	"........xxx........",
]
const WAND := [
	".......x.......",
	"......xwx......",
	".....xwwfx.....",
	"..xx.xwffx.xx..",
	"..xfxxwfixxfx..",
	"...xfwwffifx...",
	".xxxwffwffixxx.",
	"xwwffwwwwfffiix",
	".xxxwffwffixxx.",
	"...xfwwffifx...",
	"..xfxxwfixxfx..",
	"..xx.xffix.xx..",
	".....xggdx.....",
	".....xhhgx.....",
	"......xfx......",
	"......xix......",
	"......xfx......",
	"......xix......",
	"......xfx......",
	"......xix......",
	"......xfx......",
	"......xix......",
	".....xggdx.....",
	"......xxx......",
]
const STAFF := [
	"......xxx......",
	".....xwlpx.....",
	"....xwlppvx....",
	".xx.xlpppvx.xx.",
	"xgx.xppppvx.xgx",
	"xghx.xppvx.xhgx",
	".xdgx.xxx.xgdx.",
	"..xdgxxxxxgdx..",
	"...xdghhhgdx...",
	"....xxgggxx....",
	".....xdtdx.....",
	".....xgggx.....",
	".....xdrx......",
	".....xdrx......",
	".....xdrx......",
	".....xdrx......",
	".....xggx......",
	".....xvrx......",
	".....xpvx......",
	".....xvrx......",
	".....xpvx......",
	".....xggx......",
	".....xdrx......",
	".....xdrx......",
	".....xdrx......",
	".....xdrx......",
	".....xggx......",
	"......xx.......",
]
const BOOMERANG := [
	"..xxxx...........",
	".xhhggx..........",
	".xgggddx.........",
	"..xaaarrx........",
	"..xraaaarx.......",
	"...xrgghgx.......",
	"....xrghhgx......",
	".....xrraarx.....",
	"......xrraarx....",
	".......xrraarx...",
	"........xrgghgx..",
	"........xrdghgx..",
	".......xrraarx...",
	"......xrraarx....",
	".....xrraarx.....",
	"....xrghhgx......",
	"...xrgghgx.......",
	"..xraaaarx.......",
	"..xaaarrx........",
	".xgggddx.........",
	".xhhggx..........",
	"..xxxx...........",
]
const SPRITES := {
	"sword": BLADE, "warhammer": HAMMER, "bow": BOW,
	"magic_staff": STAFF, "frost_wand": WAND, "boomerang": BOOMERANG,
}


static func icon(ci: CanvasItem, id: String, center: Vector2, height: float, tint: Color) -> void:
	var custom := ContentPack.weapon(id)
	if custom != null:
		var dims := custom.get_size() * (height / maxf(custom.get_width(), custom.get_height()))
		ci.draw_texture_rect(custom, Rect2((center - dims / 2).round(), dims), false, tint)
		return
	if SPRITES.has(id):
		var rows: Array = SPRITES[id]
		var angle := PI / 4.0 if id != "boomerang" else 0.0
		if id == "bow":
			angle = -PI / 4.0
		var px := height / rows.size()
		ci.draw_set_transform(center.round(), angle, Vector2.ONE * px)
		_pixels(ci, rows, -Vector2(rows[0].length(), rows.size()) / 2, tint)
		if id == "bow":
			_pixels(ci, ARROW, Vector2(-10, -3.5), tint)
		ci.draw_set_transform(Vector2.ZERO)
		return
	var size := (SHIELD.get_size() * height / SHIELD.get_height()).round()
	ci.draw_texture_rect(SHIELD, Rect2((center - size / 2).round(), size), false, tint)
	if id != "acorn_shield":
		return
	ci.draw_set_transform(center.round(), 0.0, Vector2.ONE * height / 36.0)
	_pixels(ci, ACORN, Vector2(-5.5, -8), tint)
	ci.draw_set_transform(Vector2.ZERO)


static func held(ci: CanvasItem, id: String, grip: Vector2, raised: float, tint: Color, loaded: bool) -> void:
	var custom := ContentPack.weapon(id)
	if custom != null:
		var dims := custom.get_size() * (56.0 / maxf(custom.get_width(), custom.get_height()))
		var anchor := dims / 2 if id in ["bow", "boomerang"] else Vector2(minf(dims.x / 2, 8), dims.y * 0.88)
		ci.draw_set_transform(grip.round(), raised if id not in ["bow", "boomerang"] else 0.0)
		ci.draw_texture_rect(custom, Rect2(-anchor, dims), false, tint)
		ci.draw_set_transform(Vector2.ZERO)
		return
	var rows: Array = SPRITES[id]
	var angle := lerpf(0.46, 1.5, raised)
	var offset := Vector2(-rows[0].length() * 0.5, -rows.size() * 0.77)
	if id == "bow" or id == "boomerang":
		offset = Vector2(-10.5, -rows.size() * 0.5)
		angle = 0.0
	ci.draw_set_transform(grip.round(), angle, Vector2.ONE * 2.5)
	_pixels(ci, rows, offset, tint)
	if id == "bow" and loaded:
		_pixels(ci, ARROW, Vector2(-10, -3.5), tint)
	ci.draw_set_transform(Vector2.ZERO)


static func projectile(ci: CanvasItem, id: String, at: Vector2, angle: float) -> void:
	if id == "boomerang" and ContentPack.weapon(id) != null:
		ci.draw_set_transform(at.round(), angle)
		icon(ci, id, Vector2.ZERO, 52.0, Color.WHITE)
		ci.draw_set_transform(Vector2.ZERO)
		return
	ci.draw_set_transform(at.round(), angle, Vector2.ONE * 2.5)
	if id == "bow":
		_pixels(ci, ARROW, Vector2(-10, -3.5), Color.WHITE)
	elif id == "boomerang":
		_pixels(ci, BOOMERANG, Vector2(-8, -11), Color.WHITE)
	else:
		var col := Color("68edff") if id == "frost_wand" else Color("db85ff")
		ci.draw_circle(Vector2.ZERO, 8, Color(col, 0.35))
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


static func _pixels(ci: CanvasItem, rows: Array, origin: Vector2, tint: Color) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				ci.draw_rect(Rect2(origin + Vector2(x, y), Vector2.ONE), PALETTE[row[x]] * tint)
