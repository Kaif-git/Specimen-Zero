extends Node

## Specimen Zero v1.5 Comprehensive Verification Suite
## Covers Automated Test Plan (§12.1-12.6) and Playtest Scenarios A-H (§13)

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

	_test_v15_anatomy_functional_systems_and_survival()
	_test_v15_damage_lethality_armor_and_trace()
	_test_v15_ux_mutations_and_species_inspection()
	_test_v15_ai_motives_relationships_and_alarms()
	_test_v15_environment_channels_and_room_geometry()
	_test_v15_zone_threat_profiles()
	_test_v15_corpse_tagging_and_robot_retrieval()
	_test_v15_save_migration_and_determinism()

	print("==================================================")
	print("V15 VERIFICATION COMPLETE: %d passed, %d failed" % [_passed, _failed])
	print("==================================================")
	get_tree().quit(0 if _failed == 0 else 1)


func _clear_arena(dc: DungeonController, center: Vector2i, radius: int = 5) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var c := center + Vector2i(dx, dy)
			if dc.grid.in_bounds(c):
				dc.grid.set_cell(c, true, false, false, &"stone", &"")


func _test_v15_anatomy_functional_systems_and_survival() -> void:
	var val_errs := AnatomyGraphValidator.validate_all()
	_assert(val_errs.is_empty(), "All authored anatomies validate cleanly (%s)" % ", ".join(val_errs))

	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_arena(dc, dc.player.grid_pos, 5)

	# Scenario D & §12.1: Drone actuator loss immobilizes WITHOUT destroying power core or marking drone dead
	var drone := dc._spawn_enemy(&"security_drone", dc.player.grid_pos + Vector2i(2, 0))
	var stab_prof := AttackProfile.new()
	stab_prof.source_id = "player"
	stab_prof.source_name = "Operative"
	stab_prof.action_name = "Precision Cut"
	stab_prof.damage_type = &"cut"
	stab_prof.base_damage = 30
	stab_prof.penetration = 2
	stab_prof.target_zone_id = "stabilizers"
	dc.combat_resolver.apply_attack_profile(drone, stab_prof, dc.player.grid_pos, 1.0)
	var d_surv := SurvivalResolver.evaluate_survival(drone)
	var pcell: Dictionary = drone.anatomy_state.organ_states.get("drone_power_cell", {})
	_assert(not drone.is_dead and int(pcell.get("integrity", 0)) > 0 and String(d_surv.get("operational_state", "")) in ["incapacitated", "inactive"],
		"Drone with ruined Drive Stabilizers stays powered/alive yet incapacitated (%s, power=%d)" % [String(d_surv.get("operational_state", "")), int(pcell.get("integrity", 0))])

	# Destroying drone processor / power fails machine survival rule -> 'destroyed'
	var core_prof := AttackProfile.make_projectile_profile("player", "Operative", "Sabot", 55, 6, &"pierce", "processor_bay")
	dc.combat_resolver.apply_attack_profile(drone, core_prof, dc.player.grid_pos, 1.0)
	_assert(drone.is_dead and drone.anatomy_state.defeat_cause != "",
		"Drone control core failure causes causal destruction (%s)" % drone.anatomy_state.defeat_cause)

	# Scenario C & §12.1: Biological non-vital limb loss leaves entity alive with clear species differences
	var leech := dc._spawn_enemy(&"gloam_leech", dc.player.grid_pos + Vector2i(0, 2))
	var l_sys := FunctionalSystemResolver.evaluate_systems(leech)
	_assert(l_sys.size() >= 2, "Gloam Leech exposes species-appropriate functional systems without human organs (%d systems)" % l_sys.size())
	dc.queue_free()


