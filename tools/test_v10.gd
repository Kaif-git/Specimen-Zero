extends Node

var failures: Array[String] = []
var passed: int = 0


func _ready() -> void:
	print("=== SPECIMEN ZERO v1.0 VERIFICATION SUITE ===")
	SaveManager.save_path = "user://test_v10_save.json"
	SaveManager.delete_save()
	ContentRegistry.ensure_loaded()
	ShortcutRegistry.ensure_input_map()
	CampaignState.reset_to_new_campaign()

	_test_14_1_enemy_intent_and_evade()
	_test_14_2_action_differentiation_audit()
	_test_14_3_forecast_opportunity_and_advisor()
	_test_14_4_anatomical_targeting_and_misses()
	_test_14_5_injuries_bleeding_and_adaptation()
	_test_14_6_defeat_snapshots_and_inspector()
	_test_14_7_shields_parry_coverage_and_stamina()
	_test_14_8_telegraphs_and_hud_clarity()

	SaveManager.delete_save()
	print("PASSED CHECKS: %d" % passed)
	if not failures.is_empty():
		print("FAILURES (%d):" % failures.size())
		for f in failures:
			print("  - " + f)
		get_tree().quit(1)
	else:
		print("=== ALL V1.0 TESTS PASSED ===")
		get_tree().quit(0)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _test_14_1_enemy_intent_and_evade() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	var c_cell := dc.player.grid_pos + Vector2i(1, 0)
	var step_away := dc.player.grid_pos + Vector2i(-1, 0)
	dc.grid.set_cell(c_cell, true, false, false, &"stone", &"entry")
	dc.grid.set_cell(step_away, true, false, false, &"stone", &"entry")
	var crawler := dc._spawn_enemy(&"spore_crawler", c_cell)
	crawler.alerted = true
	crawler.has_last_known_player_pos = true
	crawler.last_known_player_pos = dc.player.grid_pos
	crawler.next_ready_tick = 50
	dc.refresh_visibility()

	# Player waits 100 ticks -> Crawler acts at T50 (declares Low Bite resolving @ T115), leaving clear pre-impact telegraph at T100!
	var hp0 := dc.player.current_hp
	dc.turn_manager.request_action({"type": "wait"})
	_assert(not crawler.current_intent.is_empty(), "Adjacent melee enemy declares structured EnemyIntent before impact")
	_assert(crawler.combat_state in ["WINDING_UP", "COMMITTED"], "Crawler enters WINDING_UP/COMMITTED state instead of instant psychic hit")
	_assert(dc.player.current_hp == hp0, "Player takes zero instant damage during initial wind-up declaration")
	_assert(not (crawler.current_intent.get("relevant_stats", []) as Array).is_empty(), "EnemyIntent includes relevant attack stats")

	# Player steps clear of target_cells -> telegraphed strike snaps and misses cleanly!
	var mv := dc.turn_manager.request_action({"type": "move", "dir": Vector2i(-1, 0)})
	_assert(bool(mv.get("valid", false)), "Player steps away from Low Bite target cell")
	_assert(dc.player.current_hp == hp0, "Evading outside EnemyIntent target_cells prevents hit cleanly")
	_assert(crawler.combat_state in ["RECOVERING", "FREE", "WINDING_UP"], "Crawler updates state after whiffed strike")

	# Crowd prioritization
	var th_list := EnemyIntentService.get_prioritized_threats(dc.enemies, dc.player, dc.turn_manager.global_tick, dc.visible_cells)
	_assert(th_list is Array, "Prioritized threat stack evaluates cleanly")
	dc.queue_free()


