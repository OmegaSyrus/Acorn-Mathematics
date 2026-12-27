## Private Arithmetic content. Decode a complete bounded proposal in memory.
## A valid replacement goes live at a scene boundary. Revocation invalidates
## both generations immediately, including any playing effects.
extends RefCounted

const SLOTS := {
	"enemy": ["blorp", "surtling", "craggy", "knocker", "svartalf", "gem_dwarf", "wispling", "nixie", "draugr",
			"pixie", "hobgoblin", "boggart", "star_squirrel", "moon_hobgoblin", "fenrir_pup"],
	"character": ["robodragon", "bolt_red", "bolt_green", "fox", "bunny", "hedgehog", "turtle", "lion", "eagle", "phoenix",
			"gryphon", "elf_mage", "templar", "slime_knight"],
	"weapon": ["basic_shield", "acorn_shield", "sword", "bow", "warhammer", "frost_wand", "magic_staff", "boomerang"],
}
const CUES := ["appear", "attack", "hit", "defeat"]
const HEX := "0123456789abcdef"
static var updates := Resource.new()
static var _active := {}
static var _pending := {}
static var _player: AudioStreamPlayer


static func clear() -> void:
	_pending = {}
	if not _active.is_empty():
		_active = {}
		_stop()
		updates.emit_changed()


static func commit() -> void:
	if not _pending.is_empty():
		_stop()
		_active = _pending
		_pending = {}
		updates.emit_changed()


static func receive(response: Dictionary) -> void:
	var entry = response.get("active")
	if response.size() != 1 or not entry is Dictionary or entry.size() != 2 or not entry.has("pack") \
			or not entry.get("id") is String or not _matches(entry.id, "^[a-zA-Z0-9_-]{1,128}\\z"):
		clear()
		return
	if entry.id == _pending.get("id"):
		return
	if entry.id == _active.get("id"):
		_pending = {}
		return
	var slots := decode(entry.pack)
	if slots.is_empty():
		clear()
	else:
		_pending = {"id": entry.id, "slots": slots}


static func _matches(value: Variant, pattern: String) -> bool:
	return value is String and RegEx.create_from_string(pattern).search(value) != null


static func decode(pack: Variant) -> Dictionary:
	if not pack is Dictionary or pack.size() != 4 or not pack.get("v") is int or pack.v not in [1, 2, 3] \
			or pack.get("game") != "acorn-math" or not _matches(pack.get("name"), "^[A-Za-z0-9][A-Za-z0-9 '._-]{0,39}\\z") \
			or not pack.get("sprites") is Array or pack.sprites.is_empty() or pack.sprites.size() > 8:
		return {}
	var slots := {}
	var audio_bytes := 0
	for s in pack.sprites:
		if not s is Dictionary or not s.get("kind") is String or not SLOTS.has(s.kind) \
				or not s.get("target") is String or not SLOTS[s.kind].has(s.target):
			return {}
		var key: String = s.kind + "/" + s.target
		if slots.has(key):
			return {}
		var slot := {}
		var count := 2
		if s.has("rows") or s.has("palette"):
			var image := _image(s.get("palette"), s.get("rows"))
			if image == null:
				return {}
			slot["image"] = image
			count += 2
		if pack.v >= 2 and s.kind == "enemy":
			if s.has("display_name"):
				if not _matches(s.display_name, "^[\\p{L}\\p{N}][\\p{L}\\p{M}\\p{N} '’!-]{0,23}\\z") or s.display_name.ends_with(" "):
					return {}
				slot["name"] = s.display_name
				count += 1
			if s.has("sounds"):
				if not s.sounds is Dictionary or s.sounds.is_empty() or s.sounds.size() > CUES.size():
					return {}
				var sounds := {}
				for cue in s.sounds:
					var text = s.sounds[cue]
					if cue not in CUES or not text is String or text.length() < 2136 or text.length() > 85336 \
							or not _matches(text, "^[A-Za-z0-9+/]+={0,2}\\z"):
						return {}
					var bytes := Marshalls.base64_to_raw(text)
					audio_bytes += bytes.size()
					if bytes.size() < 1600 or bytes.size() > 64000 or bytes.size() % 2 != 0 \
							or audio_bytes > 256000 or Marshalls.raw_to_base64(bytes) != text:
						return {}
					for i in range(0, bytes.size(), 2):
						bytes.encode_s16(i, bytes.decode_s16(i) >> 2)
					var wav := AudioStreamWAV.new()
					wav.format = AudioStreamWAV.FORMAT_16_BITS
					wav.mix_rate = 16000
					wav.stereo = false
					wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
					wav.data = bytes
					sounds[cue] = wav
				slot["sounds"] = sounds
				count += 1
		if pack.v == 3 and s.kind == "enemy" and s.has("effect"):
			var effect := _effect(s.effect)
			if effect.is_empty():
				return {}
			slot["effect"] = effect
			count += 1
		if count != s.size() or slot.is_empty():
			return {}
		slots[key] = slot
	return slots


