class_name WorldPersistenceService
extends RefCounted

const WORLD_SCHEMA_VERSION := 2

const PERSISTENT_ANNEX_ROOM_ORDER := [
	"annex_entry",
	"annex_transit",
	"annex_greenhouse_a",
	"annex_flooded_utility",
	"annex_incubation_a",
	"annex_storage_a",
	"annex_research",
	"annex_central",
]

const SPECIES_PREFIX := {
	"spore_crawler": "SC",
	"needleback": "NB",
	"gloam_leech": "GL",
	"security_drone": "DR",
}


static func get_world_state() -> Dictionary:
	ensure_initialized()
	return CampaignState.persistent_world_dict


static func ensure_initialized(seed_override: int = -1) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var wd: Dictionary = CampaignState.persistent_world_dict
	if wd.is_empty() or (wd.get("rooms", {}) as Dictionary).is_empty():
		var use_seed := seed_override if seed_override > 0 else (CampaignState.fixed_debug_seed if CampaignState.fixed_debug_seed > 0 else 14042)
		CampaignState.persistent_world_dict = create_initial_world_state(use_seed)
		return CampaignState.persistent_world_dict
	var old_ver := int(wd.get("schema_version", 1))
	if old_ver < WORLD_SCHEMA_VERSION:
		migrate_world_schema(wd, old_ver)
	_validate_references(CampaignState.persistent_world_dict)
	return CampaignState.persistent_world_dict


static func migrate_world_schema(wd: Dictionary, from_ver: int) -> void:
	# Non-destructive v1 -> v2 migration preserving identities, mutations, injuries, and corpses
	RobotRetrievalService.ensure_retrieval_state(wd)
	var rooms: Dictionary = wd.get("rooms", {})
	for rid in rooms.keys():
		var r: Dictionary = rooms[rid]
		if not r.has("environment_channels") or (r["environment_channels"] as Dictionary).is_empty():
			var hp := ContentRegistry.get_habitat_profile(StringName(String(rid)))
			var tmp_r := RoomData.new()
			tmp_r.role = hp.role if hp != null else StringName(String(r.get("role", "")))
			RoomGeometryGenerator.ensure_environment_channels(tmp_r)
			r["environment_channels"] = tmp_r.environment_channels.duplicate(true)
	wd["schema_version"] = WORLD_SCHEMA_VERSION
	wd["migrated_from_version"] = from_ver


static func reset_world_to_baseline(seed_val: int = 14042) -> Dictionary:
	ContentRegistry.ensure_loaded()
	CampaignState.persistent_world_dict = create_initial_world_state(seed_val)
	return CampaignState.persistent_world_dict