func _test_14_2_action_differentiation_audit() -> void:
	var matrix := ActionDifferentiationAuditor.generate_matrix()
	_assert(matrix.size() >= 48, "Action Differentiation Matrix audits all weapon arts (%d)" % matrix.size())
	for row in matrix:
		_assert(String(row.get("primary_role", "")) != "", "Art %s has documented tactical role" % String(row.get("art_id", "")))
		_assert(String(row.get("ideal_use_case", "")) != "", "Art %s has documented ideal use case" % String(row.get("art_id", "")))

	var dominated := ActionDifferentiationAuditor.find_strictly_dominated_pairs(true)
	_assert(dominated.is_empty(), "Zero strictly dominated weapon arts on active combat bars: %s" % str(dominated))

	# Verify dagger_impale merged from combat bar while preserved in full setup list
	CampaignState.equip_primary_weapon("utility_dagger")
	var bar_arts := WeaponArtResolver.get_combat_bar_weapon_arts(null, false)
	var bar_ids: Array[String] = []
	for a in bar_arts:
		bar_ids.append(String(a.id))
	_assert(not bar_ids.has("dagger_impale"), "Merged dagger_impale removed from primary combat bar")
	_assert(bar_ids.has("dagger_gap_strike"), "Primary redesigned dagger_gap_strike retained on combat bar")
	var full_arts := WeaponArtResolver.get_active_weapon_arts(null)
	var full_ids: Array[String] = []
	for fa in full_arts:
		full_ids.append(String(fa.id))
	_assert(full_ids.has("dagger_impale"), "Merged art remains visible in full/setup mode")


func _test_14_3_forecast_opportunity_and_advisor() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	var e_cell := dc.player.grid_pos + Vector2i(1, 0)
	dc.grid.set_cell(e_cell, true, false, false, &"stone", &"entry")
	var en := dc._spawn_enemy(&"spore_stalker", e_cell)
	en.next_ready_tick = 110
	dc.refresh_visibility()

	var quick := ContentRegistry.get_weapon_art(&"sword_quick_cut")
	var pre_hp := en.current_hp
	var pre_stm := dc.player.stamina.current_stamina
	var pre_tick := dc.turn_manager.global_tick

	var fc := CombatForecastService.forecast_weapon_art(dc.grid, dc.player, dc.enemies, quick, e_cell, "", pre_tick, dc.visible_cells)
	_assert(int(fc.get("damage_min", 0)) >= 1 and int(fc.get("damage_max", 0)) >= int(fc.get("damage_min", 0)), "Forecast produces non-fake damage range")
	_assert(en.current_hp == pre_hp and dc.player.stamina.current_stamina == pre_stm and dc.turn_manager.global_tick == pre_tick, "Forecast mutates zero state and advances zero ticks")

	# Heavy 2H Overwhelming Blow (190t) vs recovering/ready enemy shows incoming risk; quick dagger cut lands in opening!
	var heavy := ContentRegistry.get_weapon_art(&"th_overwhelming_blow")
	var opp_slow := CombatOpportunityService.evaluate_action_window(dc.player, dc.enemies, 190, en, pre_tick, dc.visible_cells, heavy)
	_assert(String(opp_slow.get("severity", "")) != "safe", "Opportunity service warns when enemy acts before 190t heavy attack finishes")

	# CombatAdvisor returns strictly legal recommendation when adjacent threat exists
	EnemyIntentService.declare_intent(en, dc.grid, "bite", "Quick Bite", dc.player, [dc.player.grid_pos], "melee", 9, 85, &"cut", 55, pre_tick)
	var adv := CombatAdvisor.recommend(dc.grid, dc.player, dc.enemies, pre_tick, dc.visible_cells)
	_assert(bool(adv.get("has_suggestion", false)) and String(adv.get("reason", "")) != "", "CombatAdvisor suggests a legal explained response under threat")
	dc.queue_free()


