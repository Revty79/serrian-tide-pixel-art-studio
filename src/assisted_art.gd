extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Convert = preload("res://src/picture_conversion.gd")
const FIT := ["Keep proportions and add clear space", "Fill the space and crop the edges", "Stretch to the drawing size"]
const MODES := ["Describe what I want to create", "Turn a picture into pixel art", "Improve existing artwork", "Change part of a picture", "Create variations", "Use reference artwork"]


static func open_picture(path: String) -> Dictionary:
	var read := Artwork.read_local(path, Artwork.MAX_PNG_BYTES)
	if read.has("error"):
		return {"error": "The picture could not be read. Choose a PNG or JPEG on this computer."}
	var bytes: PackedByteArray = read.bytes
	var image: Image = Artwork.decode_png(bytes)
	if image == null:
		var size := jpeg_size(bytes)
		if Artwork.valid_size(size) and Artwork.memory_available(Artwork.pixel_bytes(size) * 3):
			var jpeg := Image.new()
			if jpeg.load_jpg_from_buffer(bytes) == OK and jpeg.get_size() == size:
				jpeg.convert(Image.FORMAT_RGBA8)
				image = jpeg
	if image == null:
		return {"error": "Choose a readable PNG or JPEG up to 4,096 pixels wide and tall. For a large picture, try closing other apps first."}
	return {"image": image}


static func jpeg_size(bytes: PackedByteArray) -> Vector2i:
	if bytes.size() < 4 or bytes[0] != 0xff or bytes[1] != 0xd8:
		return Vector2i.ZERO
	var offset := 2
	while offset + 3 < bytes.size():
		if bytes[offset] != 0xff:
			return Vector2i.ZERO
		while offset < bytes.size() and bytes[offset] == 0xff:
			offset += 1
		if offset + 2 >= bytes.size() or bytes[offset] in [0xda, 0xd9]:
			return Vector2i.ZERO
		var marker := bytes[offset]
		var length := bytes[offset + 1] * 256 + bytes[offset + 2]
		if length < 2 or offset + 1 + length > bytes.size():
			return Vector2i.ZERO
		if marker in [0xc0, 0xc1, 0xc2, 0xc3, 0xc5, 0xc6, 0xc7, 0xc9, 0xca, 0xcb, 0xcd, 0xce, 0xcf] and length >= 8:
			return Vector2i(bytes[offset + 6] * 256 + bytes[offset + 7], bytes[offset + 4] * 256 + bytes[offset + 5])
		offset += length + 1
	return Vector2i.ZERO


static func fit_picture(image: Image, target: Vector2i, mode: int) -> Image:
	if not Artwork.valid_size(target) or not Artwork.memory_available(Artwork.pixel_bytes(target) * 3 + Artwork.pixel_bytes(image.get_size())):
		return null
	if image.get_size() == target:
		return image.duplicate()
	if mode == 2:
		var stretched: Image = image.duplicate()
		stretched.resize(target.x, target.y, Image.INTERPOLATE_NEAREST)
		return stretched
	var ratio := Vector2(target) / Vector2(image.get_size())
	var factor := maxf(ratio.x, ratio.y) if mode == 1 else minf(ratio.x, ratio.y)
	var extent := Vector2i((Vector2(image.get_size()) * factor).round()).max(Vector2i.ONE)
	var result := Artwork.blank(target)
	if mode == 1 and extent != target:
		# Crop the source first to avoid allocating strips beyond the drawing limit.
		var crop := Vector2i((Vector2(target) / factor).round()).clamp(Vector2i.ONE, image.get_size())
		var center := (image.get_size() - crop) / 2
		var clipped := image.get_region(Rect2i(center, crop))
		clipped.resize(target.x, target.y, Image.INTERPOLATE_NEAREST)
		return clipped
	var resized: Image = image.duplicate()
	resized.resize(extent.x, extent.y, Image.INTERPOLATE_NEAREST)
	result.blit_rect(resized, Rect2i(Vector2i.ZERO, extent), (target - extent) / 2)
	return result


static func local_pixels(image: Image, target: Vector2i, detail: int, colors: int, fit: int) -> Image:
	if not Artwork.valid_size(target) or detail < 1 or detail > Artwork.MAX_SIDE:
		return null
	var ratio := minf(1.0, float(detail) / maxi(target.x, target.y))
	var extent := Vector2i((Vector2(target) * ratio).round()).max(Vector2i.ONE)
	return Convert.convert(image, {"detail": extent, "size": target, "colors": colors, "fit": fit, "method": 1}).get("picture")


static func mask_for(size: Vector2i, area: Rect2i) -> Image:
	var mask := Artwork.blank(size)
	mask.fill(Color.WHITE)
	mask.fill_rect(area, Artwork.CLEAR)
	return mask


static func selection_patch(candidate: Image, source_size: Vector2i, area: Rect2i) -> Image:
	if not Rect2i(Vector2i.ZERO, source_size).encloses(area) or not area.has_area():
		return null
	var aligned := fit_picture(candidate, source_size, 2)
	return aligned.get_region(area) if aligned else null


static func protected_preview(original: Image, candidate: Image, area: Rect2i) -> Image:
	var patch := selection_patch(candidate, original.get_size(), area)
	if patch == null or not Artwork.memory_available(Artwork.pixel_bytes(original.get_size())):
		return null
	var result: Image = original.duplicate()
	result.blit_rect(patch, Rect2i(Vector2i.ZERO, patch.get_size()), area.position)
	return result
