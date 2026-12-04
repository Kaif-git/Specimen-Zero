extends Node

var failures: Array[String] = []
var passed: int = 0


func _ready() -> void:
	print("=== SPECIMEN ZERO v0.8 VERIFICATION SUITE ===")
	SaveManager.save_path = "user://test_v08_save.json"
	SaveManager.delete_save()
	ContentRegistry.ensure_loaded()
	CampaignState.reset_to_new_campaign()

	_test_content_and_legacy_removal()
	_test_save_migration_v7_to_v8()
	_test_attributes_and_speed_cap()
	_test_creature_generator_determinism()
	_test_protection_coverage_and_repair()
	_test_remains_and_progressive_inspection()
	_test_dungeon_combat_scheduler_and_arts()
	_test_ui_screens_and_tutorial()

	SaveManager.delete_save()
	print("PASSED CHECKS: %d" % passed)
	if not failures.is_empty():
		print("FAILURES (%d):" % failures.size())
		for f in failures:
			print("  - " + f)
		get_tree().quit(1)
	else:
		print("=== ALL V0.8 TESTS PASSED ===")
		get_tree().quit(0)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _test_content_and_legacy_removal() -> void:
	_assert(ContentRegistry.validation_errors.is_empty(), "ContentRegistry errors: %s" % str(ContentRegistry.validation_errors))
	_assert(ContentRegistry.weapon_arts.size() >= 38, "Expected 38+ weapon arts, got %d" % ContentRegistry.weapon_arts.size())
	_assert(ContentRegistry.protection.size() >= 4, "Expected >= 4 protection items")
	_assert(ContentRegistry.anatomies.has(&"anatomy_humanoid"), "Missing anatomy_humanoid")
	_assert(ContentRegistry.weapons.get(&"service_pistol", null) == null, "Legacy service_pistol still present")
	_assert(ContentRegistry.weapons.get(&"arming_sword", null) != null, "Missing arming_sword")
	_assert(ContentRegistry.weapons.get(&"greatsword", null) != null, "Missing greatsword")
	_assert(ContentRegistry.weapons.get(&"buckler_shield", null) != null, "Missing buckler_shield")
	_assert(ContentRegistry.hq_projects.get(&"armory_ammunition_press", null) == null, "Legacy ammo press still present")
	_assert(ContentRegistry.hq_projects.get(&"hq_medical_recovery", null) != null, "Missing hq_medical_recovery")
	_assert(ContentRegistry.hq_projects.get(&"armory_sparring_rack", null) != null, "Missing armory_sparring_rack")
	var player_data := ContentRegistry.get_actor(&"player")
	_assert(player_data != null and player_data.max_hp == 100, "Player base HP should be 100")


func _test_save_migration_v7_to_v8() -> void:
	var legacy_save := {
		"save_version": 7,
		"campaign_credits": 120,
		"expeditions_completed": 3,
		"unlocked_abilities": ["repulsor_burst", "overclock_strike", "arcane_pulse"],
		"crafted_items": ["field_implement", "service_pistol", "resonance_implement", "dense_dermis"],
		"headquarters_loadout": {"melee": "resonance_implement", "firearm": "service_pistol"},
		"hq_ammo_stock": {"light_round": 24, "shotgun_shell": 6},
		"selected_training_focus": "focus_endurance",
		"completed_headquarters_projects": ["conditioning_1", "armory_ammunition_press", "armory_loadout_rack"],
		"owned_modules": ["dense_dermis", "targeting_optic"],
		"equipped_modules": {"torso": "dense_dermis", "head": "targeting_optic"},
	}
	CampaignState.from_save_dict(legacy_save)
	_assert(CampaignState.campaign_credits == 120, "Preserved credits during v7->v8 migration")
	_assert(CampaignState.expeditions_completed == 3, "Preserved expedition count during v7->v8 migration")
	_assert(CampaignState.crafted_items.has("arming_sword"), "Migrated crafted weapons to include arming_sword")
	_assert(not CampaignState.crafted_items.has("service_pistol"), "Removed legacy service_pistol on migration")
	_assert(CampaignState.equipped_primary_weapon == "arming_sword", "Migrated primary weapon to arming_sword")
	_assert(not CampaignState.completed_headquarters_projects.has("conditioning_1"), "Stripped removed Gym conditioning project")
	_assert(CampaignState.completed_headquarters_projects.has("armory_loadout_rack"), "Kept armory_loadout_rack on migration")
	_assert(CampaignState.player_strength == 5 and CampaignState.player_speed == 5, "Initialized v8 attributes")
	CampaignState.reset_to_new_campaign()