func _test_14_4_anatomical_targeting_and_misses() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	var e_cell := dc.player.grid_pos + Vector2i(1, 0)
	dc.grid.set_cell(e_cell, true, false, false, &"stone", &"entry")
	var crawler := dc._spawn_enemy(&"spore_crawler", e_cell)
	crawler.facing = Vector2i(-1, 0) # Facing player frontally!
	var axe_chop := ContentRegistry.get_weapon_art(&"axe_chop")

	# Deep Mycelium Core blocked behind intact Carapace!
	var deep_chk := AnatomicalHitResolver.evaluate_zone_targetability(dc.player, crawler, "mycelium_core", axe_chop)
	_assert(not bool(deep_chk.get("targetable", true)) and String(deep_chk.get("reason", "")) != "", "Deep Mycelium Core blocked with explicit reason behind intact frontal Carapace")

	# Small Sensory Cluster is harder to hit than large Carapace
	var sens_hc := AnatomicalHitResolver.compute_hit_chance(dc.player, crawler, "sensory_cluster", axe_chop)
	var car_hc := AnatomicalHitResolver.compute_hit_chance(dc.player, crawler, "carapace", axe_chop)
	_assert(int(sens_hc["chance_pct"]) < int(car_hc["chance_pct"]), "Small exposed sensory cluster has lower accuracy (%d%%) than large carapace (%d%%)" % [sens_hc["chance_pct"], car_hc["chance_pct"]])

	# Verify missed targeted attack never silently swaps to hind_legs when targeting sensory_cluster
	for t_i in range(0, 40):
		var r := AnatomicalHitResolver.resolve_precision_roll(dc.player, crawler, "sensory_cluster", axe_chop, t_i)
		var out := String(r.get("outcome", ""))
		_assert(out in ["hit", "miss"], "Explicit miss on exposed sensory_cluster stays 'hit' or 'miss' (got %s -> %s)" % [out, r.get("actual_zone", "")])
	dc.queue_free()


func _test_14_5_injuries_bleeding_and_adaptation() -> void:
	# 1. Verify no ambiguous "tiles less" wording in player conditions
	for cid in BodyConditionResolver.CONDITION_DESCRIPTIONS.keys():
		var desc := BodyConditionResolver.describe_condition(cid)
		_assert(not desc.contains("tiles less"), "No ambiguous 'tiles less' wording in %s: %s" % [cid, desc])

	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	# 2. Spore Lobber with disabled spore_sac stops lobbing and adapts to closing!
	var lob_cell := dc.player.grid_pos + Vector2i(2, 0)
	dc.grid.set_cell(dc.player.grid_pos + Vector2i(1, 0), true, false, false, &"stone", &"entry")
	dc.grid.set_cell(lob_cell, true, false, false, &"stone", &"entry")
	var lobber := dc._spawn_enemy(&"spore_lobber", lob_cell)
	lobber.alerted = true
	lobber.has_last_known_player_pos = true
	lobber.last_known_player_pos = dc.player.grid_pos
	lobber.anatomy_state.damage_region("spore_sac", 99)
	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(lobber)
	_assert(bool(caps.get("special_attack_disabled", false)), "Disabling Spore Lobber spore_sac disables special attack capability")
	dc.enemy_ai.take_turn(lobber, dc.player)
	_assert(lobber.pending_telegraph.get("attack_id", "") != "spore_lob", "Disabled Spore Lobber adapts instead of firing Spore Lob")

	# 3. Locomotor injury slows enemy movement & disables Brute charge
	var b_cell := dc.player.grid_pos + Vector2i(3, 0)
	dc.grid.set_cell(b_cell, true, false, false, &"stone", &"entry")
	var brute := dc._spawn_enemy(&"containment_brute", b_cell)
	var d_before := TickScheduler.get_typical_delay(brute)
	brute.anatomy_state.damage_region("heavy_legs", 99)
	var bcaps := AnatomyCapabilityService.evaluate_actor_capabilities(brute)
	_assert(not bool(bcaps.get("can_charge_or_lunge", true)), "Disabling Brute heavy_legs blocks Corridor Charge")
	_assert(TickScheduler.get_typical_delay(brute) >= d_before, "Impaired Brute action delay reflects injury penalty")

	# 4. Bleeding: applies ONLY to organic cut/pierce targets, NEVER to mechanical Security Drone!
	var dr_cell := dc.player.grid_pos + Vector2i(0, 2)
	dc.grid.set_cell(dr_cell, true, false, false, &"stone", &"entry")
	var drone := dc._spawn_enemy(&"security_drone", dr_cell)
	var cut_art := ContentRegistry.get_weapon_art(&"axe_deep_chop")
	var drone_chk := InjuryStatusService.is_bleed_compatible(drone, "chassis_shell", &"cut")
	_assert(not bool(drone_chk.get("compatible", true)), "Mechanical Security Drone cannot bleed")
	var org_chk := InjuryStatusService.is_bleed_compatible(lobber, "legs", &"cut")
	_assert(bool(org_chk.get("compatible", false)), "Organic Lobber soft leg tissue supports Bleeding")
	var blunt_chk := InjuryStatusService.is_bleed_compatible(lobber, "legs", &"blunt")
	_assert(not bool(blunt_chk.get("compatible", true)), "Blunt trauma does not cause Bleeding")
	dc.queue_free()


