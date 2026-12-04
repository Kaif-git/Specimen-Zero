class_name GridCoordinateService
extends RefCounted

const TILE_SIZE := GridService.TILE_SIZE


static func screen_to_world_position(screen_pos: Vector2, viewport: Viewport = null, world_node: Node2D = null) -> Vector2:
	var world_pos := screen_pos
	if viewport != null:
		world_pos = viewport.get_canvas_transform().affine_inverse() * screen_pos
	if world_node != null:
		world_pos = world_node.get_global_transform().affine_inverse() * world_pos
	return world_pos


static func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / float(TILE_SIZE)), floori(world_pos.y / float(TILE_SIZE)))


static func screen_to_grid(screen_pos: Vector2, viewport: Viewport = null, world_node: Node2D = null) -> Vector2i:
	return world_to_grid(screen_to_world_position(screen_pos, viewport, world_node))


static func grid_to_world_origin(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE_SIZE)


static func grid_to_world_center(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE_SIZE) + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)


static func world_to_screen_position(world_pos: Vector2, viewport: Viewport = null, world_node: Node2D = null) -> Vector2:
	var p := world_pos
	if world_node != null:
		p = world_node.get_global_transform() * p
	if viewport != null:
		p = viewport.get_canvas_transform() * p
	return p


static func is_cell_inside_world_viewport(cell: Vector2i, viewport: Viewport = null, grid: GridService = null, world_node: Node2D = null) -> bool:
	if grid != null and not grid.in_bounds(cell):
		return false
	if viewport == null:
		return true
	var center := grid_to_world_center(cell)
	var screen_pos := world_to_screen_position(center, viewport, world_node)
	var vis := viewport.get_visible_rect()
	return vis.has_point(screen_pos)


static func is_screen_pos_inside_viewport(screen_pos: Vector2, viewport: Viewport) -> bool:
	if viewport == null:
		return true
	return viewport.get_visible_rect().has_point(screen_pos)
