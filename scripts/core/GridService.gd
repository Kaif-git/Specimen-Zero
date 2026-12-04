class_name GridService
extends Node

const TILE_SIZE := 16

var width: int = 180
var height: int = 50
var cells: Dictionary = {}              # Vector2i -> Dictionary
var actors_by_cell: Dictionary = {}     # Vector2i -> Actor
var entities_by_cell: Dictionary = {}   # Vector2i -> Array[WorldEntity]
var temp_fields_by_cell: Dictionary = {} # Vector2i -> Array[Dictionary] (e.g. smoke_cloud)
var rooms_by_id: Dictionary = {}        # StringName -> RoomData


func clear_all(w: int, h: int) -> void:
	width = w
	height = h
	cells.clear()
	actors_by_cell.clear()
	entities_by_cell.clear()
	temp_fields_by_cell.clear()
	rooms_by_id.clear()


func register_room(room: RoomData) -> void:
	rooms_by_id[room.id] = room


func set_cell(pos: Vector2i, walkable: bool, blocks_sight_val: bool, blocks_proj_val: bool, material: StringName = &"stone", room_id: StringName = &"", hazard_id: StringName = &"") -> void:
	cells[pos] = {
		"walkable": walkable,
		"blocks_sight": blocks_sight_val,
		"blocks_projectiles": blocks_proj_val,
		"hazard_id": hazard_id,
		"cover_level": 1 if blocks_proj_val else 0,
		"material": material,
		"room_id": room_id,
	}


func get_cell(pos: Vector2i) -> Dictionary:
	return cells.get(pos, {})


func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < width and pos.y >= 0 and pos.y < height


static func cell_to_world(pos: Vector2i) -> Vector2:
	return Vector2(pos * TILE_SIZE)


static func world_to_cell(wpos: Vector2) -> Vector2i:
	return Vector2i(floori(wpos.x / float(TILE_SIZE)), floori(wpos.y / float(TILE_SIZE)))


static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func has_diagonal_step_clearance(from: Vector2i, to: Vector2i) -> bool:
	var diff := to - from
	if absi(diff.x) != 1 or absi(diff.y) != 1:
		return true
	# Reject corner-cutting through solid walls/blocking pillars on either flanking orthogonal cell
	var cx := Vector2i(from.x + diff.x, from.y)
	var cy := Vector2i(from.x, from.y + diff.y)
	var bx := (not in_bounds(cx)) or blocks_sight(cx) or blocks_projectiles(cx)
	var by := (not in_bounds(cy)) or blocks_sight(cy) or blocks_projectiles(cy)
	return not (bx or by)


func has_attack_geometry_clearance(from: Vector2i, to: Vector2i) -> bool:
	if from == to:
		return true
	var diff := to - from
	var adx := absi(diff.x)
	var ady := absi(diff.y)
	if adx <= 1 and ady <= 1:
		return has_diagonal_step_clearance(from, to)
	if not has_line_of_sight(from, to, true):
		return false
	# For pure diagonal rays (adx == ady), verify each diagonal step avoids wall corner-cutting
	if adx == ady:
		var step := Vector2i(signi(diff.x), signi(diff.y))
		var cur := from
		while cur != to:
			var nxt := cur + step
			if not has_diagonal_step_clearance(cur, nxt):
				return false
			if nxt != to and (not is_terrain_and_props_walkable(nxt) or blocks_projectiles(nxt)):
				return false
			cur = nxt
	return true


func get_room_at(pos: Vector2i) -> RoomData:
	var c := get_cell(pos)
	var rid: StringName = c.get("room_id", &"")
	if rid != &"" and rooms_by_id.has(rid):
		return rooms_by_id[rid]
	return null


func set_hazard(pos: Vector2i, hazard_id: StringName) -> void:
	if cells.has(pos):
		cells[pos]["hazard_id"] = hazard_id


func clear_hazard(pos: Vector2i) -> void:
	if cells.has(pos):
		cells[pos]["hazard_id"] = &""


func get_hazard(pos: Vector2i) -> StringName:
	if cells.has(pos):
		return cells[pos].get("hazard_id", &"")
	return &""


func set_temp_field_blocks_sight(pos: Vector2i, field_id: StringName, blocks: bool) -> void:
	if not temp_fields_by_cell.has(pos):
		temp_fields_by_cell[pos] = []
	var arr: Array = temp_fields_by_cell[pos]
	for entry in arr:
		if entry.get("id") == field_id:
			entry["blocks_sight"] = blocks
			return
	arr.append({"id": field_id, "blocks_sight": blocks})


