extends Node

var failures: Array[String] = []
var passed: int = 0


func _ready() -> void:
	print("=== SPECIMEN ZERO v1.1 VERIFICATION SUITE ===")
	SaveManager.save_path = "user://test_v11_save.json"
	SaveManager.delete_save()
	ContentRegistry.ensure_loaded()
	ShortcutRegistry.ensure_input_map()
	CampaignState.reset_to_new_campaign()

	_test_17_7_anatomy_graph_and_content_validation()
	_test_17_1_no_passive_hp_regen_and_hitless_duel()
	_test_17_2_diagonal_melee_and_corner_obstruction()
	_test_17_3_normal_flow_zone_selection_and_recommendation()
	_test_17_4_shared_status_model_and_mechanical_fluid_leak()
	_test_17_5_functional_anatomy_graph_isolation()
	_test_17_6_species_survival_causal_defeat_and_persistence()
	_test_17_8_advisor_safety_injury_feedback_and_modal_overlap()

	SaveManager.delete_save()
	print("PASSED CHECKS: %d" % passed)
	if not failures.is_empty():
		print("FAILURES (%d):" % failures.size())
		for f in failures:
			print("  - " + f)
		get_tree().quit(1)
	else:
		print("=== ALL V1.1 TESTS PASSED ===")
		get_tree().quit(0)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _clear_open_arena(dc: DungeonController, center: Vector2i, radius: int = 3) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			dc.grid.set_cell(center + Vector2i(dx, dy), true, false, false, &"stone", &"entry")


func _test_17_7_anatomy_graph_and_content_validation() -> void:
	var anat_errs := AnatomyGraphValidator.validate_all()
	_assert(anat_errs.is_empty(), "AnatomyGraphValidator passes all anatomies with zero errors: %s" % str(anat_errs))
	var val_errs := ContentRegistry.validate_all()
	_assert(val_errs.is_empty(), "ContentRegistry.validate_all passes with zero errors: %s" % str(val_errs))

	var ch_stat := ContentRegistry.get_status(&"charged")
	_assert(ch_stat != null, "charged.tres status loads cleanly")
	_assert(not ch_stat.description.contains("Arcane Pulse"), "charged.tres contains no stale Arcane Pulse copy")
	_assert(ch_stat.description.to_lower().contains("electrical"), "charged.tres describes real electrical conductivity rules")


func _test_17_1_no_passive_hp_regen_and_hitless_duel() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("heavy_spear")
	CampaignState.equip_offhand_shield("")

	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_open_arena(dc, dc.player.grid_pos, 4)

	# Verify ZERO passive HP regen across consecutive turns while injured
	dc.player.current_hp = dc.player.max_hp - 12
	var injured_hp := dc.player.current_hp
	for _i in range(4):
		dc.turn_manager.request_action({"type": "wait"})
	_assert(dc.player.current_hp == injured_hp, "Zero passive HP regeneration occurs during dungeon wait turns")

	# Reset HP to full and prove a single standard enemy (spore_crawler) is defeatable hitlessly via range/timing/spacing
	dc.player.current_hp = dc.player.max_hp
	var start_hp := dc.player.current_hp
	var foe_cell := dc.player.grid_pos + Vector2i(2, 0)
	var foe := dc._spawn_enemy(&"spore_crawler", foe_cell)
	foe.alerted = true
	foe.has_last_known_player_pos = true
	foe.last_known_player_pos = dc.player.grid_pos
	foe.next_ready_tick = dc.turn_manager.global_tick + 80
	dc.refresh_visibility()

	var step_guard := 0
	while not foe.is_dead and step_guard < 30:
		step_guard += 1
		var dist := GridService.chebyshev(dc.player.grid_pos, foe.grid_pos)
		var g_tick := dc.turn_manager.global_tick
		# If enemy telegraph threatens our tile and resolves soon, step out cleanly or brace/recover
		var threatened_now := false
		if not foe.current_intent.is_empty():
			var tcells: Array = foe.current_intent.get("target_cells", [])
			if tcells.has(dc.player.grid_pos) and int(foe.current_intent.get("expected_resolution_tick", g_tick + 999)) <= g_tick + 110:
				threatened_now = true
		if threatened_now:
			# Side-step safely perpendicular out of threat
			var safe_dir := Vector2i(0, 1) if dc.player.grid_pos.y <= foe.grid_pos.y else Vector2i(0, -1)
			dc.turn_manager.request_action({"type": "move", "dir": safe_dir})
		elif dist <= 2:
			var lunge := dc.turn_manager.request_action({"type": "weapon_art", "art_id": &"spear_long_thrust", "target_pos": foe.grid_pos})
			if not bool(lunge.get("valid", false)):
				dc.turn_manager.request_action({"type": "recover_stamina"})
		else:
			var dx := signi(foe.grid_pos.x - dc.player.grid_pos.x)
			var dy := signi(foe.grid_pos.y - dc.player.grid_pos.y)
			var mdir := Vector2i(dx, 0) if absi(foe.grid_pos.x - dc.player.grid_pos.x) >= absi(foe.grid_pos.y - dc.player.grid_pos.y) else Vector2i(0, dy)
			dc.turn_manager.request_action({"type": "move", "dir": mdir})

	_assert(foe.is_dead, "Standard enemy defeated tactically in fair duel (%d steps)" % step_guard)
	_assert(dc.player.current_hp == start_hp, "Player defeats standard enemy with 0 HP damage via spacing/reach/timing (HP %d/%d)" % [dc.player.current_hp, start_hp])
	dc.queue_free()


