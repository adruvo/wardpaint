class_name WallBlocks
extends RefCounted
## Splits a wall with openings into a few solid rectangles for collision: columns between
## opening edges, and the parts of each column above and below the openings in it.


static func solid(length: float, height: float, openings: Array) -> Array[Rect2]:
	var cuts: Array[float] = [0.0, length]
	for item: Variant in openings:
		var opening: Rect2 = item
		cuts.append(clampf(opening.position.x, 0.0, length))
		cuts.append(clampf(opening.end.x, 0.0, length))
	cuts.sort()
	var result: Array[Rect2] = []
	for index: int in cuts.size() - 1:
		var start: float = cuts[index]
		var end: float = cuts[index + 1]
		if end - start < 0.01:
			continue
		var middle: float = (start + end) * 0.5
		var spans: Array[Vector2] = [Vector2(0.0, height)]
		for item: Variant in openings:
			var opening: Rect2 = item
			if middle > opening.position.x and middle < opening.end.x:
				spans = _remove(spans, opening.position.y, opening.end.y)
		for span: Vector2 in spans:
			if span.y - span.x > 0.01:
				result.append(Rect2(start, span.x, end - start, span.y - span.x))
	return result


static func _remove(spans: Array[Vector2], start: float, end: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for span: Vector2 in spans:
		if end <= span.x or start >= span.y:
			result.append(span)
			continue
		if start > span.x:
			result.append(Vector2(span.x, start))
		if end < span.y:
			result.append(Vector2(end, span.y))
	return result
