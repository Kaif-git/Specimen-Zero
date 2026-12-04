class_name WeaponArtResolver
extends RefCounted


static func get_actor_equipped_weapon(actor: Actor) -> WeaponData:
	ContentRegistry.ensure_loaded()
	if actor == null or actor.is_player:
		return CampaignState.get_primary_weapon()
	return null


static func get_actor_equipped_offhand(actor: Actor) -> WeaponData:
	if actor == null or actor.is_player:
		return CampaignState.get_offhand_shield()
	return null


static func get_active_weapon_arts(player: Actor) -> Array[WeaponArtData]:
	ContentRegistry.ensure_loaded()
	var out: Array[WeaponArtData] = []
	var pw := get_actor_equipped_weapon(player)
	var fam := pw.weapon_family if pw != null else &"unarmed"
	var unlocked_ids := CampaignState.get_unlocked_arts_for_weapon(String(pw.id) if pw != null else "unarmed")
	for aid in unlocked_ids:
		var art := ContentRegistry.get_weapon_art(StringName(aid))
		if art != null:
			out.append(art)
	if out.is_empty():
		for art: WeaponArtData in ContentRegistry.get_weapon_arts_for_family(fam):
			if art.is_basic_fallback or art.starter_unlocked:
				out.append(art)
	# Append offhand shield actions if compatible 1H primary & shield equipped
	if pw != null and pw.hand_requirement == 1 and pw.offhand_compatible:
		var sh := get_actor_equipped_offhand(player)
		if sh != null:
			for sid in sh.available_art_ids:
				var sart := ContentRegistry.get_weapon_art(sid)
				if sart != null and not out.has(sart):
					out.append(sart)
	return out


static func get_combat_bar_weapon_arts(player: Actor, include_merged: bool = false) -> Array[WeaponArtData]:
	var all_arts := get_active_weapon_arts(player)
	if include_merged:
		return all_arts
	var filtered: Array[WeaponArtData] = []
	for a in all_arts:
		if a != null and a.active_in_combat_bar:
			filtered.append(a)
	return filtered if not filtered.is_empty() else all_arts


static func get_effective_stamina_cost(player: Actor, art: WeaponArtData) -> int:
	return int(StatResolver.resolve_art_stamina_cost(player, art).get("final_value", 1))


static func get_effective_time_cost(actor: Actor, art: WeaponArtData) -> int:
	return int(StatResolver.resolve_art_time_cost(actor, art).get("final_value", 100))