func _test_17_2_diagonal_melee_and_corner_obstruction() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("standard_blade")

	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	var ppos := dc.player.grid_pos
	_clear_open_arena(dc, ppos, 3)

	var diag_cell := ppos + Vector2i(1, 1)
	var foe := dc._spawn_enemy(&"spore_crawler", diag_cell)
	dc.refresh_visibility()

	var lunge_art := ContentRegistry.get_weapon_art(&"sword_lunge")
	_assert(lunge_art != null, "sword_lunge exists for diagonal melee check")
	var val_open := WeaponArtResolver.validate_art_target(dc.grid, dc.player, lunge_art, diag_cell, dc.visible_cells)
	_assert(bool(val_open.get("valid", false)), "Open diagonal melee cell (1,1) is valid via Chebyshev reach")

	var st_diag := PlayerInputState.new()
	st_diag.mode = PlayerInputState.Mode.TARGETING_ACTOR
	st_diag.selected_action_kind = &"weapon_art"
	st_diag.selected_action_id = &"sword_lunge"
	st_diag.target_kind = &"actor"
	var eval_open := TargetingResolver.evaluate_target(dc.grid, dc.player, dc.turn_manager, st_diag, diag_cell, dc.visible_cells)
	_assert(bool(eval_open.get("valid", false)), "TargetingResolver permits open diagonal melee target")

	# Diagonal active guard covers incoming diagonal attackers cleanly
	dc.player.guard_turns = 2
	dc.player.guard_dir = Vector2i(1, 1)
	dc.player.set_meta("guard_arc_mode", "front_wide")
	_assert(bool(DefenceResolver.is_in_guard_arc(ppos + Vector2i(1, 1), dc.player).get("covered", false)), "Diagonal active guard defends direct diagonal angle (1,1)")
	_assert(bool(DefenceResolver.is_in_guard_arc(ppos + Vector2i(1, 0), dc.player).get("covered", false)), "Diagonal wide guard also protects adjacent octant East (1,0)")

	# Block shared diagonal corners -> MUST block diagonal corner-cutting strike!
	var wall_a := ppos + Vector2i(1, 0)
	var wall_b := ppos + Vector2i(0, 1)
	dc.grid.set_cell(wall_a, false, false, true, &"wall", &"entry")
	_assert(not dc.grid.has_attack_geometry_clearance(ppos, diag_cell), "Single wall corner blocks diagonal corner-cutting melee geometry")
	var val_blocked := WeaponArtResolver.validate_art_target(dc.grid, dc.player, lunge_art, diag_cell, dc.visible_cells)
	_assert(not bool(val_blocked.get("valid", false)), "WeaponArtResolver rejects diagonal strike cutting past corner wall: %s" % String(val_blocked.get("reason", "")))
	dc.grid.set_cell(wall_b, false, false, true, &"wall", &"entry")
	var eval_blocked := TargetingResolver.evaluate_target(dc.grid, dc.player, dc.turn_manager, st_diag, diag_cell, dc.visible_cells)
	_assert(not bool(eval_blocked.get("valid", false)), "TargetingResolver rejects diagonal corner-cut when corners blocked")

	# Restore open floor and execute actual diagonal strike to verify combat resolution hits cleanly
	dc.grid.set_cell(wall_a, true, false, false, &"stone", &"entry")
	dc.grid.set_cell(wall_b, true, false, false, &"stone", &"entry")
	var pre_hp := foe.current_hp
	var hit_res := dc.turn_manager.request_action({"type": "weapon_art", "art_id": &"sword_lunge", "target_pos": diag_cell})
	_assert(bool(hit_res.get("valid", false)) and foe.current_hp < pre_hp, "Diagonal melee lunge connects and deals damage cleanly")
	dc.queue_free()