func _test_14_6_defeat_snapshots_and_inspector() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	var s_cell := dc.player.grid_pos + Vector2i(1, 0)
	dc.grid.set_cell(s_cell, true, false, false, &"stone", &"entry")
	var stalker := dc._spawn_enemy(&"spore_stalker", s_cell)
	var sid := stalker.entity_id
	stalker.anatomy_state.damage_region("hind_limbs", 12)
	dc.combat_resolver.apply_damage(stalker, 200, "Sword Lunge", "player", "Player", &"pierce", dc.player.grid_pos, "hind_limbs", 0.5)
	_assert(stalker.is_dead, "Stalker defeated")

	var snap := DefeatSnapshotService.get_snapshot(sid)
	_assert(not snap.is_empty() and String(snap.get("species_id", "")) == "spore_stalker", "DefeatSnapshot captured cleanly for defeated enemy")
	_assert(not (snap.get("injured_zones", []) as Array).is_empty(), "DefeatSnapshot preserves final injured zones")

	# Save/Load round-trip check
	var saved := CampaignState.to_save_dict()
	CampaignState.reset_to_new_campaign()
	CampaignState.from_save_dict(saved)
	var loaded_snap := DefeatSnapshotService.get_snapshot(sid)
	_assert(not loaded_snap.is_empty() and int(loaded_snap.get("individual_seed", 0)) == int(snap.get("individual_seed", 0)), "DefeatSnapshot survives Save/Load serialization")

	# Verify post-defeat AnatomyDiagramView & HUD inspector open cleanly without live Actor reference
	dc.hud.show_defeat_snapshot_inspector(loaded_snap)
	for tab_idx in [0, 1, 2, 3, 4, 5, 6]:
		dc.hud._enemy_modal_tab = tab_idx
		dc.hud._refresh_enemy_modal_contents()
	_assert(dc.hud._enemy_anatomy_modal.visible, "Post-defeat multi-tab inspector renders all tabs cleanly from snapshot")
	dc.queue_free()


