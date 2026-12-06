class_name EcosystemSimulationService
extends RefCounted

## Single public deterministic entry point for off-screen world time advancement.


static func advance_world_days(days: int, reason: String = "manual") -> Dictionary:
	if days < 0:
		return {"ok": false, "reason": "Cannot advance negative world days.", "days_advanced": 0, "events": []}
	var world := WorldPersistenceService.get_world_state()
	var start_day := int(world.get("world_day", 1))
	if days == 0:
		return {
			"ok": true,
			"days_advanced": 0,
			"start_day": start_day,
			"end_day": start_day,
			"reason": reason,
			"events": [],
			"summary": WorldSummaryService.build_advance_summary(world, 0, start_day, start_day, reason, [], []),
		}

	var active_rooms_set: Dictionary = {}
	for arid in (world.get("active_room_ids", []) as Array):
		active_rooms_set[String(arid)] = true

	var all_events: Array[Dictionary] = []
	var warnings: Array[String] = []
	var rooms: Dictionary = world.get("rooms", {})
	var room_ids := rooms.keys()
	room_ids.sort()
	var corpses: Dictionary = world.get("corpses", {})
	var corpse_ids := corpses.keys()

	for _step in range(days):
		# Step 1: Advance world day
		var cur_day := int(world.get("world_day", 1)) + 1
		world["world_day"] = cur_day
		var day_events: Array[Dictionary] = []

		# Step 2: Update room resource regeneration & quiet disturbance fade
		for rid in room_ids:
			if active_rooms_set.has(rid):
				continue
			var r: Dictionary = rooms[rid]
			var hp := ContentRegistry.get_habitat_profile(StringName(rid))
			var fcap := hp.fungal_resource_capacity if hp != null else 24.0
			var regen := hp.fungal_regen_per_day if hp != null else 0.8
			r["fungal_food"] = minf(fcap, float(r.get("fungal_food", 0.0)) + regen)
			var base_dist := hp.base_disturbance if hp != null else 0.1
			var cur_dist := float(r.get("disturbance", base_dist))
			if cur_dist > base_dist:
				r["disturbance"] = maxf(base_dist, cur_dist - 0.05)

		# Step 3: Update corpse decomposition stage & passive decay
		corpse_ids = corpses.keys()
		corpse_ids.sort()
		for cid in corpse_ids:
			var cp: Dictionary = corpses[cid]
			var crid := String(cp.get("room_id", ""))
			if active_rooms_set.has(crid):
				continue
			var r_evs: Array[String] = []
			CorpseLifecycleService.advance_corpse_day(cp, cur_day, r_evs)
			for re_txt in r_evs:
				day_events.append({
					"type": "corpse",
					"room_id": crid,
					"room_name": String(rooms.get(crid, {}).get("display_name", crid)),
					"text": re_txt,
				})

		# Steps 4-6: Scavenging, Grazing, Predation in deterministic sorted room order
		for rid in room_ids:
			if active_rooms_set.has(rid):
				continue
			FeedingRelationshipService.process_scavenging(world, rid, cur_day, day_events)
			FeedingRelationshipService.process_grazing(world, rid, cur_day)
			FeedingRelationshipService.process_predation(world, rid, cur_day, day_events)

		# Step 7 & 10: Update hunger, condition, aging, life stage & natural mortality
		PopulationService.update_hunger_aging_and_mortality(world, cur_day, active_rooms_set, day_events)

		# Step 8: Migration between connected rooms
		MigrationService.process_migrations(world, cur_day, active_rooms_set, day_events)

		# Step 9 & 11: Reproduction with cap gating
		PopulationService.process_reproduction(world, cur_day, active_rooms_set, day_events, warnings)

		# Step 11.5: Advance autonomous robot specimen retrieval queue & missions (v1.5 Phase 7)
		RobotRetrievalService.advance_world_retrieval_step(world, cur_day, day_events)

		# Step 12: Mark simulated day per room
		for rid in room_ids:
			if not active_rooms_set.has(rid):
				rooms[rid]["last_simulated_day"] = cur_day

		for ev in day_events:
			all_events.append(ev)

	var end_day := int(world.get("world_day", start_day + days))
	var summary := WorldSummaryService.build_advance_summary(world, days, start_day, end_day, reason, all_events, warnings)
	world["last_advance_summary"] = summary

	var log_ring: Array = world.get("world_events", [])
	for ev in all_events:
		log_ring.append(ev)
	while log_ring.size() > 60:
		log_ring.remove_at(0)
	world["world_events"] = log_ring

	return {
		"ok": true,
		"days_advanced": days,
		"start_day": start_day,
		"end_day": end_day,
		"reason": reason,
		"events": all_events,
		"warnings": warnings,
		"summary": summary,
	}