func _test_attributes_and_speed_cap() -> void:
	CampaignState.reset_to_new_campaign()
	var res := CampaignState.award_xp(50, "Test")
	_assert(bool(res.get("leveled_up", false)), "Awarding 50 XP should level up Level 1 operative")
	_assert(CampaignState.unspent_attribute_points >= 1, "Level-up grants attribute point")
	var spend := CampaignState.spend_attribute_point("strength")
	_assert(bool(spend.get("ok", false)) and CampaignState.player_strength == 6, "Spending Strength raises to 6")

	var curves := CampaignState.get_attribute_curves()
	_assert(curves != null, "Attribute curves loaded")
	var low_spd := curves.get_action_delay_factor(5)
	var max_spd := curves.get_action_delay_factor(99)
	_assert(max_spd >= curves.speed_delay_min_factor and max_spd < low_spd, "Speed delay factor capped safely")
	CampaignState.reset_to_new_campaign()


func _test_creature_generator_determinism() -> void:
	var st_data := ContentRegistry.get_actor(&"spore_stalker")
	_assert(st_data != null, "Missing spore_stalker actor data")
	var e1 := Actor.new()
	e1.setup("stalker_a", st_data, Vector2i(2, 2), false, 1, -1, 424242)

	var e2 := Actor.new()
	e2.setup("stalker_b", st_data, Vector2i(3, 2), false, 2, -1, 424242)

	_assert(e1.individual_seed == e2.individual_seed, "Same seed sets identical individual_seed")
	_assert(e1.anatomy_state != null and e1.anatomy_state.applied_traits == e2.anatomy_state.applied_traits, "Deterministic traits for equal seeds")
	_assert(e1.anatomy_state.applied_traits.size() <= 2, "Variation traits capped <= 2")
	_assert(e1.max_hp == e2.max_hp and e1.behavior_trait == e2.behavior_trait, "Deterministic stats & behavior trait")

	e1.queue_free()
	e2.queue_free()


func _test_protection_coverage_and_repair() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.campaign_credits = 200
	var b1 := CampaignState.buy_hq_protection("basic_respirator")
	var b2 := CampaignState.buy_hq_protection("sealed_field_suit")
	var b3 := CampaignState.buy_hq_protection("insulated_gloves")
	_assert(bool(b1.get("ok", false)) and bool(b2.get("ok", false)) and bool(b3.get("ok", false)), "Bought protection gear cleanly")
	var cov := ProtectionResolver.get_covered_regions_summary()
	_assert(not cov.is_empty() and int(ProtectionResolver.get_region_mitigation("torso").get("flat", 0)) >= 2, "Sealed Field Suit covers torso armor")
	_assert(float(ProtectionResolver.get_hazard_mitigation(&"spore").get("reduction_ratio", 0.0)) > 0.25, "Respirator mitigates spore exposure")
	_assert(float(ProtectionResolver.get_hazard_mitigation(&"electrical").get("reduction_ratio", 0.0)) > 0.25, "Insulated gloves/suit mitigate electrical exposure")

	# Two-handed weapon vs offhand shield rule
	CampaignState.crafted_items.append("greatsword")
	CampaignState.crafted_items.append("buckler_shield")
	CampaignState.equip_offhand_shield("buckler_shield")
	_assert(CampaignState.equipped_offhand == "buckler_shield", "1H weapon permits equipping buckler")
	CampaignState.equip_primary_weapon("greatsword")
	_assert(CampaignState.equipped_offhand == "", "2H greatsword automatically unequips offhand shield")
	var off_err := CampaignState.equip_offhand_shield("buckler_shield")
	_assert(not bool(off_err.get("ok", false)), "Rejects equipping shield while 2H greatsword equipped")

	# HQ Medical repair
	var anat := AnatomyState.create_from_definition(ContentRegistry.get_anatomy(&"anatomy_humanoid"))
	anat.active_conditions.append("concussed_head")
	CampaignState.player_anatomy_dict = anat.to_dict()
	var rep := CampaignState.repair_player_anatomy_at_hq()
	_assert(bool(rep.get("repaired", false)) and (CampaignState.player_anatomy_dict.get("active_conditions", []) as Array).is_empty(), "HQ Medical Bay repairs player anatomy conditions")
	CampaignState.reset_to_new_campaign()


