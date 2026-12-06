class_name MotiveAIService
extends RefCounted

## Phase 4: Evaluates species/directive motives, directional relationships,
## environmental hazard avoidance, predator/prey interactions, and readable intent.


static func evaluate_pre_combat_motive(
	enemy: Actor,
	all_actors: Array,
	player: Actor,
	grid: GridService,
	hazards: HazardSystem,
	combat: CombatResolver,
	caps: Dictionary,
	now_t: int
) -> Dictionary:
	var bp := RelationshipResolver.get_behavior_profile(enemy)
	var can_move := bool(caps.get("can_move", true))
	var dist_player := GridService.manhattan(enemy.grid_pos, player.grid_pos) if player != null else 999

	# 1. Shared Environmental Hazard Avoidance (§6.6)
	if can_move and grid != null and is_cell_hazardous_for(enemy, enemy.grid_pos, grid, hazards, bp):
		var safe_step := _find_safer_neighbor(enemy, grid, hazards, bp)
		if safe_step != enemy.grid_pos:
			var reduced := bool(CampaignState.settings.get("reduced_animation", false))
			grid.move_actor(enemy, safe_step)
			enemy.sync_visual_position(true, reduced)
			enemy.current_motive = &"escape_hazard"
			enemy.ai_state = "evading_hazard"
			enemy.intent_text = "Escaping environmental hazard"
			return {"handled": true, "motive": "escape_hazard"}

	# 2. Non-hostile Machine / Neutral Directive (§6.4 / §6.7)
	var rel_player := RelationshipResolver.get_relationship(enemy, player) if player != null else &"neutral"
	var provoked := (RelationshipResolver.dynamic_overrides.has("%s->player" % enemy.entity_id) or rel_player in [&"hostile", &"rival"])
	if bp.ignores_neutral_player and not provoked and enemy.current_motive != &"alarm_response":
		enemy.current_motive = bp.primary_motive
		enemy.ai_state = "maintenance" if bp.primary_motive == &"maintenance_directive" else "patrol"
		enemy.intent_text = "Maintenance — patrolling facility conduit" if bp.primary_motive == &"maintenance_directive" else "Scanning — no hostile classification"
		if can_move and grid != null:
			_step_idle_patrol(enemy, grid, hazards, bp, now_t)
		return {"handled": true, "motive": String(bp.primary_motive)}

	# 3. Flee / Self-Preservation when predator is near OR integrity dropped past flee threshold (§6.4)
	if can_move and not (enemy.data != null and enemy.data.is_boss) and enemy.pending_telegraph.is_empty():
		var threat_to_flee: Actor = _find_feared_threat(enemy, all_actors, player, grid, bp)
		if threat_to_flee != null:
			var d_threat := GridService.manhattan(enemy.grid_pos, threat_to_flee.grid_pos)
			var body_ratio := _avg_integrity_ratio(enemy)
			var is_pred_rel := (RelationshipResolver.get_relationship(enemy, threat_to_flee) == &"avoided")
			if (is_pred_rel and d_threat <= 5) or (body_ratio <= bp.flee_integrity_threshold and d_threat <= 4 and dist_player >= 2):
				var escape_cell := _step_away_from(enemy, threat_to_flee.grid_pos, grid, hazards, bp)
				if escape_cell != enemy.grid_pos:
					var red2 := bool(CampaignState.settings.get("reduced_animation", false))
					grid.move_actor(enemy, escape_cell)
					enemy.sync_visual_position(true, red2)
					enemy.current_motive = &"survival_flee"
					enemy.ai_state = "fleeing"
					enemy.intent_text = "Fleeing — avoiding stronger threat"
					return {"handled": true, "motive": "survival_flee"}

	# 4. Predator hunts Prey in room before defaulting to distant player (§6.3 / §6.4)
	if bp.primary_motive == &"predation" or not bp.predator_target_factions.is_empty():
		var prey := _find_visible_prey(enemy, all_actors, grid)
		if prey != null:
			var d_prey := GridService.manhattan(enemy.grid_pos, prey.grid_pos)
			if d_prey < dist_player or dist_player > 4:
				enemy.current_motive = &"predation"
				if d_prey == 1 and combat != null:
					combat.resolve_melee(enemy, prey)
					enemy.ai_state = "hunting"
					enemy.intent_text = "Hunting — attacking %s" % prey.data.display_name
					return {"handled": true, "motive": "predation", "target_id": prey.entity_id}
				elif can_move and _step_toward_target(enemy, prey.grid_pos, grid, hazards, bp):
					enemy.ai_state = "hunting"
					enemy.intent_text = "Hunting — stalking %s" % prey.data.display_name
					return {"handled": true, "motive": "predation", "target_id": prey.entity_id}

	# 5. Annotate readable motive context for standard combat engagement
	match bp.primary_motive:
		&"predation":
			enemy.current_motive = &"predation"
		&"security_directive":
			enemy.current_motive = &"alarm_response" if enemy.current_motive == &"alarm_response" else &"security_directive"
		&"scavenge_survive":
			enemy.current_motive = &"scavenge_survive"
		_:
			enemy.current_motive = bp.primary_motive

	return {"handled": false, "motive": String(enemy.current_motive)}


static func get_motive_prefix(enemy: Actor) -> String:
	if enemy == null:
		return ""
	match String(enemy.current_motive):
		"predation": return "Hunting"
		"survival_flee": return "Fleeing"
		"territorial_defense": return "Territorial"
		"alarm_response": return "Alarm response"
		"security_directive": return "Security patrol"
		"maintenance_directive": return "Maintenance"
		"escape_hazard": return "Hazard avoidance"
		"scavenge_survive": return "Foraging"
	return ""


