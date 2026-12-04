class_name GridFOV
extends RefCounted


static func compute_fov(origin: Vector2i, radius: int, width: int, height: int, is_opaque: Callable) -> Dictionary:
	var visible := {}
	visible[origin] = true

	var r2 := radius * radius
	for y in range(maxi(0, origin.y - radius), mini(height, origin.y + radius + 1)):
		for x in range(maxi(0, origin.x - radius), mini(width, origin.x + radius + 1)):
			var dx := x - origin.x
			var dy := y - origin.y
			if dx * dx + dy * dy > r2:
				continue
			if dx == 0 and dy == 0:
				continue
			# Cast ray from origin to (x, y) using Bresenham steps
			_trace_ray(origin, Vector2i(x, y), is_opaque, visible)
	return visible


static func _trace_ray(start: Vector2i, target: Vector2i, is_opaque: Callable, visible: Dictionary) -> void:
	var x0 := start.x
	var y0 := start.y
	var x1 := target.x
	var y1 := target.y
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy

	var cx := x0
	var cy := y0
	while true:
		var pos := Vector2i(cx, cy)
		visible[pos] = true
		if cx == x1 and cy == y1:
			break
		if pos != start and is_opaque.call(pos):
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			cx += sx
		if e2 <= dx:
			err += dx
			cy += sy


static func update_fog_image(
	img: Image,
	width: int,
	height: int,
	origin: Vector2i,
	radius: int,
	visible: Dictionary,
	explored: Dictionary,
	fullbright: bool
) -> void:
	for y in range(height):
		for x in range(width):
			if fullbright:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var pos := Vector2i(x, y)
			if visible.has(pos):
				var dist := Vector2(pos - origin).length()
				var edge := clampf((dist - float(radius) * 0.65) / (float(radius) * 0.45), 0.0, 1.0)
				img.set_pixel(x, y, Color(0.02, 0.02, 0.05, edge * 0.28))
			elif explored.has(pos):
				img.set_pixel(x, y, Color(0.02, 0.03, 0.06, 0.68))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.98))