func clear_temp_field(pos: Vector2i, field_id: StringName) -> void:
	if not temp_fields_by_cell.has(pos):
		return
	var arr: Array = temp_fields_by_cell[pos]
	for i in range(arr.size() - 1, -1, -1):
		if arr[i].get("id") == field_id:
			arr.remove_at(i)
	if arr.is_empty():
		temp_fields_by_cell.erase(pos)


func register_actor(actor: Actor) -> void:
	actors_by_cell[actor.grid_pos] = actor


func unregister_actor(actor: Actor) -> void:
	if actors_by_cell.get(actor.grid_pos) == actor:
		actors_by_cell.erase(actor.grid_pos)


func move_actor(actor: Actor, to: Vector2i) -> void:
	unregister_actor(actor)
	actor.grid_pos = to
	actors_by_cell[to] = actor


func get_actor_at(pos: Vector2i) -> Actor:
	return actors_by_cell.get(pos, null)


func register_entity(ent: WorldEntity) -> void:
	for c in ent.get_occupied_cells():
		if not entities_by_cell.has(c):
			entities_by_cell[c] = []
		var arr: Array = entities_by_cell[c]
		if not arr.has(ent):
			arr.append(ent)


func unregister_entity(ent: WorldEntity) -> void:
	for c in ent.get_occupied_cells():
		if entities_by_cell.has(c):
			var arr: Array = entities_by_cell[c]
			arr.erase(ent)
			if arr.is_empty():
				entities_by_cell.erase(c)


func move_entity(ent: WorldEntity, new_origin: Vector2i) -> void:
	unregister_entity(ent)
	ent.state.origin_cell = new_origin
	ent._rebuild_grid_cells()
	register_entity(ent)


func get_entities_at(pos: Vector2i) -> Array[WorldEntity]:
	var out: Array[WorldEntity] = []
	var arr: Array = entities_by_cell.get(pos, [])
	for item in arr:
		if is_instance_valid(item) and item is WorldEntity:
			out.append(item)
	return out


func get_destructible_entity_at(pos: Vector2i) -> WorldEntity:
	for ent in get_entities_at(pos):
		if ent.data != null and ent.data.destructible and ent.state.current_hp > 0:
			return ent
	return null


func is_walkable(pos: Vector2i, ignore_actor: Actor = null, ignore_entity: WorldEntity = null) -> bool:
	if not in_bounds(pos) or not cells.has(pos):
		return false
	if not bool(cells[pos].get("walkable", false)):
		return false
	var occ_actor := get_actor_at(pos)
	if occ_actor != null and occ_actor != ignore_actor and not occ_actor.is_dead:
		return false
	for ent in get_entities_at(pos):
		if ent == ignore_entity:
			continue
		if ent.blocks_movement():
			return false
	return true


func is_terrain_and_props_walkable(pos: Vector2i, ignore_entity: WorldEntity = null) -> bool:
	if not in_bounds(pos) or not cells.has(pos):
		return false
	if not bool(cells[pos].get("walkable", false)):
		return false
	for ent in get_entities_at(pos):
		if ent == ignore_entity:
			continue
		if ent.blocks_movement():
			return false
	return true


func blocks_sight(pos: Vector2i) -> bool:
	if not in_bounds(pos) or not cells.has(pos):
		return true
	if bool(cells[pos].get("blocks_sight", true)):
		return true
	for ent in get_entities_at(pos):
		if ent.blocks_sight():
			return true
	if temp_fields_by_cell.has(pos):
		for tf in temp_fields_by_cell[pos]:
			if bool(tf.get("blocks_sight", false)):
				return true
	return false


func blocks_projectiles(pos: Vector2i) -> bool:
	if not in_bounds(pos) or not cells.has(pos):
		return true
	if bool(cells[pos].get("blocks_projectiles", true)):
		return true
	for ent in get_entities_at(pos):
		if ent.blocks_projectiles():
			return true
	return false


func has_line_of_sight(from: Vector2i, to: Vector2i, for_projectile: bool = false) -> bool:
	if from == to:
		return true
	var x0 := from.x
	var y0 := from.y
	var x1 := to.x
	var y1 := to.y
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy

	var cx := x0
	var cy := y0
	while true:
		var pos := Vector2i(cx, cy)
		if pos == to:
			return true
		if pos != from:
			if for_projectile and blocks_projectiles(pos):
				return false
			if (not for_projectile) and blocks_sight(pos):
				return false
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			cx += sx
		if e2 <= dx:
			err += dx
			cy += sy
	return true


