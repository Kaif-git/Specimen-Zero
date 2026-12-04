class_name TargetingResolver
extends RefCounted


static func evaluate_target(grid: GridService, player: Actor, turn_manager: TurnManager, state: PlayerInputState, cell: Vector2i, visible_cells: Dictionary) -> Dictionary:
	if player == null or grid == null:
		return {"valid": false, "reason": "System not ready.", "cell": cell, "preview_cells": [cell], "range": 1}

	if not grid.in_bounds(cell):
		return {"valid": false, "reason": "Out of map bounds.", "cell": cell, "preview_cells": [cell], "range": get_mode_range(state)}

	var max_range := get_mode_range(state)
	var dist := GridService.chebyshev(player.grid_pos, cell) if state.selected_action_kind == &"weapon_art" else GridService.manhattan(player.grid_pos, cell)
	var los := grid.has_attack_geometry_clearance(player.grid_pos, cell) if state.selected_action_kind == &"weapon_art" else grid.has_line_of_sight(player.grid_pos, cell, true)
	var actor := grid.get_actor_at(cell)
	var prop := grid.get_destructible_entity_at(cell)
	var valid := false
	var reason := ""
	var label := ""
	var effect_summary := ""
	var preview_cells: Array[Vector2i] = [cell]

	match state.selected_action_kind:
		&"weapon_art":
			var art := ContentRegistry.get_weapon_art(state.selected_action_id)
			label = art.display_name if art != null else "Weapon Art"
			if art != null:
				var val_art := WeaponArtResolver.validate_art_target(grid, player, art, cell, visible_cells)
				valid = bool(val_art.get("valid", false))
				reason = String(val_art.get("reason", ""))
				effect_summary = String(val_art.get("effect_summary", art.description))
				if not state.selected_target_region.is_empty():
					effect_summary += " | Target: %s" % state.selected_target_region.capitalize()
				preview_cells.clear()
				for pc in (val_art.get("preview_cells", [cell]) as Array):
					preview_cells.append(pc as Vector2i)
			else:
				reason = "Unknown weapon art."

		&"consumable":
			var med := ContentRegistry.get_medical_item(state.selected_action_id)
			label = med.display_name if med != null else "Item"
			if med != null:
				effect_summary = med.description
			if dist > max_range:
				reason = "Out of range (%d/%d)." % [dist, max_range]
			elif not visible_cells.is_empty() and not visible_cells.has(cell):
				reason = "Tile not visible."
			elif not los:
				reason = "Blocked tile."
			else:
				valid = true
				preview_cells.clear()
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var p := cell + Vector2i(dx, dy)
						if grid.in_bounds(p):
							preview_cells.append(p)

		&"capture":
			label = "Field Stasis Net"
			effect_summary = "Immobilize capture-eligible creature (Range 3)"
			if turn_manager != null and turn_manager.capture_service != null:
				var cval := turn_manager.capture_service.validate_stasis_target(player, cell, visible_cells)
				valid = bool(cval.get("valid", false))
				reason = String(cval.get("reason", ""))
			else:
				reason = "Capture service unavailable."

		&"dash":
			label = "Dash"
			var d_dir := _cardinal_dir_from_delta(cell - player.grid_pos)
			if d_dir == Vector2i.ZERO:
				reason = "Choose a cardinal direction (WASD or click adjacent/lane cell)."
			else:
				var d_res := MovementResolver.preview_dash(grid, player, d_dir)
				valid = bool(d_res.get("valid", false))
				reason = String(d_res.get("reason", ""))
				preview_cells.clear()
				for pc in (d_res.get("path", []) as Array):
					preview_cells.append(pc as Vector2i)
				if preview_cells.is_empty():
					preview_cells.append(player.grid_pos + d_dir)
				var dash_cfg := ContentRegistry.get_movement_action(&"dash_default")
				var scost := dash_cfg.stamina_cost if dash_cfg != null else 18
				var tcost := MovementResolver.get_dash_time_cost(player)
				effect_summary = "Dash %d cell(s) | %d Stm | %d Ticks" % [preview_cells.size(), scost, tcost]

	var target_name := ""
	if actor != null and not actor.is_dead:
		target_name = actor.data.display_name
	elif prop != null:
		target_name = prop.get_display_name()

	return {
		"cell": cell,
		"preview_cells": preview_cells,
		"range": max_range,
		"dist": dist,
		"los": los,
		"actor": actor,
		"prop": prop,
		"target_name": target_name,
		"valid": valid,
		"reason": reason,
		"label": label,
		"effect_summary": effect_summary,
		"action_kind": state.selected_action_kind,
		"action_id": state.selected_action_id,
		"target_region": state.selected_target_region,
		"mode": state.mode,
	}


static func get_mode_range(state: PlayerInputState) -> int:
	if state == null:
		return 1
	match state.selected_action_kind:
		&"weapon_art":
			var art := ContentRegistry.get_weapon_art(state.selected_action_id)
			return art.max_range if art != null else 1
		&"consumable":
			var med := ContentRegistry.get_medical_item(state.selected_action_id)
			return med.range if med != null else 4
		&"capture":
			return 3
		&"dash":
			var dash_cfg := ContentRegistry.get_movement_action(&"dash_default")
			return dash_cfg.max_cells if dash_cfg != null else 2
	return 1


static func get_valid_target_cells(grid: GridService, player: Actor, turn_manager: TurnManager, state: PlayerInputState, visible_cells: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if player == null or grid == null or state == null:
		return out
	var max_r := get_mode_range(state)
	if state.selected_action_kind == &"dash":
		for dir: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var d_res := MovementResolver.preview_dash(grid, player, dir)
			if bool(d_res.get("valid", false)):
				var dest: Vector2i = d_res.get("destination", player.grid_pos + dir)
				if not out.has(dest):
					out.append(dest)
		return out

	for pos in visible_cells.keys():
		var d_chk := GridService.chebyshev(player.grid_pos, pos) if state.selected_action_kind == &"weapon_art" else GridService.manhattan(player.grid_pos, pos)
		if d_chk <= max_r:
			var info := evaluate_target(grid, player, turn_manager, state, pos, visible_cells)
			if bool(info.get("valid", false)):
				out.append(pos)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return GridService.chebyshev(player.grid_pos, a) < GridService.chebyshev(player.grid_pos, b)
	)
	return out


static func _cardinal_dir_from_delta(delta: Vector2i) -> Vector2i:
	if delta == Vector2i.ZERO:
		return Vector2i.ZERO
	if absi(delta.x) >= absi(delta.y):
		return Vector2i(signi(delta.x), 0)
	return Vector2i(0, signi(delta.y))