func _test_17_3_normal_flow_zone_selection_and_recommendation() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("standard_blade")

	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_open_arena(dc, dc.player.grid_pos, 3)

	var foe_cell := dc.player.grid_pos + Vector2i(1, 0)
	var stalker := dc._spawn_enemy(&"spore_stalker", foe_cell)
	stalker.anatomy_state.discovery_tier = "characterized"
	dc.refresh_visibility()

	# Non-precision broad art (sword_lunge) MUST be able to target exposed zones deliberately!
	var broad_art := ContentRegistry.get_weapon_art(&"sword_lunge")
	_assert(broad_art != null and not broad_art.precision_capable, "sword_lunge is non-precision broad art")
	var targ_legs := AnatomicalHitResolver.evaluate_zone_targetability(dc.player, stalker, "hind_limbs", broad_art)
	_assert(bool(targ_legs.get("targetable", false)), "Non-precision melee art can target exposed anatomical zone in normal flow")
	var hc_broad := AnatomicalHitResolver.compute_hit_chance(dc.player, stalker, "hind_limbs", broad_art)
	var factor_txt := ", ".join(hc_broad.get("factors", []))
	_assert(factor_txt.contains("-5%"), "Non-precision aimed zone clearly reports broad-art aim modifier (-5%)")

	# Execute non-precision strike with explicit target_region="hind_limbs" -> strikes that zone directly
	var leg_before := int(stalker.anatomy_state.get_region("hind_limbs").get("integrity", 0))
	var res := dc.turn_manager.request_action({
		"type": "weapon_art",
		"art_id": &"sword_lunge",
		"target_pos": foe_cell,
		"target_region": "hind_limbs",
	})
	_assert(bool(res.get("valid", false)), "Non-precision strike with selected target_region executes")
	var leg_after := int(stalker.anatomy_state.get_region("hind_limbs").get("integrity", 0))
	_assert(leg_after < leg_before, "Targeted zone loses integrity under normal-flow melee attack (%d -> %d)" % [leg_before, leg_after])

	# Set spore-spray intent -> recommended zone targets spore emitter/head WITHOUT auto-committing
	stalker.current_intent = {"action_name": "Spore Spray", "type": "special", "description": "Sprays toxic spores"}
	var rec := AnatomicalHitResolver.get_recommended_zone_for_intent(dc.player, stalker, broad_art)
	_assert(String(rec.get("zone_id", "")) != "", "Recommended zone is provided when target declares an intent")
	var rec_eval := AnatomicalHitResolver.evaluate_zone_targetability(dc.player, stalker, String(rec.get("zone_id", "")), broad_art)
	_assert(bool(rec_eval.get("targetable", false)), "Recommended zone is guaranteed targetable (never blocked)")
	_assert(String(rec.get("reason", "")) != "", "Recommended zone supplies tactical reason for player")
	dc.queue_free()