static func create_initial_world_state(world_seed: int = 14042) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var rooms: Dictionary = {}
	for rid in PERSISTENT_ANNEX_ROOM_ORDER:
		var hp := ContentRegistry.get_habitat_profile(StringName(rid))
		var conns: Array[String] = []
		if hp != null:
			for c in hp.connected_room_ids:
				conns.append(String(c))
		rooms[rid] = {
			"room_id": rid,
			"display_name": hp.display_name if hp != null else rid.replace("_", " ").capitalize(),
			"role": String(hp.role) if hp != null else "",
			"connected_room_ids": conns,
			"fungal_food": hp.initial_fungal_food if hp != null else 8.0,
			"organic_matter": hp.initial_organic_matter if hp != null else 3.0,
			"disturbance": hp.base_disturbance if hp != null else 0.1,
			"visited": (rid == "annex_entry"),
			"last_visited_day": 1 if rid == "annex_entry" else 0,
			"last_simulated_day": 1,
			"change_cues": [],
			"recent_events": [],
			"baseline_snapshot_pop": {},
		}

	var world := {
		"schema_version": WORLD_SCHEMA_VERSION,
		"world_seed": world_seed,
		"world_day": 1,
		"next_ind_seq": 1,
		"next_corpse_seq": 1,
		"next_event_seq": 1,
		"last_death_advance_stamp": "",
		"active_room_ids": [],
		"rooms": rooms,
		"individuals": {},
		"corpses": {},
		"world_events": [],
		"last_advance_summary": {},
	}

	# Authored starter Annex ecosystem across the 8 rooms
	var starter_plan := [
		["annex_transit", "spore_crawler", "adult", 14, []],
		["annex_greenhouse_a", "spore_crawler", "adult", 18, ["mut_efficient_grazer"]],
		["annex_greenhouse_a", "spore_crawler", "adult", 15, []],
		["annex_greenhouse_a", "spore_crawler", "adult", 12, ["mut_reinforced_plates"]],
		["annex_greenhouse_a", "spore_crawler", "juvenile", 2, []],
		["annex_greenhouse_a", "gloam_leech", "adult", 10, []],
		["annex_flooded_utility", "gloam_leech", "adult", 12, ["mut_strong_scavenger"]],
		["annex_flooded_utility", "gloam_leech", "adult", 9, []],
		["annex_flooded_utility", "gloam_leech", "juvenile", 2, []],
		["annex_incubation_a", "needleback", "adult", 20, ["mut_expanded_sensory"]],
		["annex_incubation_a", "needleback", "adult", 17, []],
		["annex_incubation_a", "spore_crawler", "adult", 11, []],
		["annex_storage_a", "security_drone", "adult", 100, []],
		["annex_storage_a", "security_drone", "adult", 100, []],
		["annex_research", "spore_crawler", "adult", 13, []],
		["annex_research", "gloam_leech", "adult", 11, ["mut_resistant_outer_tissue"]],
		["annex_research", "security_drone", "adult", 100, []],
		["annex_central", "spore_crawler", "adult", 20, []],
		["annex_central", "spore_crawler", "adult", 16, []],
		["annex_central", "spore_crawler", "juvenile", 3, []],
		["annex_central", "needleback", "adult", 24, ["mut_enlarged_secretion_sac"]],
		["annex_central", "security_drone", "adult", 100, []],
	]

	for entry in starter_plan:
		spawn_individual(
			world,
			String(entry[1]),
			String(entry[0]),
			String(entry[2]),
			int(entry[3]),
			entry[4],
			[],
			1
		)

	# Baseline corpse sample in Drainage Chamber to anchor initial scavenging
	var seed_corpse := CorpseLifecycleService.create_corpse_from_individual(
		allocate_corpse_id(world),
		{
			"individual_id": "SC-0000",
			"species_id": "spore_crawler",
			"room_id": "annex_flooded_utility",
			"mutation_ids": [],
			"anatomy_dict": {},
		},
		1,
		"Predation remnant",
		Vector2i(-1, -1)
	)
	world["corpses"][seed_corpse["corpse_id"]] = seed_corpse

	RobotRetrievalService.ensure_retrieval_state(world)
	for rid in rooms.keys():
		rooms[rid]["baseline_snapshot_pop"] = get_room_species_counts(world, rid)
	return world


static func allocate_individual_id(world: Dictionary, species_id: String) -> String:
	var seq := int(world.get("next_ind_seq", 1))
	world["next_ind_seq"] = seq + 1
	var pfx := String(SPECIES_PREFIX.get(species_id, "ORG"))
	return "%s-%04d" % [pfx, seq]


static func allocate_corpse_id(world: Dictionary) -> String:
	var seq := int(world.get("next_corpse_seq", 1))
	world["next_corpse_seq"] = seq + 1
	return "CORPSE-%04d" % seq


static func spawn_individual(
	world: Dictionary,
	species_id: String,
	room_id: String,
	life_stage: String = "adult",
	age_days: int = 10,
	mutation_ids: Array = [],
	parent_ids: Array = [],
	created_day: int = -1,
	grid_pos: Vector2i = Vector2i(-1, -1)
) -> Dictionary:
	var cur_day := created_day if created_day >= 0 else int(world.get("world_day", 1))
	var iid := allocate_individual_id(world, species_id)
	var world_seed := int(world.get("world_seed", 14042))
	var sp_def := ContentRegistry.get_species_ecology(StringName(species_id))
	var mut_list: Array[String] = []
	for m in mutation_ids:
		mut_list.append(String(m))

	var anat_id := sp_def.anatomy_id if sp_def != null else &"anatomy_spore_crawler"
	var anat_def := ContentRegistry.get_anatomy(anat_id)
	var anat_dict := AnatomyState.create_from_definition(anat_def).to_dict() if anat_def != null else {}
	var var_traits: Array[String] = []
	for mid in mut_list:
		var em := ContentRegistry.get_eco_mutation(StringName(mid))
		if em != null and em.variation_trait_id != &"":
			var_traits.append(String(em.variation_trait_id))
	if not anat_dict.is_empty():
		anat_dict["applied_traits"] = var_traits

	var rec := {
		"individual_id": iid,
		"species_id": species_id,
		"parent_ids": parent_ids.duplicate(),
		"room_id": room_id,
		"grid_pos": [grid_pos.x, grid_pos.y],
		"life_stage": life_stage,
		"age_days": age_days,
		"condition_state": "healthy",
		"anatomy_dict": anat_dict,
		"mutation_ids": mut_list,
		"mutation_seed": EcoRng.seed_for(world_seed, cur_day, "ind_mut", iid),
		"hunger": 1.0,
		"last_reproduced_day": 0,
		"preservation_state": "wild", # wild | preserved
		"alive": true,
		"death_cause": "",
		"created_day": cur_day,
		"last_simulated_day": cur_day,
		"observed_by_player": false,
		"history": [],
	}
	var hp := ContentRegistry.get_habitat_profile(StringName(room_id))
	var rname := hp.display_name if hp != null else room_id
	IndividualHistoryService.record_event(rec, cur_day, "born", ("Born" if age_days == 0 else "Present") + " in %s" % rname)
	for mid in mut_list:
		var em := ContentRegistry.get_eco_mutation(StringName(mid))
		IndividualHistoryService.record_event(rec, cur_day, "mutation", "Trait: %s" % (em.display_name if em != null else mid))
	world["individuals"][iid] = rec
	return rec


