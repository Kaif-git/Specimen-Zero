class_name MigrationService
extends RefCounted

const MAX_MIGRATIONS_PER_DAY := 4


static func process_migrations(world: Dictionary, world_day: int, active_rooms_set: Dictionary, day_events: Array[Dictionary]) -> void:
	var world_seed := int(world.get("world_seed", 14042))
	var rooms: Dictionary = world.get("rooms", {})
	var inds: Dictionary = world.get("individuals", {})
	var keys := inds.keys()
	keys.sort()

	var moves_today := 0
	for iid in keys:
		if moves_today >= MAX_MIGRATIONS_PER_DAY:
			break
		var ind: Dictionary = inds[iid]
		if not bool(ind.get("alive", true)):
			continue
		var cur_rid := String(ind.get("room_id", ""))
		if active_rooms_set.has(cur_rid) or not rooms.has(cur_rid):
			continue # Never migrate organisms out of or inside an active tactical room!
		var sp_id := String(ind.get("species_id", ""))
		var sp := ContentRegistry.get_species_ecology(StringName(sp_id))
		if sp == null or sp.category == &"mechanical":
			continue

		var cur_room: Dictionary = rooms[cur_rid]
		var cur_hab := ContentRegistry.get_habitat_profile(StringName(cur_rid))
		var cur_suit := HabitatSuitabilityService.compute_suitability(sp, cur_room, cur_hab, ind)
		var cur_count := _count_species_in_room(world, cur_rid, sp_id)
		var need_score := _room_attraction(world, sp, cur_rid, cur_room, cur_hab, ind, cur_suit, cur_count)

		# Evaluate connected destinations ONLY (never teleport across non-adjacent rooms!)
		var conns: Array = cur_room.get("connected_room_ids", [])
		var best_dest := ""
		var best_score := need_score + 0.14 # hysteresis threshold avoids pointless jitter
		for dest_v in conns:
			var dest_id := String(dest_v)
			if active_rooms_set.has(dest_id) or not rooms.has(dest_id):
				continue
			var dest_room: Dictionary = rooms[dest_id]
			var dest_hab := ContentRegistry.get_habitat_profile(StringName(dest_id))
			var dest_suit := HabitatSuitabilityService.compute_suitability(sp, dest_room, dest_hab, ind)
			if dest_suit < sp.min_suitability_to_thrive and sp.ecological_role != &"predator":
				continue
			var dest_cnt := _count_species_in_room(world, dest_id, sp_id)
			if dest_cnt >= sp.local_preferred_cap + 2:
				continue
			var sc := _room_attraction(world, sp, dest_id, dest_room, dest_hab, ind, dest_suit, dest_cnt)
			if sc > best_score:
				best_score = sc
				best_dest = dest_id

		if best_dest != "":
			var mut_mig := 1.0
			for mv in (ind.get("mutation_ids", []) as Array):
				var em := ContentRegistry.get_eco_mutation(StringName(String(mv)))
				if em != null:
					mut_mig *= em.migration_preference_mult
			var move_prob := clampf(0.28 * mut_mig, 0.10, 0.70)
			if EcoRng.roll_chance(world_seed, world_day, "migration", String(iid), move_prob):
				ind["room_id"] = best_dest
				var from_name := String(cur_room.get("display_name", cur_rid))
				var to_name := String(rooms[best_dest].get("display_name", best_dest))
				IndividualHistoryService.record_event(ind, world_day, "migrated", "Migrated from %s to %s" % [from_name, to_name])
				var dcues: Array = rooms[best_dest].get("change_cues", [])
				if not dcues.has("Fresh tracks cross the corridor."):
					dcues.append("Fresh tracks cross the corridor.")
				rooms[best_dest]["change_cues"] = dcues
				day_events.append({
					"type": "migration",
					"room_id": best_dest,
					"room_name": to_name,
					"text": "%s migrated from %s." % [sp.display_name, from_name],
					"is_preserved": String(ind.get("preservation_state", "wild")) == "preserved",
					"individual_id": String(iid),
				})
				moves_today += 1


static func _room_attraction(
	world: Dictionary,
	sp: SpeciesEcologyData,
	rid: String,
	room_state: Dictionary,
	hab: HabitatProfileData,
	ind: Dictionary,
	suit: float,
	local_count: int
) -> float:
	var score := suit
	if sp.ecological_role == &"grazer":
		score += minf(0.45, float(room_state.get("fungal_food", 0.0)) * 0.025)
	elif sp.ecological_role == &"scavenger":
		var carrion := float(room_state.get("organic_matter", 0.0))
		for cp in WorldPersistenceService.get_corpses_in_room(world, rid, false):
			carrion += float(cp.get("organic_remaining", 0)) * 0.6
		score += minf(0.55, carrion * 0.03)
	elif sp.ecological_role == &"predator":
		var prey := 0
		for other in WorldPersistenceService.get_living_individuals_in_room(world, rid):
			if sp.prey_species_ids.has(StringName(String(other.get("species_id", "")))):
				prey += 1
		score += minf(0.65, float(prey) * 0.22)
		for mv in (ind.get("mutation_ids", []) as Array):
			var em := ContentRegistry.get_eco_mutation(StringName(String(mv)))
			if em != null and prey > 0:
				score += em.prey_attraction_bonus

	if local_count > sp.local_preferred_cap:
		score -= float(local_count - sp.local_preferred_cap) * 0.22
	if hab != null and rid == "annex_entry":
		score -= 0.25
	return score


static func _count_species_in_room(world: Dictionary, room_id: String, sp_id: String) -> int:
	var c := 0
	for ind in WorldPersistenceService.get_living_individuals_in_room(world, room_id):
		if String(ind.get("species_id", "")) == sp_id:
			c += 1
	return c