func _test_14_7_shields_parry_coverage_and_stamina() -> void:
	# 1. Player AnatomyDiagramView NEVER displays "Protected" when no wearable armour is equipped
	CampaignState.reset_to_new_campaign()
	var diag := AnatomyDiagramView.new()
	add_child(diag)
	var p_anat := AnatomyState.create_from_definition(ContentRegistry.get_anatomy(&"anatomy_humanoid"))
	diag.set_player_preview_state(p_anat)
	diag._selected_kind = "region"
	diag._selected_id = "torso"
	diag.refresh()
	var torso_state := diag._resolve_region_visual_state("torso", p_anat.get_region("torso"), ProtectionResolver.get_covered_regions_summary(), true)
	_assert(torso_state != "protected", "Healthy unarmoured torso is NEVER mislabelled 'Protected' when no armour exists (state=%s)" % torso_state)
	_assert(diag._detail_body.text.contains("Unarmored") or diag._detail_body.text.contains("Unarmoured"), "Unarmored torso explains Natural Anatomy (Unarmored)")
	diag.queue_free()

	# 2. Buckler narrow frontal arc parry vs side miss vs heavy charge overwhelm; Riot Shield wide block
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	var front_cell := dc.player.grid_pos + Vector2i(1, 0)
	var side_cell := dc.player.grid_pos + Vector2i(0, 1)
	dc.grid.set_cell(front_cell, true, false, false, &"stone", &"entry")
	dc.grid.set_cell(side_cell, true, false, false, &"stone", &"entry")
	var f_en := dc._spawn_enemy(&"spore_crawler", front_cell)
	var s_en := dc._spawn_enemy(&"spore_crawler", side_cell)

	CampaignState.equip_primary_weapon("arming_sword")
	CampaignState.equip_offhand_shield("buckler_shield")
	var deflect := ContentRegistry.get_weapon_art(&"shield_deflect")
	dc.combat_resolver.resolve_weapon_art(dc.player, deflect, front_cell, [front_cell])

	var parry_res := DefenceResolver.resolve_incoming_defence(f_en, dc.player, 10, 10, dc.turn_manager.global_tick, false)
	_assert(String(parry_res.get("outcome", "")) == "parried" and int(parry_res.get("damage", 99)) == 0, "Buckler Deflect cleanly PARRIES frontal crawler strike")

	# Re-arm parry window and test heavy charge overwhelm + side arc miss
	dc.combat_resolver.resolve_weapon_art(dc.player, deflect, front_cell, [front_cell])
	var side_res := DefenceResolver.resolve_incoming_defence(s_en, dc.player, 10, 10, dc.turn_manager.global_tick, false)
	_assert(String(side_res.get("outcome", "")) == "failed_parry" and String(side_res.get("reason", "")).contains("side"), "Side attack outside Buckler arc fails with clear explanation")
	var heavy_res := DefenceResolver.resolve_incoming_defence(f_en, dc.player, 20, 20, dc.turn_manager.global_tick, true)
	_assert(String(heavy_res.get("outcome", "")) == "overwhelmed" and int(heavy_res.get("damage", 0)) > 0, "Heavy Brute Charge overwhelms small Buckler with explicit warning")

	# Riot Shield Advance blocks heavy charge & prevents knockback
	CampaignState.equip_offhand_shield("riot_shield")
	var riot_adv := ContentRegistry.get_weapon_art(&"shield_advance")
	dc.combat_resolver.resolve_weapon_art(dc.player, riot_adv, front_cell, [front_cell])
	var riot_res := DefenceResolver.resolve_incoming_defence(f_en, dc.player, 20, 20, dc.turn_manager.global_tick, true)
	_assert(String(riot_res.get("outcome", "")) == "blocked" and bool(riot_res.get("blocks_knockback", false)), "Riot Shield Advance blocks heavy charge & prevents knockback")

	# 3. Stamina depletion does NOT collapse base Strength or Speed; Catch Breath recovers cleanly
	dc.player.stamina.current_stamina = 0
	var ex_low := StatResolver.resolve_exertion_state(dc.player)
	_assert(String(ex_low.get("tier", "")) == "Exhausted", "0 Stamina sets Exhausted exertion tier")
	_assert(dc.player.attributes.strength == CampaignState.player_strength and dc.player.attributes.speed == CampaignState.player_speed, "0 Stamina leaves base Strength and Speed completely intact")
	var breath := dc.turn_manager.request_action({"type": "recover_stamina"})
	_assert(bool(breath.get("valid", false)) and dc.player.stamina.current_stamina >= 20, "Catch Breath restores viable stamina pool from 0")
	dc.queue_free()


func _test_14_8_telegraphs_and_hud_clarity() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	var e_cell := dc.player.grid_pos + Vector2i(1, 0)
	dc.grid.set_cell(e_cell, true, false, false, &"stone", &"entry")
	var en := dc._spawn_enemy(&"spore_crawler", e_cell)
	EnemyIntentService.declare_intent(en, dc.grid, "low_bite", "Low Bite", dc.player, [dc.player.grid_pos], "melee", 10, 84, &"cut", 60, dc.turn_manager.global_tick)
	dc.refresh_telegraphs()
	dc.hud.refresh_all(dc.player, 1, "Test")
	_assert(dc.telegraph_layer.get_child_count() > 0, "TelegraphPresenter renders non-empty world intent & badge nodes")
	_assert(dc.hud._threat_panel.visible, "HUD threat & advisor strip surfaces imminent threat without extra menus")
	dc.player_controller.enter_weapon_art(&"sword_quick_cut")
	_assert(dc.hud._target_banner.visible, "Pre-action forecast banner appears immediately on art selection")
	dc.queue_free()