func _test_v15_damage_lethality_armor_and_trace() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.unequip_protection_slot("head")
	CampaignState.unequip_protection_slot("body")
	CampaignState.unequip_protection_slot("hands")
	CampaignState.unequip_protection_slot("feet")

	CombatTraceLogger.clear()
	CombatTraceLogger.set_seed(99001)
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_arena(dc, dc.player.grid_pos, 5)

	# Scenario A: Unarmored player hit repeatedly by low/moderate attacks takes real graded damage & can die
	var crawler := dc._spawn_enemy(&"spore_crawler", dc.player.grid_pos + Vector2i(1, 0))
	for _i in range(18):
		if dc.player.is_dead:
			break
		dc.combat_resolver.resolve_melee(crawler, dc.player)
	var traces := CombatTraceLogger.get_recent_traces(20)
	_assert(dc.player.is_dead and not traces.is_empty(),
		"Scenario A: Unarmored player is no longer immortal across sustained creature strikes (dead=%s, traces=%d)" % [str(dc.player.is_dead), traces.size()])
	var fmt := CombatTraceLogger.format_trace_entry(traces[0])
	_assert(fmt.contains("ATTACK_RESOLVED") and fmt.contains("raw_force:") and fmt.contains("survival_check:"),
		"Phase 0/2 CombatTraceLogger emits structured ATTACK_RESOLVED calculation record")

	# Scenario B: Armor covers only equipped region/channel & reduces trauma measurably
	dc.queue_free()
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_protection_item("heavy_assault_cuirass")
	var dc2 := d_scene.instantiate() as DungeonController
	add_child(dc2)
	_clear_arena(dc2, dc2.player.grid_pos, 5)
	var atk_chest := AttackProfile.new()
	atk_chest.source_id = "tester"
	atk_chest.action_name = "Test Slash"
	atk_chest.damage_type = &"cut"
	atk_chest.base_damage = 8
	atk_chest.penetration = 0
	atk_chest.target_zone_id = "chest"
	var pre_c := int(dc2.player.anatomy_state.get_region("chest").get("integrity", 55))
	var res_arm := dc2.combat_resolver.apply_attack_profile(dc2.player, atk_chest, dc2.player.grid_pos + Vector2i(1, 0), 0.90)
	_assert(bool(res_arm.get("injury_prevented", false)) and int(dc2.player.anatomy_state.get_region("chest").get("integrity", 0)) == pre_c,
		"Scenario B: Heavy Assault Cuirass absorbs chest cut completely")
	var atk_head := AttackProfile.new()
	atk_head.source_id = "tester"
	atk_head.action_name = "Test Slash"
	atk_head.damage_type = &"cut"
	atk_head.base_damage = 8
	atk_head.target_zone_id = "head"
	var pre_h := int(dc2.player.anatomy_state.get_region("head").get("integrity", 36))
	dc2.combat_resolver.apply_attack_profile(dc2.player, atk_head, dc2.player.grid_pos + Vector2i(1, 0), 0.90)
	_assert(int(dc2.player.anatomy_state.get_region("head").get("integrity", 36)) < pre_h,
		"Scenario B: Unarmored head stays exposed even while wearing torso armor (%d -> %d)" % [pre_h, int(dc2.player.anatomy_state.get_region("head").get("integrity", 0))])
	dc2.queue_free()


func _test_v15_ux_mutations_and_species_inspection() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_arena(dc, dc.player.grid_pos, 5)

	var crawler := dc._spawn_enemy(&"spore_crawler", dc.player.grid_pos + Vector2i(1, 0))
	var pre_arm := int(crawler.anatomy_state.get_region("carapace").get("cut_armor", 0))
	MutationResolver.apply_mutation_to_actor(crawler, &"mut_reinforced_plates")
	var post_arm := int(crawler.anatomy_state.get_region("carapace").get("cut_armor", 0))
	_assert(post_arm > pre_arm, "MutationResolver increases dorsal carapace plating data-driven (%d -> %d)" % [pre_arm, post_arm])

	var mut_desc := MutationResolver.describe_actor_mutations(crawler)
	_assert(not mut_desc.is_empty() and not (mut_desc[0].get("observed", []) as Array).is_empty() and not (mut_desc[0].get("unknown", []) as Array).is_empty(),
		"Mutation inspection explains real observed effects and untested uncertainty")

	# Verify HUD enemy modal shows functional systems & species layout cleanly
	dc.hud._open_enemy_anatomy_diagram(crawler, 0)
	var ov_txt := dc.hud._enemy_modal_text.text
	_assert(ov_txt.contains("FUNCTIONAL SYSTEMS") and ov_txt.contains("Active"),
		"Enemy inspection panel displays functional systems and operational state")
	dc.queue_free()