static func compute_affected_cells(grid: GridService, attacker_pos: Vector2i, target_pos: Vector2i, art: WeaponArtData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if grid == null or art == null:
		return out
	match art.targeting_shape:
		&"arc":
			var dir := Vector2i(signi(target_pos.x - attacker_pos.x), signi(target_pos.y - attacker_pos.y))
			if dir == Vector2i.ZERO:
				dir = Vector2i(0, 1)
			var primary_cell := attacker_pos + dir
			if grid.in_bounds(primary_cell) and grid.has_attack_geometry_clearance(attacker_pos, primary_cell):
				out.append(primary_cell)
			# True 8-direction adjacent octant fan around the target direction
			var compass: Array[Vector2i] = [
				Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
				Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
			]
			var idx := compass.find(dir)
			if idx >= 0:
				for off in [-1, 1, -2, 2]:
					if out.size() >= art.target_limit:
						break
					var c_dir := compass[(idx + off + 8) % 8]
					var side := attacker_pos + c_dir
					if grid.in_bounds(side) and not out.has(side) and grid.has_attack_geometry_clearance(attacker_pos, side):
						out.append(side)
		&"self_guard", &"self_lane":
			out.append(target_pos)
			if art.targeting_shape == &"self_lane":
				var ldir := Vector2i(signi(target_pos.x - attacker_pos.x), signi(target_pos.y - attacker_pos.y))
				if ldir != Vector2i.ZERO and grid.in_bounds(target_pos + ldir) and grid.has_attack_geometry_clearance(attacker_pos, target_pos + ldir):
					out.append(target_pos + ldir)
		_:
			out.append(target_pos)
	return out


static func validate_art_target(grid: GridService, player: Actor, art: WeaponArtData, cell: Vector2i, visible_cells: Dictionary) -> Dictionary:
	if grid == null or player == null or art == null:
		return {"valid": false, "reason": "System unavailable."}
	var st_cost := get_effective_stamina_cost(player, art)
	if player.stamina != null and not player.stamina.can_pay(st_cost):
		return {"valid": false, "reason": "Insufficient stamina (%d/%d)." % [player.stamina.current_stamina, st_cost], "label": art.display_name, "preview_cells": [cell]}

	var diff := cell - player.grid_pos
	var dist := GridService.chebyshev(player.grid_pos, cell)
	var step := Vector2i(signi(diff.x), signi(diff.y))
	if art.targeting_shape in [&"self_guard", &"self_lane"]:
		if dist != 1 or step == Vector2i.ZERO:
			return {"valid": false, "reason": "Pick any adjacent 8-way direction.", "label": art.display_name, "preview_cells": [cell]}
		if not grid.has_attack_geometry_clearance(player.grid_pos, cell):
			return {"valid": false, "reason": "Diagonal guard angle blocked by wall corner.", "label": art.display_name, "preview_cells": [cell]}
		var pcells: Array[Vector2i] = compute_affected_cells(grid, player.grid_pos, cell, art)
		return {"valid": true, "reason": "", "label": art.display_name, "effect_summary": art.description, "preview_cells": pcells}

	if dist < art.min_range or dist > art.max_range:
		return {"valid": false, "reason": "Out of range (%d..%d, dist %d)." % [art.min_range, art.max_range, dist], "label": art.display_name, "preview_cells": [cell]}
	if not visible_cells.is_empty() and not visible_cells.has(cell):
		return {"valid": false, "reason": "Tile not visible.", "label": art.display_name, "preview_cells": [cell]}

	var is_orthogonal := (diff.x == 0 or diff.y == 0)
	var is_true_diag := (absi(diff.x) == absi(diff.y) and diff.x != 0)
	var is_line_8way := is_orthogonal or is_true_diag
	if art.max_range > 1 and not is_line_8way and art.movement_pattern != &"crushing_leap":
		return {"valid": false, "reason": "Requires straight orthogonal or diagonal ray.", "label": art.display_name, "preview_cells": [cell]}

	if not grid.has_attack_geometry_clearance(player.grid_pos, cell) and art.movement_pattern != &"crushing_leap":
		return {"valid": false, "reason": "Blocked by wall or diagonal corner.", "label": art.display_name, "preview_cells": [cell]}

	if art.max_range > 1 and is_line_8way:
		var scan := player.grid_pos + step
		while scan != cell:
			if not grid.is_walkable(scan):
				return {"valid": false, "reason": "Path blocked before target.", "label": art.display_name, "preview_cells": [cell]}
			var mid_actor := grid.get_actor_at(scan)
			if mid_actor != null and not mid_actor.is_dead:
				return {"valid": false, "reason": "Blocked by intervening creature.", "label": art.display_name, "preview_cells": [cell]}
			scan += step

	var affected := compute_affected_cells(grid, player.grid_pos, cell, art)
	var has_target := false
	var target_actor: Actor = null
	for ac in affected:
		var a := grid.get_actor_at(ac)
		if a != null and not a.is_player and not a.is_dead:
			has_target = true
			target_actor = a
			break
		if grid.get_destructible_entity_at(ac) != null:
			has_target = true
			break

	if not has_target:
		return {"valid": false, "reason": "No target in range.", "label": art.display_name, "preview_cells": affected}

	if art.movement_pattern == &"pass_through" and target_actor != null:
		var pass_dest := cell + Vector2i(signi(diff.x), signi(diff.y))
		if not grid.is_walkable(pass_dest) or (grid.get_actor_at(pass_dest) != null and not grid.get_actor_at(pass_dest).is_dead):
			return {"valid": false, "reason": "No clear space behind target for Passing Cut.", "label": art.display_name, "preview_cells": affected}

	if art.movement_pattern == &"crushing_leap":
		var land := _find_leap_landing(grid, player.grid_pos, cell)
		if land == Vector2i(-1, -1):
			return {"valid": false, "reason": "No unobstructed landing tile next to target.", "label": art.display_name, "preview_cells": affected}

	if art.requires_enemy_telegraph and (target_actor == null or target_actor.pending_telegraph.is_empty()):
		return {"valid": true, "reason": "", "label": art.display_name + " (No Counter Window -> Base)", "effect_summary": "Enemies without telegraph reduce counter bonus.", "preview_cells": affected}

	return {"valid": true, "reason": "", "label": art.display_name, "effect_summary": "%s | %d Stm | %d Time" % [art.description, st_cost, get_effective_time_cost(player, art)], "preview_cells": affected}


static func _find_leap_landing(grid: GridService, origin: Vector2i, target: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 999
	for dir: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var p: Vector2i = target + dir
		if not grid.is_walkable(p):
			continue
		var a := grid.get_actor_at(p)
		if a != null and not a.is_dead:
			continue
		var d := GridService.manhattan(origin, p)
		if d < best_d:
			best_d = d
			best = p
	return best
