class_name FeedingRelationshipService
extends RefCounted

const MAX_PREDATIONS_PER_ROOM_PER_DAY := 1
const MAX_SCAVENGE_UNITS_PER_CORPSE_FEED := 3


static func process_scavenging(world: Dictionary, room_id: String, world_day: int, day_events: Array[Dictionary]) -> void:
	var inds := WorldPersistenceService.get_living_individuals_in_room(world, room_id)
	var corpses := WorldPersistenceService.get_corpses_in_room(world, room_id, false)
	var room_state: Dictionary = world["rooms"][room_id]
	var room_cues: Array = room_state.get("change_cues", [])

	for ind in inds:
		var sp_id := String(ind.get("species_id", ""))
		var sp := ContentRegistry.get_species_ecology(StringName(sp_id))
		if sp == null or sp.category == &"mechanical":
			continue
		if not sp.food_preferences.has(&"organic") and not sp.food_preferences.has(&"corpse"):
			continue
		if sp.ecological_role == &"grazer" and float(room_state.get("fungal_food", 0.0)) >= 2.0 and float(ind.get("hunger", 0.0)) < 4.5:
			continue

		var need := HabitatSuitabilityService.get_effective_food_need(sp, ind)
		var mult := HabitatSuitabilityService.get_scavenge_mult(ind)
		var eaten := 0

		# Prefer scavenging corpses first!
		for cp in corpses:
			if bool(cp.get("preserved", false)):
				continue
			if int(cp.get("organic_remaining", 0)) <= 0:
				continue
			var take := mini(MAX_SCAVENGE_UNITS_PER_CORPSE_FEED, maxi(1, roundi(need * mult)))
			var got := CorpseLifecycleService.scavenge_corpse(cp, take)
			if got > 0:
				eaten += got
				if not room_cues.has("Remains have been disturbed."):
					room_cues.append("Remains have been disturbed.")
				day_events.append({
					"type": "scavenge",
					"room_id": room_id,
					"room_name": String(room_state.get("display_name", room_id)),
					"text": "%s scavenged %s remains." % [sp.display_name, String(cp.get("species_name", "corpse"))],
				})
				break

		# Fall back to ambient organic matter pool in the room
		if eaten == 0:
			var amb := float(room_state.get("organic_matter", 0.0))
			var consume := minf(amb, need)
			if consume > 0.05:
				room_state["organic_matter"] = maxf(0.0, amb - consume)
				eaten = 1

		if eaten > 0:
			ind["hunger"] = maxf(0.0, float(ind.get("hunger", 0.0)) - need * 1.45 * mult)
	room_state["change_cues"] = room_cues


static func process_grazing(world: Dictionary, room_id: String, _world_day: int) -> void:
	var inds := WorldPersistenceService.get_living_individuals_in_room(world, room_id)
	var room_state: Dictionary = world["rooms"][room_id]
	var fungal := float(room_state.get("fungal_food", 0.0))

	for ind in inds:
		var sp_id := String(ind.get("species_id", ""))
		var sp := ContentRegistry.get_species_ecology(StringName(sp_id))
		if sp == null or sp.ecological_role != &"grazer":
			continue
		var need := HabitatSuitabilityService.get_effective_food_need(sp, ind)
		if fungal >= need:
			fungal -= need
			ind["hunger"] = maxf(0.0, float(ind.get("hunger", 0.0)) - 1.2)
		elif fungal > 0.2:
			var frac := fungal / need
			fungal = 0.0
			ind["hunger"] = maxf(0.0, float(ind.get("hunger", 0.0)) - 0.6 * frac)

	room_state["fungal_food"] = fungal


static func process_predation(world: Dictionary, room_id: String, world_day: int, day_events: Array[Dictionary]) -> void:
	var world_seed := int(world.get("world_seed", 14042))
	var inds := WorldPersistenceService.get_living_individuals_in_room(world, room_id)
	var room_state: Dictionary = world["rooms"][room_id]
	var predators: Array[Dictionary] = []
	var prey_pool: Array[Dictionary] = []

	for ind in inds:
		var sp := ContentRegistry.get_species_ecology(StringName(String(ind.get("species_id", ""))))
		if sp == null:
			continue
		if sp.ecological_role == &"predator":
			predators.append(ind)
		elif sp.species_id in [&"spore_crawler", &"gloam_leech"]:
			prey_pool.append(ind)

	if predators.is_empty() or prey_pool.is_empty():
		return

	var kills_today := 0
	for pred in predators:
		if kills_today >= MAX_PREDATIONS_PER_ROOM_PER_DAY or prey_pool.is_empty():
			break
		if float(pred.get("hunger", 0.0)) < 1.8:
			continue
		var pred_sp := ContentRegistry.get_species_ecology(StringName(String(pred.get("species_id", ""))))
		# Pick preferred vulnerable prey deterministically (injured/juvenile > crawler > leech)
		var target_idx := 0
		var best_score := -999.0
		for i in range(prey_pool.size()):
			var pr := prey_pool[i]
			if pred_sp != null and not pred_sp.prey_species_ids.has(StringName(String(pr.get("species_id", "")))):
				continue
			var s := 1.0
			if String(pr.get("condition_state", "healthy")) != "healthy":
				s += 2.0
			if String(pr.get("life_stage", "adult")) == "juvenile":
				s += 1.0
			if String(pr.get("species_id", "")) == "spore_crawler":
				s += 0.5
			if s > best_score:
				best_score = s
				target_idx = i
		if best_score < 0.0:
			continue
		var victim: Dictionary = prey_pool[target_idx]
		var prob := 0.36
		if String(victim.get("condition_state", "healthy")) != "healthy":
			prob += 0.22
		if String(pred.get("condition_state", "healthy")) != "healthy":
			prob -= 0.14
		if EcoRng.roll_chance(world_seed, world_day, "predation", "%s_%s" % [String(pred["individual_id"]), String(victim["individual_id"])], clampf(prob, 0.12, 0.72)):
			prey_pool.remove_at(target_idx)
			kills_today += 1
			victim["alive"] = false
			victim["death_cause"] = "predation"
			var vname := String(victim.get("species_id", "prey")).replace("_", " ").capitalize()
			var pname := String(pred.get("species_id", "predator")).replace("_", " ").capitalize()
			IndividualHistoryService.record_event(victim, world_day, "died", "Killed by %s in %s" % [pname, String(room_state.get("display_name", room_id))])
			var cid := WorldPersistenceService.allocate_corpse_id(world)
			var cp := CorpseLifecycleService.create_corpse_from_individual(cid, victim, world_day, "predation", Vector2i(-1, -1))
			# Predator consumes a fresh portion immediately
			CorpseLifecycleService.scavenge_corpse(cp, 3)
			world["corpses"][cid] = cp
			pred["hunger"] = 0.0
			var cues: Array = room_state.get("change_cues", [])
			if not cues.has("The room has changed while you were away."):
				cues.append("The room has changed while you were away.")
			room_state["change_cues"] = cues
			day_events.append({
				"type": "predation",
				"room_id": room_id,
				"room_name": String(room_state.get("display_name", room_id)),
				"text": "A %s preyed on a %s." % [pname, vname],
			})
