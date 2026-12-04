class_name DisplacementResolver
extends RefCounted


static func resolve_displacement(
	grid: GridService,
	target: Actor,
	dir: Vector2i,
	requested_dist: int,
	force_score: int = 2,
	reduced_anim: bool = false
) -> Dictionary:
	if grid == null or target == null or target.is_dead or requested_dist <= 0:
		return {"outcome": "none", "moved": 0, "collided": false}
	if dir == Vector2i.ZERO or absi(dir.x) + absi(dir.y) > 2:
		return {"outcome": "invalid_dir", "moved": 0, "collided": false}

	var norm_dir := Vector2i(signi(dir.x), signi(dir.y))
	if abs(norm_dir.x) + abs(norm_dir.y) == 2:
		# Orthogonal dominant axis only
		if absi(dir.x) >= absi(dir.y):
			norm_dir = Vector2i(signi(dir.x), 0)
		else:
			norm_dir = Vector2i(0, signi(dir.y))

	var mass := target.data.mass_class if target.data != null else &"medium"
	if target.has_tag(&"push_resistant") or mass == &"immovable" or target.data.is_boss:
		return {
			"outcome": "resisted",
			"moved": 0,
			"collided": false,
			"reason": "%s absorbs the impact." % target.data.display_name,
		}

	var eff_dist := requested_dist
	if mass == &"heavy" and force_score < 3:
		eff_dist = maxi(0, requested_dist - 1)
	if eff_dist <= 0:
		return {
			"outcome": "turned",
			"moved": 0,
			"collided": false,
			"reason": "%s is knocked off-balance but holds ground." % target.data.display_name,
		}

	var cur := target.grid_pos
	var moved := 0
	var collided := false
	var collision_target_name := ""
	var collision_entity: WorldEntity = null

	for _step in range(eff_dist):
		var nxt := cur + norm_dir
		if not grid.in_bounds(nxt) or not grid.cells.has(nxt):
			collided = true
			collision_target_name = "wall"
			break
		var blocker_actor := grid.get_actor_at(nxt)
		if blocker_actor != null and not blocker_actor.is_dead and blocker_actor != target:
			collided = true
			collision_target_name = blocker_actor.data.display_name
			break
		var prop := grid.get_destructible_entity_at(nxt)
		if prop != null and prop.blocks_movement():
			collided = true
			collision_target_name = prop.get_display_name()
			collision_entity = prop
			break
		if not grid.is_walkable(nxt):
			collided = true
			collision_target_name = "obstacle"
			break
		cur = nxt
		moved += 1

	if moved > 0:
		grid.move_actor(target, cur)
		target.sync_visual_position(true, reduced_anim)

	var outcome := "full" if moved == eff_dist else ("shortened" if moved > 0 else "blocked")
	return {
		"outcome": outcome,
		"moved": moved,
		"end_cell": cur,
		"collided": collided,
		"collision_name": collision_target_name,
		"collision_entity": collision_entity,
		"collision_damage": (3 + force_score) if collided else 0,
	}
