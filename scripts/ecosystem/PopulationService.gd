class_name PopulationService
extends RefCounted

const MAX_REPRODUCTIONS_PER_ROOM_PER_DAY := 1


static func update_hunger_aging_and_mortality(world: Dictionary, world_day: int, active_rooms_set: Dictionary, day_events: Array[Dictionary]) -> void:
	var world_seed := int(world.get("world_seed", 14042))
	var rooms: Dictionary = world.get("rooms", {})
	var inds: Dictionary = world.get("individuals", {})
	var keys := inds.keys()
	keys.sort()

	for iid in keys:
		var ind: Dictionary = inds[iid]
		if not bool(ind.get("alive", true)):
			continue
		var rid := String(ind.get("room_id", ""))
		if active_rooms_set.has(rid):
			continue
		var sp_id := String(ind.get("species_id", ""))
		var sp := ContentRegistry.get_species_ecology(StringName(sp_id))
		if sp == null or sp.category == &"mechanical":
			ind["last_simulated_day"] = world_day
			continue

		# 1) Hunger drift + natural recovery if well-fed
		var need := HabitatSuitabilityService.get_effective_food_need(sp, ind)
		var hunger := minf(sp.max_hunger, float(ind.get("hunger", 0.0)) + need * 0.55)
		ind["hunger"] = hunger

		var room_state: Dictionary = rooms.get(rid, {})
		var hab := ContentRegistry.get_habitat_profile(StringName(rid))
		var suit := HabitatSuitabilityService.compute_suitability(sp, room_state, hab, ind)

		var cond := String(ind.get("condition_state", "healthy"))
		if hunger >= sp.starvation_mortality_threshold * 0.72:
			ind["condition_state"] = "starving"
		elif hunger <= 2.0 and suit >= 0.45 and cond == "starving":
			ind["condition_state"] = "recovering"
		elif cond == "recovering" and hunger <= 1.5:
			ind["condition_state"] = "healthy"

		# 2) Age & life stage transition
		var age := int(ind.get("age_days", 0)) + 1
		ind["age_days"] = age
		var prev_stage := String(ind.get("life_stage", "adult"))
		var new_stage := "juvenile"
		if age >= sp.old_age_days:
			new_stage = "old"
		elif age >= sp.juvenile_age_days:
			new_stage = "adult"
		if new_stage != prev_stage:
			ind["life_stage"] = new_stage
			if prev_stage == "juvenile" and new_stage == "adult":
				IndividualHistoryService.record_event(ind, world_day, "grown", "Grew to Adult")
				day_events.append({
					"type": "growth",
					"room_id": rid,
					"room_name": String(room_state.get("display_name", rid)),
					"text": "A %s juvenile matured to adult." % sp.display_name,
				})

		# 3) Natural mortality (starvation, unsuitable habitat, old age) — bounded & causal!
		var res_bonus := 0.0
		for mv in (ind.get("mutation_ids", []) as Array):
			var em := ContentRegistry.get_eco_mutation(StringName(String(mv)))
			if em != null:
				res_bonus += em.resilience_bonus

		var death_cause := ""
		var die_prob := 0.0
		if hunger >= sp.starvation_mortality_threshold:
			death_cause = "starvation"
			die_prob = 0.24 - res_bonus * 0.5
		elif age >= sp.max_lifespan_days:
			death_cause = "old age"
			die_prob = 0.25
		elif suit < sp.min_suitability_to_thrive * 0.70 and new_stage == "juvenile":
			death_cause = "unsuitable habitat"
			die_prob = 0.14 - res_bonus * 0.4

		if death_cause != "" and EcoRng.roll_chance(world_seed, world_day, "mortality", String(iid), clampf(die_prob, 0.04, 0.45)):
			ind["alive"] = false
			ind["death_cause"] = death_cause
			IndividualHistoryService.record_event(ind, world_day, "died", "Died from %s" % death_cause)
			if sp.leaves_corpse:
				var cid := WorldPersistenceService.allocate_corpse_id(world)
				world["corpses"][cid] = CorpseLifecycleService.create_corpse_from_individual(cid, ind, world_day, death_cause, Vector2i(-1, -1))
			day_events.append({
				"type": "death",
				"room_id": rid,
				"room_name": String(room_state.get("display_name", rid)),
				"text": "A %s died of %s." % [sp.display_name, death_cause],
				"is_preserved": String(ind.get("preservation_state", "wild")) == "preserved",
				"individual_id": String(iid),
			})
		ind["last_simulated_day"] = world_day


