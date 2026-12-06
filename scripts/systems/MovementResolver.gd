class_name MovementResolver
extends RefCounted


static func get_dash_config() -> MovementActionData:
	var d := ContentRegistry.get_movement_action(&"dash_default")
	if d == null:
		d = MovementActionData.new()
		d.id = &"dash_default"
		d.display_name = "Dash"
		d.max_cells = 2
		d.stamina_cost = 18
		d.min_stamina = 18
		d.time_cost = 145
	return d


static func get_run_config() -> MovementActionData:
	var r := ContentRegistry.get_movement_action(&"run_default")
	if r == null:
		r = MovementActionData.new()
		r.id = &"run_default"
		r.display_name = "Run"
		r.max_cells = 3
		r.stamina_cost = 0
		r.time_cost = 85
	return r


static func get_dash_time_cost(actor: Actor) -> int:
	var cfg := get_dash_config()
	var base := float(cfg.time_cost)
	var attr_factor := actor.attributes.get_action_delay_factor() if (actor != null and actor.attributes != null) else 1.0
	var leg_factor := BodyConditionResolver.get_movement_delay_factor(actor.anatomy_state) if actor != null else 1.0
	var armor_factor := 1.0 + (ProtectionResolver.get_total_armor_delay_pct() if (actor == null or actor.is_player) else 0.0)
	return maxi(1, roundi(base * attr_factor * leg_factor * armor_factor))


static func get_run_time_cost(actor: Actor, steps_moved: int) -> int:
	var base_step := 100.0
	var attr_factor := actor.attributes.get_action_delay_factor() if (actor != null and actor.attributes != null) else 1.0
	var leg_factor := BodyConditionResolver.get_movement_delay_factor(actor.anatomy_state) if actor != null else 1.0
	var armor_factor := 1.0 + (ProtectionResolver.get_total_armor_delay_pct() if (actor == null or actor.is_player) else 0.0)
	var single_step_cost := roundi(base_step * attr_factor * leg_factor * armor_factor)
	if steps_moved <= 1:
		return maxi(1, single_step_cost)
	# Running multiple cells takes proportionally more time than 1 step (never free movement)
	var mult := 0.85 * float(steps_moved)
	return maxi(single_step_cost + 1, roundi(float(single_step_cost) * mult))


## Authoritative single-step walk timing. Walk, run, dash and every UI readout
## must come from here so "leg impaired: +25% ticks" always matches the cost
## the scheduler really charges.
static func _walk_timing_core(attr_factor: float, anatomy: AnatomyState, is_player: bool) -> Dictionary:
	var leg_factor := BodyConditionResolver.get_movement_delay_factor(anatomy)
	var armor_factor := 1.0 + (ProtectionResolver.get_total_armor_delay_pct() if is_player else 0.0)
	var clean_ticks := maxi(1, roundi(100.0 * attr_factor * armor_factor))
	var ticks := maxi(1, roundi(100.0 * attr_factor * leg_factor * armor_factor))
	return {
		"base": 100,
		"attr_factor": attr_factor,
		"condition_factor": leg_factor,
		"armor_factor": armor_factor,
		"clean_ticks": clean_ticks,
		"ticks": ticks,
		"extra_ticks": ticks - clean_ticks,
		"percent": roundi((leg_factor - 1.0) * 100.0),
	}


static func get_walk_timing(actor: Actor) -> Dictionary:
	if actor == null:
		return _walk_timing_core(1.0, null, true)
	var attr_factor := actor.attributes.get_action_delay_factor() if actor.attributes != null else 1.0
	return _walk_timing_core(attr_factor, actor.anatomy_state, actor.is_player)


## For HQ/medical screens that only have the serialized body, not a live Actor.
static func get_walk_timing_for(anatomy: AnatomyState, speed_attr: int, is_player: bool = true) -> Dictionary:
	var curves := ContentRegistry.get_attribute_curves()
	var attr_factor := curves.get_action_delay_factor(speed_attr) if curves != null else clampf(1.0 - float(speed_attr - 5) * 0.04, 0.65, 1.35)
	return _walk_timing_core(attr_factor, anatomy, is_player)


static func get_walk_time_cost(actor: Actor) -> int:
	return int(get_walk_timing(actor).get("ticks", 100))


static func preview_run(grid: GridService, actor: Actor, dir: Vector2i) -> Dictionary:
	if grid == null or actor == null or absi(dir.x) + absi(dir.y) != 1:
		return {"valid": false, "reason": "Cardinal direction required.", "path": [], "destination": actor.grid_pos if actor != null else Vector2i.ZERO}
	var cfg := get_run_config()
	var path: Array[Vector2i] = []
	var cur := actor.grid_pos
	var stop_reason := ""

	for _step in range(cfg.max_cells):
		var nxt := cur + dir
		var blocker := _check_cell_blocker(grid, actor, nxt, false)
		if blocker != "":
			stop_reason = blocker
			break
		path.append(nxt)
		cur = nxt

	if path.is_empty():
		return {
			"valid": false,
			"reason": "Run blocked: %s" % (stop_reason if stop_reason != "" else "obstructed"),
			"path": path,
			"destination": actor.grid_pos,
			"stopped_by": stop_reason,
		}
	return {
		"valid": true,
		"reason": "",
		"path": path,
		"destination": cur,
		"stopped_by": stop_reason,
		"time_cost": get_run_time_cost(actor, path.size()),
	}


