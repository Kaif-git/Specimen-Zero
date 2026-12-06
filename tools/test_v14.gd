extends Node

var _passed := 0
var _failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _ready() -> void:
	SaveManager._save_disabled_for_tests = true
	ContentRegistry.ensure_loaded()
	ShortcutRegistry.ensure_input_map()

	_test_v14_data_and_persistence()
	_test_v14_corpse_lifecycle_and_harvesting()
	_test_v14_population_simulation_and_ecology()
	_test_v14_death_30_days_and_no_double_advance()
	_test_v14_preservation_and_inspection()
	_test_v14_determinism_and_active_room_isolation()

	print("==================================================")
	print("V14 VERIFICATION COMPLETE: %d passed, %d failed" % [_passed, _failed])
	print("==================================================")
	get_tree().quit(0 if _failed == 0 else 1)


func _test_v14_data_and_persistence() -> void:
	_assert(ContentRegistry.validation_errors.is_empty(),
		"ContentRegistry loads v1.4 assets cleanly (errors: %s)" % ", ".join(ContentRegistry.validation_errors))
	_assert(ContentRegistry.get_all_species_ecology().size() >= 4 and ContentRegistry.get_all_habitat_profiles().size() == 8,
		"Loaded 4 SpeciesEcologyData and 8 HabitatProfileData definitions")
	_assert(ContentRegistry.get_actor(&"needleback") != null and ContentRegistry.get_actor(&"gloam_leech") != null,
		"Needleback and Gloam Leech ActorData definitions present")

	CampaignState.reset_to_new_campaign()
	WorldPersistenceService.ensure_initialized(24014)

	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc1 := d_scene.instantiate() as DungeonController
	add_child(dc1)
	_assert(dc1.active_rooms.size() == 8, "Persistent Annex loads exact 8 connected rooms (%d)" % dc1.active_rooms.size())

	var target_crawler: Actor = null
	var target_kill: Actor = null
	for en in dc1.enemies:
		if is_instance_valid(en) and en.data.id == &"spore_crawler":
			if target_crawler == null:
				target_crawler = en
			elif target_kill == null:
				target_kill = en
	_assert(target_crawler != null and target_crawler.individual_id != "",
		"Spawned persistent creature retains stable individual_id (%s)" % (target_crawler.individual_id if target_crawler != null else "none"))

	var tracked_id := target_crawler.individual_id
	var kill_id := target_kill.individual_id if target_kill != null else ""
	target_crawler.anatomy_state.damage_region("forelimbs", 14, &"blunt", true, false)
	dc1.sync_persistent_world_state()

	# Kill one creature via RemainsService conversion -> no silent respawn on re-entry
	if target_kill != null:
		dc1.combat_resolver.apply_damage(target_kill, 200, "Execution", "player", "Player", &"pierce", dc1.player.grid_pos, "mycelium_core", 1.0)
	var alive_count_after_kill := 0
	for en in dc1.enemies:
		if is_instance_valid(en) and not en.is_dead:
			alive_count_after_kill += 1

	var saved := CampaignState.to_save_dict()
	dc1.queue_free()

	# Reload save -> verify zero encounter reset, same individual_id & preserved injury
	CampaignState.reset_to_new_campaign()
	CampaignState.from_save_dict(saved)
	var dc2 := d_scene.instantiate() as DungeonController
	add_child(dc2)
	var found_injured: Actor = null
	var found_killed_alive := false
	for en in dc2.enemies:
		if is_instance_valid(en):
			if en.individual_id == tracked_id:
				found_injured = en
			if kill_id != "" and en.individual_id == kill_id:
				found_killed_alive = true
	_assert(found_injured != null and int(found_injured.anatomy_state.get_region("forelimbs").get("integrity", 18)) < 18,
		"Injured surviving creature retains ID (%s) and injuries across save/load & room re-entry" % tracked_id)
	_assert(not found_killed_alive and dc2.enemies.size() == alive_count_after_kill,
		"Killed creature is NOT respawned on return (%d living enemies vs %d)" % [dc2.enemies.size(), alive_count_after_kill])
	dc2.queue_free()


func _test_v14_corpse_lifecycle_and_harvesting() -> void:
	CampaignState.reset_to_new_campaign()
	var world := WorldPersistenceService.reset_world_to_baseline(30001)
	var inds := WorldPersistenceService.get_living_individuals_in_room(world, "annex_greenhouse_a")
	# Pick a Spore Crawler (has both fungal material & dense structural plates) so we can verify intermediate decomposition AND single-harvest
	var victim := {}
	for cand in inds:
		if String(cand.get("species_id", "")) == "spore_crawler":
			victim = cand
			break
	var vic_id := String(victim["individual_id"])
	victim["alive"] = false
	var cid := WorldPersistenceService.allocate_corpse_id(world)
	var corpse := CorpseLifecycleService.create_corpse_from_individual(cid, victim, 1, "Player slash", Vector2i(3, 3))
	world["corpses"][cid] = corpse

	_assert(String(corpse["individual_id"]) == vic_id and String(corpse["corpse_stage"]) == "fresh",
		"Corpse record links former individual (%s) and death cause starting Fresh" % vic_id)

	# Advance 4 days -> corpse decomposes & scavenged by room's gloam_leech
	EcosystemSimulationService.advance_world_days(4, "corpse_test")
	var updated_corpse: Dictionary = world["corpses"][cid]
	_assert(String(updated_corpse["corpse_stage"]) in ["decomposing", "partially_consumed", "hardened"],
		"Advancing 4 days changes corpse stage causally (%s)" % String(updated_corpse["corpse_stage"]))
	_assert(int(updated_corpse["organic_remaining"]) < int(updated_corpse["organic_max"]),
		"Decomposition & scavenger feeding reduce corpse organic reserves (%d/%d)" % [
			int(updated_corpse["organic_remaining"]), int(updated_corpse["organic_max"])
		])

	# Harvest material once cleanly & block duplicate harvest
	var h1 := CorpseLifecycleService.harvest_material(updated_corpse, false)
	var h2 := CorpseLifecycleService.harvest_material(updated_corpse, false)
	_assert(bool(h1.get("ok", false)) and not bool(h2.get("ok", false)),
		"Corpse material harvest succeeds once and rejects duplicate harvesting")