static func process_reproduction(world: Dictionary, world_day: int, active_rooms_set: Dictionary, day_events: Array[Dictionary], warnings: Array[String]) -> void:
	var world_seed := int(world.get("world_seed", 14042))
	var rooms: Dictionary = world.get("rooms", {})
	var room_ids := rooms.keys()
	room_ids.sort()

	for rid in room_ids:
		if active_rooms_set.has(rid):
			continue
		var room_state: Dictionary = rooms[rid]
		var hab := ContentRegistry.get_habitat_profile(StringName(rid))
		var inds := WorldPersistenceService.get_living_individuals_in_room(world, rid)
		var births_in_room := 0

		# Group living adults per species deterministically
		var by_species: Dictionary = {}
		for ind in inds:
			var sp_id := String(ind.get("species_id", ""))
			if not by_species.has(sp_id):
				by_species[sp_id] = []
			by_species[sp_id].append(ind)

		var sp_keys := by_species.keys()
		sp_keys.sort()
		for sp_id in sp_keys:
			if births_in_room >= MAX_REPRODUCTIONS_PER_ROOM_PER_DAY:
				break
			var sp := ContentRegistry.get_species_ecology(StringName(sp_id))
			if sp == null or not sp.can_reproduce or sp.category == &"mechanical":
				continue
			var total_pop := WorldPersistenceService.get_total_species_count(world, sp_id)
			if total_pop >= sp.regional_cap:
				var w := "Population cap reached for %s (%d/%d)." % [sp.display_name, total_pop, sp.regional_cap]
				if not warnings.has(w):
					warnings.append(w)
				continue
			var local_list: Array = by_species[sp_id]
			if local_list.size() >= sp.local_preferred_cap:
				continue

			var breeder: Dictionary = {}
			for cand in local_list:
				if String(cand.get("life_stage", "adult")) == "adult" and float(cand.get("hunger", 0.0)) <= 4.5:
					var last_r := int(cand.get("last_reproduced_day", 0))
					if world_day - last_r >= sp.reproduction_interval_days:
						breeder = cand
						break
			if breeder.is_empty():
				continue

			var suit := HabitatSuitabilityService.compute_suitability(sp, room_state, hab, breeder)
			if suit < sp.reproduction_min_suitability:
				continue
			var food_avail := float(room_state.get("fungal_food", 0.0)) if sp.ecological_role == &"grazer" else float(room_state.get("organic_matter", 0.0))
			if sp.ecological_role == &"predator":
				food_avail = float(WorldPersistenceService.get_living_individuals_in_room(world, rid).size())
			if food_avail < sp.reproduction_min_food:
				continue

			if not EcoRng.roll_chance(world_seed, world_day, "reproduce", "%s_%s" % [rid, sp_id], sp.reproduction_prob):
				continue

			var muts := _roll_offspring_mutations(sp, breeder, world_seed, world_day)
			var child := WorldPersistenceService.spawn_individual(
				world,
				sp_id,
				rid,
				"juvenile",
				0,
				muts,
				[String(breeder.get("individual_id", ""))],
				world_day
			)
			breeder["last_reproduced_day"] = world_day
			births_in_room += 1
			var cues: Array = room_state.get("change_cues", [])
			if not cues.has("A new juvenile population is present."):
				cues.append("A new juvenile population is present.")
			room_state["change_cues"] = cues
			day_events.append({
				"type": "birth",
				"room_id": rid,
				"room_name": String(room_state.get("display_name", rid)),
				"text": "+1 %s juvenile appeared%s." % [sp.display_name, (" (mutated)" if not muts.is_empty() else "")],
				"individual_id": String(child.get("individual_id", "")),
			})


static func _roll_offspring_mutations(sp: SpeciesEcologyData, parent: Dictionary, world_seed: int, world_day: int) -> Array[String]:
	var out: Array[String] = []
	var parent_id := String(parent.get("individual_id", ""))
	var parent_muts: Array = parent.get("mutation_ids", [])
	# Optional inheritance of one parent mutation
	if not parent_muts.is_empty() and EcoRng.roll_chance(world_seed, world_day, "inherit_mut", parent_id, sp.inherit_mutation_prob):
		var pick := EcoRng.roll_int(world_seed, world_day, "inherit_pick", parent_id, 0, parent_muts.size() - 1)
		out.append(String(parent_muts[pick]))

	# Small chance of novel species-allowed mutation (max 2)
	if out.size() < 2 and not sp.allowed_mutation_ids.is_empty():
		if EcoRng.roll_chance(world_seed, world_day, "new_mut", parent_id, sp.mutation_chance):
			var idx := EcoRng.roll_int(world_seed, world_day, "new_mut_pick", parent_id, 0, sp.allowed_mutation_ids.size() - 1)
			var cand := String(sp.allowed_mutation_ids[idx])
			if not out.has(cand):
				out.append(cand)
	return out