func _test_17_4_shared_status_model_and_mechanical_fluid_leak() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_open_arena(dc, dc.player.grid_pos, 3)

	var g_tick := dc.turn_manager.global_tick
	# Player charged + bleeding
	dc.player.apply_status("charged", 3)
	dc.player.bleed_state = {"severity": 2, "pulses_left": 3, "dmg_per_pulse": 3, "source": "Lacerating Slash", "target_body_part": "Left Forearm", "start_tick": g_tick}
	dc.player.apply_status("bleeding", 3)

	var p_insts := InjuryStatusService.get_all_active_status_instances(dc.player, g_tick)
	_assert(p_insts.size() >= 2, "Player has shared ActiveStatusInstance entries (%d)" % p_insts.size())
	var found_bleed := false
	for si in p_insts:
		var d: Dictionary = si
		_assert(String(d.get("source_event", "")) != "" and not (d.get("modifiers", []) as Array).is_empty() and String(d.get("removal_rule", "")) != "",
			"Status instance '%s' provides what/numeric/end fields" % String(d.get("display_name", "")))
		if String(d.get("status_id", "")) == "bleeding":
			found_bleed = true
			_assert(InjuryStatusService.format_status_detail_bbcode(d).contains("Left Forearm"), "Bleed BBCode detail names affected limb and pulse numbers")
	_assert(found_bleed, "Player ActiveStatusInstance list includes bleeding detail")

	# Mechanical drone MUST receive Hydraulic Fluid Leak instead of Bleeding!
	var drone := dc._spawn_enemy(&"security_drone", dc.player.grid_pos + Vector2i(1, 0))
	var chk := InjuryStatusService.is_bleed_compatible(drone, "chassis_frame", &"pierce")
	_assert(not bool(chk.get("compatible", true)) and bool(chk.get("mechanical_leak", false)), "Security Drone cannot bleed and maps to mechanical fluid leak")
	# Force deterministic tick check for leak status assignment parity
	drone.apply_status("fluid_leak", 3)
	var d_insts := InjuryStatusService.get_all_active_status_instances(drone, g_tick)
	var has_leak := false
	var has_bleed_err := false
	for dsi in d_insts:
		if String((dsi as Dictionary).get("status_id", "")) == "fluid_leak":
			has_leak = true
		if String((dsi as Dictionary).get("status_id", "")) == "bleeding":
			has_bleed_err = true
	_assert(has_leak and not has_bleed_err, "Mechanical drone displays Hydraulic Fluid Leak and NEVER Bleeding (%s)" % str(d_insts))
	_assert(float(AnatomyCapabilityService.evaluate_actor_capabilities(drone).get("action_delay_mult", 1.0)) > 1.0, "Hydraulic Fluid Leak numerically delays drone action ticks (+15%)")
	dc.queue_free()


func _test_17_5_functional_anatomy_graph_isolation() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	# 1) Injure right_forearm lightly -> right_fingers stays 100% intact (NO blanket rollup overwrite)
	var rf_max := int(dc.player.anatomy_state.get_region("right_forearm").get("max_integrity", 20))
	var fg_before := int(dc.player.anatomy_state.get_region("right_fingers").get("integrity", 10))
	dc.player.anatomy_state.damage_region("right_forearm", 8)
	var rf_after := int(dc.player.anatomy_state.get_region("right_forearm").get("integrity", rf_max))
	var fg_after := int(dc.player.anatomy_state.get_region("right_fingers").get("integrity", 10))
	_assert(rf_after == rf_max - 8, "Right Forearm takes local integrity loss independently")
	_assert(fg_after == fg_before, "Right Fingers remain intact when Right Forearm is damaged (no blanket child overwrite)")

	# 2) Impair right_fingers directly -> grip / accuracy / weapon force affected, locomotion untouched!
	var base_move_cost := TickScheduler.get_typical_delay(dc.player)
	dc.player.anatomy_state.damage_region("right_fingers", 99)
	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(dc.player)
	_assert(int(caps.get("accuracy_mod", 0)) < 0, "Impaired Right Fingers reduces weapon accuracy via capability graph")
	_assert(TickScheduler.get_typical_delay(dc.player) == base_move_cost, "Finger injury does NOT degrade leg locomotion move tick cost (%d vs %d)" % [TickScheduler.get_typical_delay(dc.player), base_move_cost])

	# 3) Fresh actor leg injury -> increases move delay cost, preserves grip accuracy
	CampaignState.reset_to_new_campaign()
	var d2 := d_scene.instantiate() as DungeonController
	add_child(d2)
	var base_m2 := TickScheduler.get_typical_delay(d2.player)
	d2.player.anatomy_state.damage_region("left_foot", 99)
	var leg_caps := AnatomyCapabilityService.evaluate_actor_capabilities(d2.player)
	_assert(TickScheduler.get_typical_delay(d2.player) > base_m2, "Foot injury slows locomotion move tick cost (%d -> %d)" % [base_m2, TickScheduler.get_typical_delay(d2.player)])
	_assert(int(leg_caps.get("accuracy_mod", 0)) == 0, "Foot injury does NOT falsely degrade finger grip accuracy")

	dc.queue_free()
	d2.queue_free()