static func _image(palette: Variant, rows: Variant) -> Image:
	if not palette is Array or palette.is_empty() or palette.size() > 15 or not rows is Array \
			or rows.size() < 8 or rows.size() > 64:
		return null
	var colors := [Color.TRANSPARENT]
	for value in palette:
		if not _matches(value, "^#[0-9a-fA-F]{6}\\z"):
			return null
		colors.append(Color(value))
	var n: int = rows.size()
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		if not rows[y] is String or rows[y].length() != n:
			return null
		for x in n:
			var i := HEX.find(rows[y][x])
			if i < 0 or i >= colors.size():
				return null
			image.set_pixel(x, y, colors[i])
	var bounds := image.get_used_rect()
	return image.get_region(bounds) if bounds.has_area() else null


## v3: an enemy's own attack effect, {"palette", "shot"?, "impact"?}. "shot"
## is 1-4 square frames of 8-32 pixels drawn facing right (the shot flies
## left, mirrored, like the shipped ones) and is used only by an enemy that
## throws its attack; "impact" is 2-8 square frames of 16-64 pixels played
## at 12 fps where the blow lands. Frames keep their full canvas (centred).
const EFFECT_PARTS := {"shot": [1, 4, 8, 32], "impact": [2, 8, 16, 64]}


static func _effect(effect: Variant) -> Dictionary:
	if not effect is Dictionary or not effect.has("palette") or effect.size() < 2:
		return {}
	var palette = effect.palette
	if not palette is Array or palette.is_empty() or palette.size() > 15:
		return {}
	var colors := [Color.TRANSPARENT]
	for value in palette:
		if not _matches(value, "^#[0-9a-fA-F]{6}\\z"):
			return {}
		colors.append(Color(value))
	var out := {}
	for part in effect:
		if part == "palette":
			continue
		if not EFFECT_PARTS.has(part) or not effect[part] is Array:
			return {}
		var lim: Array = EFFECT_PARTS[part]
		var frames: Array = effect[part]
		if frames.size() < lim[0] or frames.size() > lim[1]:
			return {}
		var textures := []
		var size := -1
		var seen := false
		for rows in frames:
			if not rows is Array or rows.size() < lim[2] or rows.size() > lim[3] or (size >= 0 and rows.size() != size):
				return {}
			size = rows.size()
			var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
			for y in size:
				if not rows[y] is String or rows[y].length() != size:
					return {}
				for x in size:
					var i := HEX.find(rows[y][x])
					if i < 0 or i >= colors.size():
						return {}
					if i > 0:
						seen = true
						image.set_pixel(x, y, colors[i])
			textures.append(ImageTexture.create_from_image(image))
		if not seen:
			return {}
		out[part] = textures
	return out


## A family pack's frames for an enemy's attack ("shot" or "impact"), or [].
static func effect(id: String, part: String) -> Array:
	return _slot("enemy/" + id).get("effect", {}).get(part, [])


static func _slot(key: String) -> Dictionary:
	return _active.get("slots", {}).get(key, {})


static func enemy_name(id: String, original: String) -> String:
	return _slot("enemy/" + id).get("name", original)


static func sound(id: String, cue: String) -> AudioStreamWAV:
	return _slot("enemy/" + id).get("sounds", {}).get(cue)


static func _stop() -> void:
	if is_instance_valid(_player):
		_player.stop()
		_player.stream = null
		_player.queue_free()
	_player = null


static func play(screen: Node, id: String, cue: String) -> bool:
	return play_clip(screen, id, cue) != null


## Fight introductions use the player to time Ellwynn's first line.
static func play_clip(screen: Node, id: String, cue: String) -> AudioStreamPlayer:
	var clip := sound(id, cue)
	if clip == null:
		return null
	if not is_instance_valid(_player) or _player.get_parent() != screen:
		_stop()
		_player = AudioStreamPlayer.new()
		screen.add_child(_player)
	_player.stream = clip
	_player.play()
	return _player


## Preserve the built-in texture dimensions, feet, facing and collision geometry.
## One resized copy per slot and source. The game supplies every source texture.
static func fitted(kind: String, id: String, original: Texture2D) -> Texture2D:
	var slot := _slot(kind + "/" + id)
	if original == null or not slot.has("image"):
		return original
	if slot.has(original):
		return slot[original]
	var src := original.get_image()
	if not src or (src.is_compressed() and src.decompress() != OK):
		return original
	var bounds := src.get_used_rect()
	if not bounds.has_area():
		return original
	var image: Image = slot.image.duplicate()
	var ratio := minf(float(bounds.size.x) / image.get_width(), float(bounds.size.y) / image.get_height())
	var size := Vector2i((Vector2(image.get_size()) * ratio).round()).maxi(1)
	image.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
	var result := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	var offset := bounds.position + Vector2i((bounds.size.x - size.x) / 2, bounds.size.y - size.y)
	result.blit_rect(image, Rect2i(Vector2i.ZERO, size), offset)
	slot[original] = ImageTexture.create_from_image(result)
	return slot[original]


## Approved art stands in for this slot, so clips drawn from the shipped art
## (hero swings, enemy attacks) must not play over it.
static func has_image(kind: String, id: String) -> bool:
	return _slot(kind + "/" + id).has("image")


static func weapon(id: String) -> Texture2D:
	var slot := _slot("weapon/" + id)
	if not slot.has("image"):
		return null
	if not slot.has("texture"):
		slot["texture"] = ImageTexture.create_from_image(slot.image)
	return slot.texture