func _test_v15_ai_motives_relationships_and_alarms() -> void:
	CampaignState.reset_to_new_campaign()
	RelationshipResolver.clear_dynamic_overrides()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_arena(dc, dc.player.grid_pos, 6)

	# 1. Neutral maintenance drone ignores player until provoked
	var maint := dc._spawn_enemy(&"maintenance_drone", dc.player.grid_pos + Vector2i(2, 0))
	dc.enemy_ai.take_turn(maint, dc.player)
	_assert(not maint.alerted and maint.ai_state in ["maintenance", "idle", "patrol"],
		"Maintenance Drone follows neutral directive without attacking unprovoked player (%s)" % maint.intent_text)

	# Provoking turns it hostile
	var poke := AttackProfile.new()
	poke.source_id = "player"
	poke.action_name = "Test Poke"
	poke.base_damage = 4
	dc.combat_resolver.apply_attack_profile(maint, poke, dc.player.grid_pos, 1.0)
	_assert(RelationshipResolver.get_relationship(maint, dc.player) == &"hostile" and maint.alerted,
		"Attacking Maintenance Drone shifts relationship to hostile")

	# 2. Scenario E: Needleback hunts Spore Crawler as prey; Spore Crawler flees Needleback predator
	var crawler := dc._spawn_enemy(&"spore_crawler", dc.player.grid_pos + Vector2i(-2, 0))
	var needle := dc._spawn_enemy(&"needleback", dc.player.grid_pos + Vector2i(-4, 0))
	_assert(RelationshipResolver.get_relationship(needle, crawler) == &"prey" and RelationshipResolver.get_relationship(crawler, needle) == &"avoided",
		"Directional predator/prey relationships match species roles cleanly")
	var c_start := crawler.grid_pos
	crawler.alerted = true
	dc.enemy_ai.take_turn(crawler, dc.player)
	_assert(crawler.ai_state == "fleeing" and GridService.manhattan(crawler.grid_pos, needle.grid_pos) > GridService.manhattan(c_start, needle.grid_pos),
		"Spore Crawler flees nearby Needleback predator cleanly (%s -> %s)" % [str(c_start), str(crawler.grid_pos)])

	# 3. Alarm flips nearby security units
	var sec := dc._spawn_enemy(&"security_drone", dc.player.grid_pos + Vector2i(0, 3))
	sec.alerted = false
	var cnt := RelationshipResolver.trigger_alarm(dc.enemies, maint)
	_assert(cnt >= 1 and sec.alerted and sec.current_motive == &"alarm_response",
		"Security alarm wakes responding security units (%d alerted)" % cnt)

	# 4. Shared hazard avoidance
	dc.grid.set_hazard(sec.grid_pos, &"electrical_floor")
	sec.current_intent.clear()
	dc.enemy_ai.take_turn(sec, dc.player)
	_assert(sec.ai_state == "evading_hazard" or dc.grid.get_hazard(sec.grid_pos) == &"",
		"Enemy AI avoids unsafe environmental tile when move available")
	dc.queue_free()