static func resolve_run(grid: GridService, actor: Actor, dir: Vector2i, cargo_service: CargoService = null, event_bus: PresentationEventBus = null, reduced: bool = false) -> Dictionary:
	var prev := preview_run(grid, actor, dir)
	if not bool(prev.get("valid", false)):
		return prev
	var path: Array = prev["path"]
	var old_pos := actor.grid_pos
	var dest: Vector2i = prev["destination"]
	actor.set_facing_from_delta(dir)
	for step_cell in path:
		var prev_step := actor.grid_pos
		grid.move_actor(actor, step_cell)
		if cargo_service != null:
			cargo_service.on_player_moved(prev_step)
	actor.sync_visual_position(true, reduced)
	if event_bus != null:
		var typed_path: Array[Vector2i] = []
		for p in path:
			typed_path.append(p as Vector2i)
		event_bus.emit_event(PresentationEvent.make(
			&"actor_ran", actor.entity_id, actor.data.display_name if actor.data != null else "Player",
			"", "", old_pos, dest, &"run", "Run", path.size(), &"movement", &"run",
			{"stopped_by": String(prev.get("stopped_by", ""))}, typed_path
		))
	return {
		"valid": true,
		"turn_cost": 1,
		"time_cost": int(prev["time_cost"]),
		"action": "run",
		"path": path,
		"destination": dest,
		"stopped_by": String(prev.get("stopped_by", "")),
	}


static func preview_dash(grid: GridService, actor: Actor, dir: Vector2i) -> Dictionary:
	if grid == null or actor == null or absi(dir.x) + absi(dir.y) != 1:
		return {"valid": false, "reason": "Cardinal direction required.", "path": [], "destination": actor.grid_pos if actor != null else Vector2i.ZERO}
	var cfg := get_dash_config()
	if actor.stamina != null and not actor.stamina.can_pay(cfg.stamina_cost):
		return {
			"valid": false,
			"reason": "Need %d stamina (have %d)." % [cfg.stamina_cost, actor.stamina.current_stamina],
			"path": [],
			"destination": actor.grid_pos,
			"stamina_cost": cfg.stamina_cost,
			"time_cost": get_dash_time_cost(actor),
		}

	var path: Array[Vector2i] = []
	var cur := actor.grid_pos
	var stop_reason := ""
	var has_prot := ProtectionResolver.has_protection_tag(&"terrain_protection") or ProtectionResolver.has_protection_tag(&"contact_barrier")

	for _step in range(cfg.max_cells):
		var nxt := cur + dir
		var blocker := _check_cell_blocker(grid, actor, nxt, has_prot)
		if blocker != "":
			stop_reason = blocker
			break
		path.append(nxt)
		cur = nxt

	if path.is_empty():
		return {
			"valid": false,
			"reason": "Dash blocked: %s" % (stop_reason if stop_reason != "" else "no clear cell"),
			"path": path,
			"destination": actor.grid_pos,
			"stopped_by": stop_reason,
			"stamina_cost": cfg.stamina_cost,
			"time_cost": get_dash_time_cost(actor),
		}

	return {
		"valid": true,
		"reason": "",
		"path": path,
		"destination": cur,
		"stopped_by": stop_reason,
		"stamina_cost": cfg.stamina_cost,
		"time_cost": get_dash_time_cost(actor),
	}


static func resolve_dash(grid: GridService, actor: Actor, dir: Vector2i, cargo_service: CargoService = null, event_bus: PresentationEventBus = null, reduced: bool = false) -> Dictionary:
	var prev := preview_dash(grid, actor, dir)
	if not bool(prev.get("valid", false)):
		return prev
	var cfg := get_dash_config()
	if actor.stamina != null and not actor.stamina.spend(cfg.stamina_cost):
		return {"valid": false, "reason": "Need %d stamina." % cfg.stamina_cost}

	var path: Array = prev["path"]
	var old_pos := actor.grid_pos
	var dest: Vector2i = prev["destination"]
	actor.set_facing_from_delta(dir)
	for step_cell in path:
		var prev_step := actor.grid_pos
		grid.move_actor(actor, step_cell)
		if cargo_service != null:
			cargo_service.on_player_moved(prev_step)
	actor.sync_visual_position(true, reduced)
	if event_bus != null:
		var typed_path: Array[Vector2i] = []
		for p in path:
			typed_path.append(p as Vector2i)
		event_bus.emit_event(PresentationEvent.make(
			&"actor_dashed", actor.entity_id, actor.data.display_name if actor.data != null else "Player",
			"", "", old_pos, dest, &"dash", "Dash", cfg.stamina_cost, &"movement", &"dash",
			{"stopped_by": String(prev.get("stopped_by", ""))}, typed_path
		))
	return {
		"valid": true,
		"turn_cost": 1,
		"time_cost": int(prev["time_cost"]),
		"stamina_spent": cfg.stamina_cost,
		"action": "dash",
		"path": path,
		"destination": dest,
		"stopped_by": String(prev.get("stopped_by", "")),
	}


static func _check_cell_blocker(grid: GridService, actor: Actor, cell: Vector2i, allow_hazard_cross: bool) -> String:
	if not grid.in_bounds(cell) or not grid.cells.has(cell):
		return "wall"
	if not bool(grid.cells[cell].get("walkable", false)):
		return "wall"
	var occ_actor := grid.get_actor_at(cell)
	if occ_actor != null and occ_actor != actor and not occ_actor.is_dead:
		return occ_actor.data.display_name if occ_actor.data != null else "creature"
	for ent in grid.get_entities_at(cell):
		if ent.blocks_movement():
			if ent.data != null and ent.data.entity_type == &"door" and not ent.state.is_open:
				return "closed door"
			return ent.get_display_name()
	if not allow_hazard_cross and grid.get_hazard(cell) != &"":
		return "floor hazard"
	return ""