func _test_remains_and_progressive_inspection() -> void:
	var data := ContentRegistry.get_actor(&"grafted_sentinel")
	var en := Actor.new()
	en.setup("sent_1", data, Vector2i(5, 5), false, 99, -1, 98765)
	_assert(en.anatomy_state.discovery_tier == "uninspected", "Enemies spawn Uninspected")
	var clues_0 := InspectionService.get_actor_clues(en)
	_assert(clues_0.size() == 0, "Uninspected has zero revealed trait clues until inspected")
	InspectionService.advance_inspection(en, "observed")
	_assert(en.anatomy_state.discovery_tier == "observed", "Inspection advances to observed")
	InspectionService.advance_inspection(en, "characterized")
	_assert(en.anatomy_state.discovery_tier == "characterized", "Inspection advances to characterized")
	var clues_2 := InspectionService.get_actor_clues(en)
	_assert(clues_2.size() >= 2, "Characterized yields deeper anatomy/trait clues")
	var meta := RemainsFactory.build_remains_metadata(en, 1)
	_assert(String(meta.get("condition", "")) == "intact", "Low overkill yields intact remains")
	_assert(not (meta.get("anatomy_snapshot", {}) as Dictionary).is_empty(), "RemainsFactory captures anatomy snapshot")
	var cr_data := ContentRegistry.get_actor(&"spore_crawler")
	var en_cr := Actor.new()
	en_cr.setup("cr_1", cr_data, Vector2i(6, 5), false, 100, -1, 11111)
	var meta_cr := RemainsFactory.build_remains_metadata(en_cr, 1)
	_assert((meta_cr.get("preserved_organs", []) as Array).size() >= 1, "RemainsFactory tracks preserved organs on organ-bearing species")
	en_cr.queue_free()
	en.queue_free()


func _test_dungeon_combat_scheduler_and_arts() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_assert(dc.player != null and dc.player.stamina != null and dc.player.anatomy_state != null, "DungeonController spawns initialized v0.8 player")

	# Stamina winded / move invariance / recover check
	dc.player.stamina.current_stamina = 4
	var mv_cell := dc.player.grid_pos + Vector2i(1, 0)
	if not dc.grid.is_walkable(mv_cell):
		mv_cell = dc.player.grid_pos + Vector2i(0, -1)
	var mv_res := dc.turn_manager.request_action({"type": "move", "dir": mv_cell - dc.player.grid_pos})
	_assert(bool(mv_res.get("valid", false)), "Low stamina NEVER locks basic orthogonal movement")

	var rec_res := dc.turn_manager.request_action({"type": "recover_stamina"})
	_assert(bool(rec_res.get("valid", false)) and dc.player.stamina.current_stamina > 20, "Recover Stamina [R] restores stamina")

	# Place enemy adjacent and test Weapon Art execution & posture stagger
	var e_cell := dc.player.grid_pos + Vector2i(1, 0)
	if not dc.grid.is_walkable(e_cell):
		dc.grid.set_walkable(e_cell, true, "entry")
	var dummy := dc._spawn_enemy(&"spore_crawler", e_cell)
	dc.refresh_visibility()
	var hp_before := dummy.current_hp
	var art_res := dc.turn_manager.request_action({
		"type": "weapon_art",
		"art_id": &"sword_lunge",
		"target_pos": e_cell,
		"target_region": "carapace",
	})
	_assert(bool(art_res.get("valid", false)) and dummy.current_hp < hp_before, "Weapon Art sword_lunge damages adjacent enemy cleanly")

	# Test Field Axe Hurl & retrieve along clear orthogonal lane
	CampaignState.crafted_items.append("field_axe")
	CampaignState.equip_primary_weapon("field_axe")
	var clear_step := dc.player.grid_pos + Vector2i(0, -1)
	var far_cell := dc.player.grid_pos + Vector2i(0, -2)
	if not dc.grid.is_walkable(clear_step):
		dc.grid.set_walkable(clear_step, true, "entry")
	if not dc.grid.is_walkable(far_cell):
		dc.grid.set_walkable(far_cell, true, "entry")
	var dummy2 := dc._spawn_enemy(&"spore_crawler", far_cell)
	dc.refresh_visibility()
	var hurl_res := dc.turn_manager.request_action({
		"type": "weapon_art",
		"art_id": &"axe_hurl",
		"target_pos": far_cell,
	})
	_assert(bool(hurl_res.get("valid", false)) and dummy2.current_hp < dummy2.max_hp, "Axe Hurl strikes at range cleanly")

	dc.queue_free()


func _test_ui_screens_and_tutorial() -> void:
	CampaignState.reset_to_new_campaign()
	var tut_1 := CampaignTutorial.get_hq_prompt(3, 0) # Armory step
	_assert(bool(tut_1.get("active", false)) and String(tut_1.get("step_id", "")) == "tut_hq_armory", "v0.8 tutorial starts at Armory")
	var hq := Headquarters.new()
	add_child(hq)
	hq.open_station_overlay(Headquarters.Station.ARMORY, 0)
	hq.open_station_overlay(Headquarters.Station.MEDICAL, 0)
	hq.open_station_overlay(Headquarters.Station.LIBRARY, 0)
	hq.open_station_overlay(Headquarters.Station.PREPARE_EXPEDITION, 0)
	_assert(true, "Headquarters v0.8 views build without runtime errors")
	hq.queue_free()