func get_adjacent_interactables(pos: Vector2i) -> Array[WorldEntity]:
	var found: Array[WorldEntity] = []
	var seen: Dictionary = {}
	var offsets := [Vector2i.ZERO, Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for off in offsets:
		var p: Vector2i = pos + off
		for ent in get_entities_at(p):
			if seen.has(ent.state.entity_id):
				continue
			if ent.get_available_interactions().is_empty():
				continue
			seen[ent.state.entity_id] = true
			found.append(ent)
	found.sort_custom(func(a: WorldEntity, b: WorldEntity) -> bool:
		var da := _min_dist_to_entity(pos, a)
		var db := _min_dist_to_entity(pos, b)
		if da != db:
			return da < db
		return a.state.entity_id < b.state.entity_id
	)
	return found


func _min_dist_to_entity(pos: Vector2i, ent: WorldEntity) -> int:
	var best := 9999
	for c in ent.get_occupied_cells():
		best = mini(best, manhattan(pos, c))
	return best


func get_cardinal_neighbors(pos: Vector2i) -> Array[Vector2i]:
	return [
		pos + Vector2i(0, -1),
		pos + Vector2i(1, 0),
		pos + Vector2i(0, 1),
		pos + Vector2i(-1, 0),
	]


func get_compass_neighbors(pos: Vector2i) -> Array[Vector2i]:
	return [
		pos + Vector2i(0, -1),
		pos + Vector2i(1, -1),
		pos + Vector2i(1, 0),
		pos + Vector2i(1, 1),
		pos + Vector2i(0, 1),
		pos + Vector2i(-1, 1),
		pos + Vector2i(-1, 0),
		pos + Vector2i(-1, -1),
	]


func find_path(from: Vector2i, to: Vector2i, allow_goal_occupied: bool = true, avoid_hazard_cost: int = 0, hazard_cost_cb: Callable = Callable()) -> Array[Vector2i]:
	if from == to:
		return []
	if avoid_hazard_cost <= 0 and not hazard_cost_cb.is_valid():
		var queue: Array[Vector2i] = [from]
		var came_from: Dictionary = {from: from}
		var head := 0
		while head < queue.size():
			var cur := queue[head]
			head += 1
			if cur == to:
				break
			for nxt in get_cardinal_neighbors(cur):
				if came_from.has(nxt):
					continue
				if nxt == to and allow_goal_occupied:
					if is_terrain_and_props_walkable(nxt):
						came_from[nxt] = cur
						queue.append(nxt)
				elif is_walkable(nxt):
					came_from[nxt] = cur
					queue.append(nxt)
		if not came_from.has(to):
			return []
		var path: Array[Vector2i] = []
		var trace := to
		while trace != from:
			path.append(trace)
			trace = came_from[trace]
		path.reverse()
		return path

	# Weighted Dijkstra when hazard cost avoidance is requested
	var dist_map: Dictionary = {from: 0}
	var came: Dictionary = {from: from}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var best_idx := 0
		var best_score := int(dist_map[open[0]]) + manhattan(open[0], to)
		for i in range(1, open.size()):
			var sc := int(dist_map[open[i]]) + manhattan(open[i], to)
			if sc < best_score:
				best_score = sc
				best_idx = i
		var cur: Vector2i = open[best_idx]
		open.remove_at(best_idx)
		if cur == to:
			break
		for nxt in get_cardinal_neighbors(cur):
			var can_step := (nxt == to and allow_goal_occupied and is_terrain_and_props_walkable(nxt)) or is_walkable(nxt)
			if not can_step:
				continue
			var step_cost := 1
			if hazard_cost_cb.is_valid():
				step_cost += int(hazard_cost_cb.call(nxt))
			elif get_hazard(nxt) != &"":
				step_cost += avoid_hazard_cost
			var nd := int(dist_map[cur]) + step_cost
			if nd < int(dist_map.get(nxt, 999999)):
				dist_map[nxt] = nd
				came[nxt] = cur
				if not open.has(nxt):
					open.append(nxt)
	if not came.has(to):
		return []
	var wpath: Array[Vector2i] = []
	var tr := to
	while tr != from:
		wpath.append(tr)
		tr = came[tr]
	wpath.reverse()
	return wpath


func nearest_free_cell(pos: Vector2i) -> Vector2i:
	if is_terrain_and_props_walkable(pos) and get_entities_at(pos).is_empty():
		return pos
	for n in get_cardinal_neighbors(pos):
		if is_terrain_and_props_walkable(n):
			return n
	return pos