func _test_v14_population_simulation_and_ecology() -> void:
	CampaignState.reset_to_new_campaign()
	var world := WorldPersistenceService.reset_world_to_baseline(40009)
	var start_drones := WorldPersistenceService.get_total_species_count(world, "security_drone")
	var initial_crawlers := WorldPersistenceService.get_total_species_count(world, "spore_crawler")

	var adv := EcosystemSimulationService.advance_world_days(30, "ecology_test")
	_assert(bool(adv.get("ok", false)) and int(adv.get("days_advanced", 0)) == 30,
		"EcosystemSimulationService advances 30 days cleanly")

	var end_drones := WorldPersistenceService.get_total_species_count(world, "security_drone")
	_assert(end_drones == start_drones,
		"Mechanical Security Drones do not reproduce or perish to biological starvation (%d == %d)" % [end_drones, start_drones])

	var crawlers_end := WorldPersistenceService.get_total_species_count(world, "spore_crawler")
	var nb_end := WorldPersistenceService.get_total_species_count(world, "needleback")
	var gl_end := WorldPersistenceService.get_total_species_count(world, "gloam_leech")
	_assert(crawlers_end <= 30 and nb_end <= 10 and gl_end <= 16,
		"Populations stay within regional caps (SC:%d/30 NB:%d/10 GL:%d/16)" % [crawlers_end, nb_end, gl_end])

	var had_events := (adv.get("events", []) as Array).size() > 0
	_assert(had_events and (crawlers_end != initial_crawlers or (world.get("corpses", {}) as Dictionary).size() >= 1),
		"30-day advance yields real biological activity (%d events logged)" % (adv.get("events", []) as Array).size())


func _test_v14_death_30_days_and_no_double_advance() -> void:
	CampaignState.reset_to_new_campaign()
	var world := WorldPersistenceService.ensure_initialized(50505)
	CampaignState.begin_expedition()
	var day0 := int(world.get("world_day", 1))

	# Abort / pause exit (player_died = false) must NOT advance 30 days
	CampaignState.complete_expedition(false, false)
	_assert(int(CampaignState.persistent_world_dict.get("world_day", 1)) == day0,
		"Non-death expedition abort advances 0 world days")

	# Confirmed player death (player_died = true) advances world by exact 30 days
	CampaignState.begin_expedition()
	var sum_death := CampaignState.complete_expedition(false, true)
	_assert(int(CampaignState.persistent_world_dict.get("world_day", 1)) == day0 + 30,
		"Confirmed player death advances world by exact 30 days (%d -> %d)" % [day0, int(CampaignState.persistent_world_dict.get("world_day", 1))])
	_assert(not (sum_death.get("world_advance_summary", {}) as Dictionary).is_empty(),
		"Death debrief includes 30-day world_advance_summary report")


func _test_v14_preservation_and_inspection() -> void:
	CampaignState.reset_to_new_campaign()
	var world := WorldPersistenceService.reset_world_to_baseline(60006)
	var inds := WorldPersistenceService.get_living_individuals_in_room(world, "annex_greenhouse_a")
	var target_id := String(inds[0]["individual_id"])

	var t_on := WorldPersistenceService.toggle_preservation(target_id)
	_assert(bool(t_on.get("ok", false)) and String(t_on.get("preservation_state", "")) == "preserved",
		"Individual %s marked preserved cleanly" % target_id)

	EcosystemSimulationService.advance_world_days(10, "preserve_check")
	var preserved_rec: Dictionary = CampaignState.persistent_world_dict["individuals"][target_id]
	var hist_str := IndividualHistoryService.build_arrow_summary(preserved_rec)
	_assert("preservation" in hist_str.to_lower() or "Marked for preservation" in hist_str,
		"Preserved individual identity & preservation record persist across world advance")


func _test_v14_determinism_and_active_room_isolation() -> void:
	CampaignState.reset_to_new_campaign()
	var w1 := WorldPersistenceService.reset_world_to_baseline(77777)
	EcosystemSimulationService.advance_world_days(30, "det_a")
	var snap1 := JSON.stringify(w1)

	CampaignState.reset_to_new_campaign()
	var w2 := WorldPersistenceService.reset_world_to_baseline(77777)
	EcosystemSimulationService.advance_world_days(30, "det_a")
	var snap2 := JSON.stringify(w2)

	_assert(snap1 == snap2, "Identical saved state + seed + 30 days produces byte-identical deterministic simulation")

	# Active room exclusion guarantees off-screen sim NEVER touches currently loaded tactical room
	CampaignState.reset_to_new_campaign()
	var w3 := WorldPersistenceService.reset_world_to_baseline(77777)
	var pre_food := float(w3["rooms"]["annex_greenhouse_a"]["fungal_food"])
	WorldPersistenceService.set_room_active("annex_greenhouse_a", true)
	EcosystemSimulationService.advance_world_days(5, "active_iso")
	var post_food := float(w3["rooms"]["annex_greenhouse_a"]["fungal_food"])
	_assert(is_equal_approx(pre_food, post_food) and int(w3["rooms"]["annex_greenhouse_a"]["last_simulated_day"]) == 1,
		"Active tactical room excluded from off-screen coarse simulation (zero double-processing)")