func _test_17_6_species_survival_causal_defeat_and_persistence() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_open_arena(dc, dc.player.grid_pos, 4)

	# 1) Mechanical drone: destroying chassis_shell / processor_bay collapses chassis even above 0 HP!
	var drone := dc._spawn_enemy(&"security_drone", dc.player.grid_pos + Vector2i(1, 0))
	var d_id := drone.entity_id
	drone.anatomy_state.damage_region("chassis_shell", 999)
	var res_drone: Dictionary = dc.combat_resolver.apply_damage(drone, 2, "Core Thrust", "player", "Player", &"pierce", dc.player.grid_pos, "chassis_shell", 0.5)
	_assert(bool(res_drone.get("defeated", false)) or drone.is_dead, "Destroying chassis_shell / power core housing shuts down Security Drone")

	var snap := DefeatSnapshotService.get_snapshot(d_id)
	_assert(not snap.is_empty(), "DefeatSnapshot captured for Security Drone")
	_assert(String(snap.get("defeat_cause", "")).to_lower().contains("chassis") or String(snap.get("defeat_cause", "")).to_lower().contains("power"), "Drone defeat_cause highlights chassis/power core failure: %s" % String(snap.get("defeat_cause", "")))
	_assert((snap.get("causal_defeat_nodes", []) as Array).has("chassis_shell"), "causal_defeat_nodes marks chassis_shell")

	# 2) Fungal distributed/vital creature defeated by general HP lethal strike MUST NOT leave all vital nodes intact!
	var stalker := dc._spawn_enemy(&"spore_stalker", dc.player.grid_pos + Vector2i(-1, 0))
	var s_id := stalker.entity_id
	dc.combat_resolver.apply_damage(stalker, 999, "Heavy Blow", "player", "Player", &"blunt", dc.player.grid_pos, "hind_limbs", 0.5)
	var s_snap := DefeatSnapshotService.get_snapshot(s_id)
	_assert(not s_snap.is_empty(), "DefeatSnapshot captured for Spore Stalker")
	var s_causal: Array = s_snap.get("causal_defeat_nodes", [])
	_assert(not s_causal.is_empty(), "Lethal defeat populates causal_defeat_nodes so dead creature never displays all vital cores intact")
	var s_anat_dict: Dictionary = s_snap.get("anatomy_dict", {})
	var first_c := String(s_causal[0])
	_assert(int((s_anat_dict.get("region_states", {}) as Dictionary).get(first_c, {}).get("integrity", 1)) == 0, "Causal defeat node %s shows 0 integrity in defeat snapshot" % first_c)

	# 3) Save / Load round-trip persistence check
	_assert(SaveManager.save_campaign(), "Campaign saves with v1.1 defeat snapshots")
	CampaignState.reset_to_new_campaign()
	_assert(SaveManager.load_campaign(), "Campaign loads cleanly")
	var loaded_snap := DefeatSnapshotService.get_snapshot(d_id)
	_assert(String(loaded_snap.get("defeat_cause", "")) == String(snap.get("defeat_cause", "")), "defeat_cause persists across Save/Load")
	_assert((loaded_snap.get("causal_defeat_nodes", []) as Array).has("chassis_shell"), "causal_defeat_nodes survives Save/Load")
	dc.queue_free()