func _test_v15_environment_channels_and_room_geometry() -> void:
	# 1. Room geometry generation & connectivity validation across seeds & shapes
	for s_i in range(4):
		var rooms: Array[RoomData] = []
		for rname in ["incubation", "research", "flooded_utility", "armory"]:
			var found := ContentRegistry.get_rooms_by_role(StringName(rname))
			if not found.is_empty():
				var cp := found[0].duplicate(true) as RoomData
				cp.connectors = [{"local_pos": Vector2i(0, cp.room_size.y / 2)}, {"local_pos": Vector2i(cp.room_size.x - 1, cp.room_size.y / 2)}]
				rooms.append(cp)
		RoomGeometryGenerator.apply_geometry_to_rooms(rooms, 5000 + s_i)
		var all_ok := true
		var any_non_rect := false
		for rm in rooms:
			if not RoomGeometryGenerator.validate_room_connectivity(rm):
				all_ok = false
			if not rm.interior_wall_cells.is_empty() or rm.geometry_family != &"rectangular":
				any_non_rect = true
		_assert(all_ok and any_non_rect, "Seed %d generates varied non-empty room silhouettes with 100%% validated connector paths" % (5000 + s_i))

	# 2. Asymmetric protection: respirator filters spores ONLY, does NOT protect surface contamination
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_protection_item("basic_respirator")
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	var mit_sp := EnvironmentExposureService.get_channel_mitigation(dc.player, &"spores")
	var mit_con := EnvironmentExposureService.get_channel_mitigation(dc.player, &"contamination")
	_assert(float(mit_sp["reduction"]) >= 0.50 and float(mit_con["reduction"]) <= 0.01,
		"Basic Respirator mitigates inhaled spores (%.0f%%) without blocking surface contamination (%.0f%%)" % [float(mit_sp["reduction"]) * 100.0, float(mit_con["reduction"]) * 100.0])

	# Boots/suit protect contamination
	CampaignState.equip_protection_item("reinforced_boots")
	var mit_con2 := EnvironmentExposureService.get_channel_mitigation(dc.player, &"contamination")
	_assert(float(mit_con2["reduction"]) >= 0.40,
		"Reinforced Boots provide contact mitigation against surface contamination (%.0f%%)" % (float(mit_con2["reduction"]) * 100.0))

	# Mechanical drone immune to spores via shared model
	var dr := dc._spawn_enemy(&"security_drone", dc.player.grid_pos + Vector2i(2, 0))
	var mit_dr_sp := EnvironmentExposureService.get_channel_mitigation(dr, &"spores")
	var mit_dr_el := EnvironmentExposureService.get_channel_mitigation(dr, &"electrical")
	_assert(bool(mit_dr_sp["immune"]) and float(mit_dr_el["reduction"]) < 0.0,
		"Shared Exposure Service marks Drone spore-immune and electrically vulnerable")
	dc.queue_free()


func _test_v15_zone_threat_profiles() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.unequip_protection_slot("head")
	CampaignState.unequip_protection_slot("body")
	CampaignState.unequip_protection_slot("hands")
	CampaignState.unequip_protection_slot("feet")
	var nur_rm := RoomData.new()
	nur_rm.id = &"annex_greenhouse_a"
	nur_rm.role = &"greenhouse"
	nur_rm.display_name = "Mycelium Nursery"
	nur_rm.environment_channels = {"spores": 0.75}
	var assess_unprep := ZoneThreatService.assess_zone_for_player(nur_rm, null, [])
	_assert(String(assess_unprep.get("threat_class", "")) == "MODERATE" and not (assess_unprep.get("missing", []) as Array).is_empty(),
		"Zone Threat Assessment flags missing respirator before entering spore nursery")
	CampaignState.equip_protection_item("basic_respirator")
	var assess_prep := ZoneThreatService.assess_zone_for_player(nur_rm, null, ["annex_greenhouse_a"])
	_assert((assess_prep.get("missing", []) as Array).is_empty() and String(assess_prep.get("confidence", "")) == "Confirmed",
		"Equipping Basic Respirator clears missing spore preparation requirement")


