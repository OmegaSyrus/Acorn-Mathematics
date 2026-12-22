## Rare crossing recolour. The same encounter looks the same after a resume,
## without consuming a random roll or changing the monster ID or rewards.
extends RefCounted

static var _cache := {}


static func appears(run_seed: int, attempt: int, space: int) -> bool:
	return hash([run_seed, attempt, space]) % 32 == 0


static func portrait(src: Texture2D) -> Texture2D:
	if _cache.has(src):
		return _cache[src]
	var img := src.get_image()
	if img == null:
		return src
	img = img.duplicate()
	if img.is_compressed() and img.decompress() != OK:
		return src
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var pixel := img.get_pixel(x, y)
			if pixel.a > 0:
				var luma := pixel.get_luminance()
				var hue := lerpf(0.065, 0.145, luma)
				img.set_pixel(x, y, Color.from_hsv(hue, 1.0 - luma * luma, minf(1.0, luma * 1.5), pixel.a))
	var gold := ImageTexture.create_from_image(img)
	# Never retain a profile's downloaded image in the global resource cache.
	if not src.resource_path.is_empty():
		_cache[src] = gold
	return gold