func _test_17_8_advisor_safety_injury_feedback_and_modal_overlap() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("standard_blade")

	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_open_arena(dc, dc.player.grid_pos, 4)

	# 1) Play an entire duel strictly obeying CombatAdvisor.recommend() -> must finish HITLESS!
	var foe_cell := dc.player.grid_pos + Vector2i(1, 0)
	var crawler := dc._spawn_enemy(&"spore_crawler", foe_cell)
	crawler.alerted = true
	crawler.has_last_known_player_pos = true
	crawler.last_known_player_pos = dc.player.grid_pos
	crawler.next_ready_tick = dc.turn_manager.global_tick + 30
	dc.refresh_visibility()
	var start_hp_adv := dc.player.current_hp
	var loop_guard := 0
	while not crawler.is_dead and loop_guard < 35:
		loop_guard += 1
		var g_t := dc.turn_manager.global_tick
		var adv := CombatAdvisor.recommend(dc.grid, dc.player, dc.enemies, g_t, dc.visible_cells)
		if not bool(adv.get("has_suggestion", false)):
			dc.turn_manager.request_action({"type": "wait"})
			continue
		var ak := String(adv.get("action_kind", ""))
		if ak == "move":
			var tc: Vector2i = adv.get("target_cell", dc.player.grid_pos)
			dc.turn_manager.request_action({"type": "move", "dir": tc - dc.player.grid_pos})
		elif ak == "dash":
			var dtc: Vector2i = adv.get("target_cell", dc.player.grid_pos)
			dc.turn_manager.request_action({"type": "dash", "dir": Vector2i(signi(dtc.x - dc.player.grid_pos.x), signi(dtc.y - dc.player.grid_pos.y))})
		elif ak == "weapon_art":
			var aid := StringName(String(adv.get("action_id", "")))
			var wt: Vector2i = adv.get("target_cell", crawler.grid_pos)
			var rz := AnatomicalHitResolver.get_recommended_zone_for_intent(dc.player, crawler, ContentRegistry.get_weapon_art(aid))
			dc.turn_manager.request_action({"type": "weapon_art", "art_id": aid, "target_pos": wt, "target_region": String(rz.get("zone_id", ""))})
		elif ak == "recover_stamina":
			dc.turn_manager.request_action({"type": "recover_stamina"})
		else:
			dc.turn_manager.request_action({"type": "wait"})
	_assert(crawler.is_dead and dc.player.current_hp == start_hp_adv,
		"Following CombatAdvisor.recommend() defeats enemy with 0 HP damage (%d/%d HP in %d steps)" % [dc.player.current_hp, start_hp_adv, loop_guard])

	# Also test against an interrupt-resistant committed enemy where evasion MUST beat attacks!
	var res_foe := dc._spawn_enemy(&"containment_brute", dc.player.grid_pos + Vector2i(1, 0))
	res_foe.alerted = true
	dc.refresh_visibility()
	EnemyIntentService.declare_intent(res_foe, dc.grid, "enemy_melee", "Heavy Slam", dc.player, [dc.player.grid_pos], "melee", 12, 90, &"blunt", 45, dc.turn_manager.global_tick, {"interruptible": false})
	var adv_res := CombatAdvisor.recommend(dc.grid, dc.player, dc.enemies, dc.turn_manager.global_tick, dc.visible_cells)
	_assert(String(adv_res.get("action_kind", "")) in ["move", "dash"] or String(adv_res.get("title", "")).contains("Parry") or String(adv_res.get("title", "")).contains("Guard"),
		"CombatAdvisor picks evasion/defence against uninterruptible 45t strike (got: %s)" % String(adv_res.get("title", "")))
	dc.grid.unregister_actor(res_foe)
	dc.enemies.erase(res_foe)
	res_foe.queue_free()

	# 2) Injury-based fighting reliably strains/impairs enemy parts BEFORE enemy dies!
	var crawler2 := dc._spawn_enemy(&"spore_crawler", dc.player.grid_pos + Vector2i(1, 0))
	crawler2.anatomy_state.discovery_tier = "characterized"
	crawler2.next_ready_tick = dc.turn_manager.global_tick + 200
	var sens_before := int(crawler2.anatomy_state.get_region("sensory_cluster").get("integrity", 16))
	dc.turn_manager.request_action({"type": "weapon_art", "art_id": &"sword_lunge", "target_pos": crawler2.grid_pos, "target_region": "sensory_cluster"})
	_assert(not crawler2.is_dead, "Single sword_lunge does not insta-kill crawler before injury takes effect")
	var sens_after_st := String(crawler2.anatomy_state.get_region("sensory_cluster").get("state", "normal"))
	_assert(sens_after_st != "normal" and int(crawler2.anatomy_state.get_region("sensory_cluster").get("integrity", 16)) < sens_before,
		"Targeted melee hit visually strains/impairs enemy Sensory Cluster mid-fight (%s)" % sens_after_st)

	# 3) Enemy hit on player emits body_region_hit telemetry & populates HUD hit feedback banner
	var seen_reg_hit := [false]
	var conn := func(ev: PresentationEvent) -> void:
		if ev.event_type == &"body_region_hit" and ev.target_id == "player":
			seen_reg_hit[0] = true
			dc.hud.show_player_hit_feedback(ev)
	dc.event_bus.event_emitted.connect(conn)
	dc.combat_resolver.apply_damage(dc.player, 6, "Low Bite", crawler2.entity_id, crawler2.data.display_name, &"cut", crawler2.grid_pos, "left_leg", 0.55)
	_assert(seen_reg_hit[0], "Enemy damage to player emits body_region_hit cue cleanly")
	_assert((dc.hud._hit_feedback_lbl.text.contains("HIT:") or dc.hud._hit_feedback_lbl.text.contains("PAIN")) and dc.hud._hit_feedback_lbl.text.contains("Left Leg"),
		"HUD hit feedback toast displays exact hit body part and impact")

	# 4) Pressing [Z] on non-precision art cycles into Recommended Zone cleanly
	dc.player_controller.enter_weapon_art(&"sword_lunge")
	dc.player_controller.input_router._cycle_target_body_zone()
	var picked_z := dc.player_controller.get_input_state().selected_target_region
	_assert(picked_z != "", "Pressing [Z] on normal melee art locks onto recommended enemy zone (got: '%s')" % picked_z)

	# 5) Modal clamped within 960x540 AND AnatomyDiagramView produces ZERO overlapping boxes across all species!
	_assert(dc.hud._enemy_anatomy_modal.custom_minimum_size.x <= 820.0 and dc.hud._enemy_anatomy_modal.custom_minimum_size.y <= 460.0,
		"Enemy anatomy modal fits comfortably inside 960x540 viewport (%s)" % str(dc.hud._enemy_anatomy_modal.custom_minimum_size))
	var view := dc.hud._enemy_anatomy_view
	for anat_def: AnatomyDefinition in ContentRegistry.anatomies.values():
		var st := AnatomyState.create_from_definition(anat_def)
		view.set_snapshot_data({"anatomy_id": String(anat_def.id), "anatomy_dict": st.to_dict(), "display_name": anat_def.display_name}, true)
		var nodes := view._canvas._nodes
		for i in range(nodes.size()):
			var ri := Rect2(nodes[i]["pos"], nodes[i]["size"])
			for j in range(i + 1, nodes.size()):
				var rj := Rect2(nodes[j]["pos"], nodes[j]["size"])
				_assert(not ri.intersects(rj), "No overlapping diagram boxes in %s: '%s' vs '%s'" % [anat_def.id, String(nodes[i]["id"]), String(nodes[j]["id"])])
	crawler2.queue_free()
	dc.queue_free()
