extends Node

var variants_cache = {}

var catalog = [
	# 1-cell: 1 piece
	[Vector2i(0, 0)],

	# 2-cell: 1 piece
	[Vector2i(0, 0), Vector2i(1, 0)],

	# 3-cell: 2 pieces
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)],

	# 4-cell: 5 pieces
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)],

	# 5-cell: 12 pieces
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(1, 3)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(1, 2)],
	[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
]

func get_glyph(index: int) -> Array:
	if index < 0 or index >= catalog.size():
		return []
	var original = catalog[index]
	var copy = []
	for cell in original:
		copy.append(Vector2i(cell.x, cell.y))
	return copy

func get_variants(index: int) -> Array:
	if index < 0 or index >= catalog.size():
		return []
	if variants_cache.has(index):
		return variants_cache[index]
	var variants = []
	var seen = {}
	var rotated = get_glyph(index)
	for _rotation in range(4):
		for flip_index in range(2):
			var cells = flip(rotated) if flip_index == 1 else rotated
			var normalized = _normalize(cells)
			var signature = _signature(normalized)
			if not seen.has(signature):
				seen[signature] = true
				variants.append(normalized)
		rotated = rotate(rotated)
	variants_cache[index] = variants
	return variants

func rotate(glyph: Array) -> Array:
	var rotated = []
	for cell in glyph:
		rotated.append(Vector2i(-cell.y, cell.x))
	return rotated

func flip(glyph: Array) -> Array:
	var flipped = []
	for cell in glyph:
		flipped.append(Vector2i(-cell.x, cell.y))
	return flipped

func _normalize(glyph: Array) -> Array:
	if glyph.is_empty():
		return []
	var min_x = glyph[0].x
	var min_y = glyph[0].y
	for cell in glyph:
		min_x = min(min_x, cell.x)
		min_y = min(min_y, cell.y)
	var normalized = []
	for cell in glyph:
		normalized.append(Vector2i(cell.x - min_x, cell.y - min_y))
	normalized.sort_custom(func(a, b):
		if a.y == b.y:
			return a.x < b.x
		return a.y < b.y
	)
	return normalized

func _signature(glyph: Array) -> String:
	var parts = []
	for cell in glyph:
		parts.append(str(cell.x) + ":" + str(cell.y))
	return "|".join(parts)