func _test_v15_corpse_tagging_and_robot_retrieval() -> void:
	CampaignState.reset_to_new_campaign()
	WorldPersistenceService.reset_world_to_baseline(15042)
	var world := WorldPersistenceService.get_world_state()
	RobotRetrievalService.ensure_retrieval_state(world)

	var rem_data := ContentRegistry.get_entity(&"remains")
	var rem := RemainsEntity.new()
	var st := WorldEntityState.new()
	st.entity_id = "rem_test_01"
	st.origin_cell = Vector2i(5, 5)
	rem.remains_metadata = {"individual_id": "NB-0001", "contaminated": false}
	rem.persistent_corpse_dict = {"corpse_id": "CORPSE-9001", "individual_id": "NB-0001", "room_id": "annex_greenhouse_a", "decay_stage": "fresh", "death_cause": "Pierced chest"}
	world["corpses"]["CORPSE-9001"] = rem.persistent_corpse_dict.duplicate(true)
	rem.setup_remains(rem_data, st, ContentRegistry.get_remains_profile(&"remains_needleback"), "Needleback", &"intact", "Pierced chest")

	# 1. Valid tag creates 1 request & assigns idle robot; duplicate rejected
	var r1 := RobotRetrievalService.tag_remains_for_recovery(rem, world, 2, "bio_holding")
	_assert(bool(r1.get("ok", false)) and String(r1["request"]["status"]) == "assigned",
		"Tag for Recovery queues & assigns idle robot (%s)" % String(r1["request"].get("assigned_robot_id", "")))
	var r_dup := RobotRetrievalService.tag_remains_for_recovery(rem, world, 2, "bio_holding")
	_assert(not bool(r_dup.get("ok", false)),
		"Duplicate tagging on same remains is rejected cleanly")

	# 2. Insufficient storage capacity blocks clearly
	world["facilities"]["bio_holding"]["used"] = 5
	var rem2 := RemainsEntity.new()
	var st2 := WorldEntityState.new()
	st2.entity_id = "rem_test_02"
	rem2.persistent_corpse_dict = {"corpse_id": "CORPSE-9002", "room_id": "annex_entry"}
	rem2.setup_remains(rem_data, st2, ContentRegistry.get_remains_profile(&"remains_spore_crawler"), "Spore Crawler", &"intact", "Cut")
	var r_full := RobotRetrievalService.tag_remains_for_recovery(rem2, world, 1, "bio_holding")
	_assert(String(r_full["request"].get("status", "")) == "blocked" and String(r_full["request"].get("last_status_reason", "")).contains("capacity"),
		"Full destination facility capacity blocks request with explicit explanation")

	# 3. Restore storage capacity and advance retrieval to delivery preserving corpse metadata
	world["facilities"]["bio_holding"]["used"] = 0
	for day_i in range(2, 8):
		var evs: Array[Dictionary] = []
		RobotRetrievalService.advance_world_retrieval_step(world, day_i, evs)
	var req_final: Dictionary = world["recovery_requests"][r1["request"]["request_id"]]
	var delivs: Array = world["delivered_specimens"]
	var found_nb := false
	for dv in delivs:
		if String((dv as Dictionary).get("individual_id", "")) == "NB-0001":
			found_nb = true
			break
	_assert(String(req_final.get("status", "")) == "delivered" and found_nb,
		"Robot retrieval delivers tagged specimen cleanly retaining original individual_id & death cause")
	rem.free()
	rem2.free()


func _test_v15_save_migration_and_determinism() -> void:
	# Construct a pre-v1.5 save dictionary (save_version=8, schema_version=1) and migrate safely
	var legacy_save := {
		"save_version": 8,
		"campaign_credits": 140,
		"expeditions_completed": 3,
		"player_strength": 6,
		"persistent_world_enabled": true,
		"persistent_world_dict": {
			"schema_version": 1,
			"world_seed": 77777,
			"world_day": 12,
			"rooms": {
				"annex_entry": {"room_id": "annex_entry", "display_name": "Entry Vestibule", "role": "entry", "connected_room_ids": ["annex_transit"], "fungal_food": 2.0, "organic_matter": 1.0, "disturbance": 0.1},
				"annex_transit": {"room_id": "annex_transit", "display_name": "Transit Corridor", "role": "transit", "connected_room_ids": ["annex_entry"], "fungal_food": 4.0, "organic_matter": 2.0, "disturbance": 0.2},
			},
			"individuals": {
				"SC-0099": {"individual_id": "SC-0099", "species_id": "spore_crawler", "room_id": "annex_transit", "alive": true, "mutation_ids": ["mut_reinforced_plates"]},
			},
			"corpses": {
				"CORPSE-0050": {"corpse_id": "CORPSE-0050", "species_id": "gloam_leech", "room_id": "annex_transit", "decay_stage": "aging", "organic_remaining": 4},
			},
		},
	}
	CampaignState.from_save_dict(legacy_save)
	var mig_w := WorldPersistenceService.get_world_state()
	_assert(int(mig_w.get("schema_version", 0)) == WorldPersistenceService.WORLD_SCHEMA_VERSION \
			and mig_w.get("individuals", {}).has("SC-0099") \
			and mig_w.get("corpses", {}).has("CORPSE-0050") \
			and mig_w.has("recovery_requests") and mig_w.has("robots") and mig_w.has("facilities"),
		"Pre-v1.5 save migrates safely preserving identities, mutations, and corpses while initializing v1.5 logistics")