static func is_cell_hazardous_for(actor: Actor, cell: Vector2i, grid: GridService, hazards: HazardSystem, bp: BehaviorProfileData = null) -> bool:
	if grid == null:
		return false
	if bp == null:
		bp = RelationshipResolver.get_behavior_profile(actor)
	var hid := grid.get_hazard(cell)
	if hid != &"":
		var ch := &"electrical" if String(hid).contains("electric") else (&"water" if String(hid).contains("water") or String(hid).contains("flood") else &"spores")
		if bp.tolerates_hazard_channels.has(ch):
			return false
		if bp.avoids_hazard_channels.has(ch):
			return true
	if hazards != null and hazards.env != null and hazards.env.cell_fields.has(cell):
		var cf: CellFieldState = hazards.env.cell_fields[cell]
		if cf != null:
			if cf.gas_id != &"" and cf.gas_density > 0:
				var gch := &"spores" if String(cf.gas_id).contains("spore") else &"contamination"
				if bp.avoids_hazard_channels.has(gch) and not bp.tolerates_hazard_channels.has(gch):
					return true
			if cf.liquid_id != &"" and cf.liquid_depth > 0:
				var lch := &"water" if String(cf.liquid_id).contains("water") else &"contamination"
				if bp.avoids_hazard_channels.has(lch) and not bp.tolerates_hazard_channels.has(lch):
					return true
	return false


static func _find_safer_neighbor(enemy: Actor, grid: GridService, hazards: HazardSystem, bp: BehaviorProfileData) -> Vector2i:
	for n in grid.get_cardinal_neighbors(enemy.grid_pos):
		if grid.is_walkable(n) and grid.get_actor_at(n) == null and not is_cell_hazardous_for(enemy, n, grid, hazards, bp):
			return n
	return enemy.grid_pos


static func _step_away_from(enemy: Actor, threat_pos: Vector2i, grid: GridService, hazards: HazardSystem, bp: BehaviorProfileData) -> Vector2i:
	var best := enemy.grid_pos
	var cur_d := GridService.manhattan(enemy.grid_pos, threat_pos)
	var best_score := cur_d * 10
	for n in grid.get_cardinal_neighbors(enemy.grid_pos):
		if not grid.is_walkable(n) or grid.get_actor_at(n) != null:
			continue
		var d := GridService.manhattan(n, threat_pos)
		var sc := d * 10 - (25 if is_cell_hazardous_for(enemy, n, grid, hazards, bp) else 0)
		if sc > best_score:
			best_score = sc
			best = n
	return best


static func _step_toward_target(enemy: Actor, goal: Vector2i, grid: GridService, hazards: HazardSystem, bp: BehaviorProfileData) -> bool:
	var best := enemy.grid_pos
	var cur_d := GridService.manhattan(enemy.grid_pos, goal)
	var best_score := -cur_d * 10
	for n in grid.get_cardinal_neighbors(enemy.grid_pos):
		if not grid.is_walkable(n) or grid.get_actor_at(n) != null:
			continue
		var d := GridService.manhattan(n, goal)
		var sc := -d * 10 - (20 if is_cell_hazardous_for(enemy, n, grid, hazards, bp) else 0)
		if sc > best_score:
			best_score = sc
			best = n
	if best == enemy.grid_pos:
		return false
	var red := bool(CampaignState.settings.get("reduced_animation", false))
	grid.move_actor(enemy, best)
	enemy.sync_visual_position(true, red)
	return true


static func _step_idle_patrol(enemy: Actor, grid: GridService, hazards: HazardSystem, bp: BehaviorProfileData, now_t: int) -> void:
	var dirs := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	var idx := absi(enemy.entity_id.hash() + now_t / 100) % 4
	var cand: Vector2i = enemy.grid_pos + dirs[idx]
	if grid.is_walkable(cand) and grid.get_actor_at(cand) == null and not is_cell_hazardous_for(enemy, cand, grid, hazards, bp):
		var red := bool(CampaignState.settings.get("reduced_animation", false))
		grid.move_actor(enemy, cand)
		enemy.sync_visual_position(true, red)


static func _find_feared_threat(enemy: Actor, all_actors: Array, player: Actor, grid: GridService, bp: BehaviorProfileData) -> Actor:
	for a_v in all_actors:
		var a := a_v as Actor
		if a == null or a == enemy or a.is_dead or a.is_player:
			continue
		if RelationshipResolver.get_relationship(enemy, a) == &"avoided":
			if grid == null or grid.has_line_of_sight(enemy.grid_pos, a.grid_pos, false):
				return a
	if player != null and not player.is_dead and _avg_integrity_ratio(enemy) <= bp.flee_integrity_threshold:
		return player
	return null


static func _find_visible_prey(enemy: Actor, all_actors: Array, grid: GridService) -> Actor:
	var best: Actor = null
	var best_d := 999
	for a_v in all_actors:
		var a := a_v as Actor
		if a == null or a == enemy or a.is_dead or a.is_player:
			continue
		if RelationshipResolver.get_relationship(enemy, a) == &"prey":
			var d := GridService.manhattan(enemy.grid_pos, a.grid_pos)
			if d <= enemy.get_sight_range() and d < best_d and (grid == null or grid.has_line_of_sight(enemy.grid_pos, a.grid_pos, false)):
				best_d = d
				best = a
	return best


static func _avg_integrity_ratio(actor: Actor) -> float:
	if actor == null or actor.anatomy_state == null or actor.anatomy_state.region_states.is_empty():
		return float(actor.current_hp) / float(maxi(1, actor.max_hp)) if actor != null else 1.0
	var cur := 0
	var mx := 0
	for rs in actor.anatomy_state.region_states.values():
		cur += int((rs as Dictionary).get("integrity", 0))
		mx += int((rs as Dictionary).get("max_integrity", 0))
	return float(cur) / float(maxi(1, mx))