static func get_living_individuals_in_room(world: Dictionary, room_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var inds: Dictionary = world.get("individuals", {})
	var keys := inds.keys()
	keys.sort()
	for k in keys:
		var ind: Dictionary = inds[k]
		if bool(ind.get("alive", true)) and String(ind.get("room_id", "")) == room_id:
			out.append(ind)
	return out


static func get_corpses_in_room(world: Dictionary, room_id: String, include_decayed: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var corpses: Dictionary = world.get("corpses", {})
	var keys := corpses.keys()
	keys.sort()
	for k in keys:
		var cp: Dictionary = corpses[k]
		if String(cp.get("room_id", "")) == room_id:
			if include_decayed or String(cp.get("corpse_stage", "fresh")) != "decayed":
				out.append(cp)
	return out


static func get_room_species_counts(world: Dictionary, room_id: String) -> Dictionary:
	var counts: Dictionary = {}
	for ind in get_living_individuals_in_room(world, room_id):
		var sp := String(ind.get("species_id", ""))
		counts[sp] = int(counts.get(sp, 0)) + 1
	return counts


static func get_total_species_count(world: Dictionary, species_id: String) -> int:
	var c := 0
	for ind in (world.get("individuals", {}) as Dictionary).values():
		if bool(ind.get("alive", true)) and String(ind.get("species_id", "")) == species_id:
			c += 1
	return c


static func sync_actor_to_individual(actor: Actor, room_id: String) -> void:
	if actor == null or actor.is_player or actor.individual_id == "":
		return
	var world := get_world_state()
	var inds: Dictionary = world.get("individuals", {})
	if not inds.has(actor.individual_id):
		return
	var ind: Dictionary = inds[actor.individual_id]
	if room_id != "":
		ind["room_id"] = room_id
	ind["grid_pos"] = [actor.grid_pos.x, actor.grid_pos.y]
	if actor.anatomy_state != null:
		ind["anatomy_dict"] = actor.anatomy_state.to_dict()
		var ov := actor.get_overall_body_status()
		var tier := String(ov.get("tier", "operational"))
		if tier != "operational" and String(ind.get("condition_state", "healthy")) == "healthy":
			IndividualHistoryService.record_event(ind, int(world.get("world_day", 1)), "injured", "Injured during player encounter")
		ind["condition_state"] = "healthy" if tier == "operational" else "impaired"
		if not bool(ind.get("observed_by_player", false)) and actor.anatomy_state.discovery_tier != "uninspected":
			ind["observed_by_player"] = true
			IndividualHistoryService.record_event(ind, int(world.get("world_day", 1)), "observed", "Observed by player")
	if actor.is_dead:
		ind["alive"] = false
	ind["preservation_state"] = actor.preservation_state


static func apply_individual_to_actor(actor: Actor, ind: Dictionary) -> void:
	if actor == null or ind.is_empty():
		return
	actor.individual_id = String(ind.get("individual_id", ""))
	actor.life_stage = String(ind.get("life_stage", "adult"))
	actor.preservation_state = String(ind.get("preservation_state", "wild"))
	actor.ecosystem_mutation_ids.clear()
	for m in (ind.get("mutation_ids", []) as Array):
		actor.ecosystem_mutation_ids.append(String(m))
	var anat_dict: Dictionary = ind.get("anatomy_dict", {})
	if not anat_dict.is_empty():
		CreatureGenerator.reapply_saved_traits(actor, anat_dict)
	else:
		for m in actor.ecosystem_mutation_ids:
			MutationResolver.apply_mutation_to_actor(actor, StringName(m))
	if actor.life_stage == "juvenile":
		actor.scale = Vector2(0.82, 0.82)
	else:
		actor.scale = Vector2.ONE


static func convert_actor_death_to_corpse(actor: Actor, room_id: String, cause: String, grid_pos: Vector2i) -> Dictionary:
	var world := get_world_state()
	var day := int(world.get("world_day", 1))
	var inds: Dictionary = world.get("individuals", {})
	var ind: Dictionary = {}
	if actor.individual_id != "" and inds.has(actor.individual_id):
		ind = inds[actor.individual_id]
		sync_actor_to_individual(actor, room_id)
		ind["alive"] = false
		ind["death_cause"] = cause if cause != "" else "Player-inflicted anatomical failure"
		IndividualHistoryService.record_event(ind, day, "died", "Died: %s" % String(ind["death_cause"]))
	else:
		var sp_id := String(actor.data.id) if actor.data != null else "spore_crawler"
		ind = {
			"individual_id": actor.entity_id,
			"species_id": sp_id,
			"room_id": room_id,
			"mutation_ids": actor.ecosystem_mutation_ids.duplicate(),
			"anatomy_dict": actor.anatomy_state.to_dict() if actor.anatomy_state != null else {},
		}
	var cid := allocate_corpse_id(world)
	var corpse := CorpseLifecycleService.create_corpse_from_individual(cid, ind, day, cause if cause != "" else "Combat defeat", grid_pos)
	world["corpses"][cid] = corpse
	record_room_disturbance(room_id, 0.16, "Combat death")
	return corpse


static func record_room_disturbance(room_id: String, amount: float, reason: String = "") -> void:
	var world := get_world_state()
	var rooms: Dictionary = world.get("rooms", {})
	if not rooms.has(room_id):
		return
	var r: Dictionary = rooms[room_id]
	r["disturbance"] = clampf(float(r.get("disturbance", 0.1)) + amount, 0.0, 1.0)
	if reason != "" and amount >= 0.12:
		var evs: Array = r.get("recent_events", [])
		evs.append(reason)
		if evs.size() > 6:
			evs.remove_at(0)
		r["recent_events"] = evs


static func mark_room_visited(room_id: String) -> Array[String]:
	var world := get_world_state()
	var rooms: Dictionary = world.get("rooms", {})
	if not rooms.has(room_id):
		return []
	var r: Dictionary = rooms[room_id]
	var cur_day := int(world.get("world_day", 1))
	var was_visited := bool(r.get("visited", false))
	var prev_visit_day := int(r.get("last_visited_day", 0))
	var cues: Array[String] = []
	if was_visited and cur_day > prev_visit_day:
		for c in (r.get("change_cues", []) as Array):
			cues.append(String(c))
		var raw_cues: Array = r.get("change_cues", [])
		raw_cues.clear()
		r["change_cues"] = raw_cues
	r["visited"] = true
	r["last_visited_day"] = cur_day
	return cues


static func toggle_preservation(ind_id: String) -> Dictionary:
	var world := get_world_state()
	var inds: Dictionary = world.get("individuals", {})
	if not inds.has(ind_id):
		return {"ok": false, "reason": "Individual not found."}
	var ind: Dictionary = inds[ind_id]
	var cur := String(ind.get("preservation_state", "wild"))
	var nxt := "preserved" if cur != "preserved" else "wild"
	ind["preservation_state"] = nxt
	var day := int(world.get("world_day", 1))
	IndividualHistoryService.record_event(ind, day, "preservation", "Marked for preservation by player" if nxt == "preserved" else "Preservation mark removed")
	return {"ok": true, "preservation_state": nxt, "individual": ind}


static func set_room_active(room_id: String, active: bool) -> void:
	var world := get_world_state()
	var arr: Array = world.get("active_room_ids", [])
	if active:
		if not arr.has(room_id):
			arr.append(room_id)
	else:
		arr.erase(room_id)
	world["active_room_ids"] = arr


static func _validate_references(world: Dictionary) -> void:
	var rooms: Dictionary = world.get("rooms", {})
	var inds: Dictionary = world.get("individuals", {})
	for iid in inds.keys():
		var ind: Dictionary = inds[iid]
		var rid := String(ind.get("room_id", ""))
		if rid == "" or not rooms.has(rid):
			push_warning("WorldPersistenceService: repaired missing room_id '%s' on individual %s" % [rid, String(iid)])
			ind["room_id"] = "annex_entry"
	var corpses: Dictionary = world.get("corpses", {})
	for cid in corpses.keys():
		var cp: Dictionary = corpses[cid]
		var crid := String(cp.get("room_id", ""))
		if crid == "" or not rooms.has(crid):
			push_warning("WorldPersistenceService: repaired missing room_id '%s' on corpse %s" % [crid, String(cid)])
			cp["room_id"] = "annex_entry"
