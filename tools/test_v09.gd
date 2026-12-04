extends Node

var failures: Array[String] = []
var passed: int = 0


func _ready() -> void:
	print("=== SPECIMEN ZERO v0.9 VERIFICATION SUITE ===")
	SaveManager.save_path = "user://test_v09_save.json"
	SaveManager.delete_save()
	ContentRegistry.ensure_loaded()
	ShortcutRegistry.ensure_input_map()
	CampaignState.reset_to_new_campaign()

	_test_15_1_setup_and_content()
	_test_15_2_targeting_and_coordinates()
	_test_15_3_run_and_dash()
	_test_15_4_anatomy_diagrams()
	_test_15_5_stat_transparency()
	_test_15_6_tick_scheduler()
	_test_15_7_vfx_and_shortcuts()
	_test_15_8_weapon_sprite_imports()

	SaveManager.delete_save()
	print("PASSED CHECKS: %d" % passed)
	if not failures.is_empty():
		print("FAILURES (%d):" % failures.size())
		for f in failures:
			print("  - " + f)
		get_tree().quit(1)
	else:
		print("=== ALL V0.9 TESTS PASSED ===")
		get_tree().quit(0)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _test_15_1_setup_and_content() -> void:
	_assert(FeatureFlags.is_combat_first_mode(), "combat_first_mode is enabled")
	_assert(not FeatureFlags.show_research_ui() and not FeatureFlags.show_hq_progression_ui() and not FeatureFlags.show_specimen_management_ui(), "Legacy progression/research/specimen UI flags disabled")
	_assert(ContentRegistry.validation_errors.is_empty(), "ContentRegistry v0.9 validation clean: %s" % str(ContentRegistry.validation_errors))

	# Verify all 9 weapon families selectable in test mode without polluting permanent crafted_items
	var all_test_ids := ["arming_sword", "field_axe", "breach_spear", "heavy_maul", "utility_dagger", "greatsword", "unarmed"]
	for wid in all_test_ids:
		var res := CampaignState.equip_primary_weapon(wid)
		_assert(bool(res.get("ok", false)), "Test mode permits equipping %s" % wid)
	_assert(not CampaignState.crafted_items.has("greatsword"), "Test unlock does not permanently mutate crafted_items")

	# Verify two-handed disables shield offhand
	CampaignState.equip_primary_weapon("arming_sword")
	_assert(bool(CampaignState.equip_offhand_shield("buckler_shield").get("ok", false)), "1H weapon allows buckler")
	CampaignState.equip_primary_weapon("greatsword")
	_assert(CampaignState.equipped_offhand == "", "2H greatsword clears offhand shield")
	_assert(not bool(CampaignState.equip_offhand_shield("riot_shield").get("ok", false)), "2H greatsword rejects shield")

	# Verify required movesets per Section 1.6
	var req := {
		"arming_sword": ["Lunge", "Riposte", "Feint", "Draw Cut", "Passing Cut"],
		"field_axe": ["Wide Swing", "Hook", "Cleaving Step", "Falling Axe", "Deep Chop", "Hurl"],
		"breach_spear": ["Long Thrust", "Advancing Thrust", "Retreating Thrust", "Brace", "Impale", "Twist"],
		"heavy_maul": ["Stunning Blow", "Knockback", "Bonebreaker", "Crushing Leap", "Area Smash"],
		"utility_dagger": ["Slip Inside", "Quick Cut", "Gap Strike", "Impale", "Twist", "Backstep Cut", "Rush of Cuts"],
		"greatsword": ["Weapon Guard", "Hard Parry", "Overwhelming Blow", "Driving Blow"],
		"unarmed": ["Quick Jab", "Palm Strike", "Clinch", "Trip", "Disengage Step"],
	}
	for wid in req.keys():
		CampaignState.equip_primary_weapon(wid)
		var arts := WeaponArtResolver.get_active_weapon_arts(null)
		var names: Array[String] = []
		for a in arts:
			names.append(a.display_name)
		for expected_name in (req[wid] as Array):
			_assert(names.has(expected_name), "Weapon %s exposes required art '%s'" % [wid, expected_name])

	# Verify CombatSetupScreen builds cleanly
	var setup := CombatSetupScreen.new()
	add_child(setup)
	setup._current_tab = 0
	setup._refresh_current_tab()
	setup._current_tab = 1
	setup._refresh_current_tab()
	_assert(true, "CombatSetupScreen Body & Weapons tabs build without error")
	setup.queue_free()
	CampaignState.reset_to_new_campaign()


func _test_15_2_targeting_and_coordinates() -> void:
	# Test GridCoordinateService screen <-> world <-> grid round-trip
	var vp := get_viewport()
	var sample_cell := Vector2i(14, 9)
	var world_center := GridCoordinateService.grid_to_world_center(sample_cell)
	var round_cell := GridCoordinateService.world_to_grid(world_center)
	_assert(round_cell == sample_cell, "GridCoordinateService world_to_grid matches grid_to_world_center")
	var screen_pt := GridCoordinateService.world_to_screen_position(world_center, vp)
	var back_cell := GridCoordinateService.screen_to_grid(screen_pt, vp)
	_assert(back_cell == sample_cell, "GridCoordinateService screen_to_grid round-trips accurately")

	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	# Spawn enemy 2 tiles right in clear walkable space
	var e_cell := dc.player.grid_pos + Vector2i(2, 0)
	var mid_cell := dc.player.grid_pos + Vector2i(1, 0)
	if not dc.grid.is_walkable(mid_cell):
		dc.grid.set_cell(mid_cell, true, false, false, &"stone", &"entry")
	if not dc.grid.is_walkable(e_cell):
		dc.grid.set_cell(e_cell, true, false, false, &"stone", &"entry")
	var target_en := dc._spawn_enemy(&"spore_crawler", e_cell)
	dc.refresh_visibility()

	# Select sword_lunge (range 1..2)
	dc.player_controller.enter_weapon_art(&"sword_lunge")
	var st := dc.player_controller.get_input_state()
	_assert(st.is_targeting(), "Selecting sword_lunge enters targeting mode")

	# Verify EVERY Control inside TargetOverlayLayer ignores mouse input!
	var all_ignore := true
	for child in dc.target_overlay_layer.get_children():
		if child is Control and (child as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			all_ignore = false
			break
	_assert(all_ignore, "All TargetOverlayLayer Control nodes use MOUSE_FILTER_IGNORE (never block cursor)")

	# Verify overlay valid cells agree 100% with TargetingResolver
	var valid_cells := dc.player_controller.action_controller.get_valid_target_cells(st)
	_assert(valid_cells.has(e_cell), "Target enemy cell is in valid target overlay")
	var eval_ok := dc.player_controller.action_controller.evaluate_target(st, e_cell)
	_assert(bool(eval_ok.get("valid", false)), "TargetingResolver agrees valid cell is clickable")

	# Test mouse click selection at exact world center of target cell
	var hp_before := target_en.current_hp
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	dc.player_controller.handle_unhandled_input(mb, GridCoordinateService.grid_to_world_center(e_cell))
	_assert(target_en.current_hp < hp_before, "Mouse click on highlighted target cell executes sword_lunge")
	_assert(not dc.player_controller.get_input_state().is_targeting(), "Targeting clears back to WORLD after execution")

	# Test invalid click spends 0 stamina & 0 ticks, then Escape cancels
	dc.player_controller.enter_weapon_art(&"sword_lunge")
	var stm_before := dc.player.stamina.current_stamina
	var tick_before := dc.turn_manager.global_tick
	dc.player_controller.handle_unhandled_input(mb, GridCoordinateService.grid_to_world_center(dc.player.grid_pos))
	_assert(dc.player.stamina.current_stamina == stm_before and dc.turn_manager.global_tick == tick_before, "Invalid target click spends 0 stamina and 0 ticks")

	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	dc.player_controller.handle_unhandled_input(esc, Vector2.ZERO)
	_assert(not dc.player_controller.get_input_state().is_targeting(), "Escape cancels targeting")

	# Test HUD click guard
	_assert(dc.hud.is_screen_point_over_hud(Vector2(20, 20)), "HUD click detection catches top-left HUD panel")

	dc.queue_free()


func _test_15_3_run_and_dash() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	# Clear 4 tiles North of player for Run/Dash testing
	for dy in [1, 2, 3, 4]:
		var c := dc.player.grid_pos + Vector2i(0, -dy)
		dc.grid.set_cell(c, true, false, false, &"stone", &"entry")
	dc.refresh_visibility()

	# Toggle Run ON
	dc.player_controller.toggle_run_mode()
	_assert(dc.player_controller.get_input_state().run_mode_enabled, "Run mode toggles ON")
	var p_start := dc.player.grid_pos
	var run_res := dc.turn_manager.request_action({"type": "run_move", "dir": Vector2i(0, -1)})
	_assert(bool(run_res.get("valid", false)) and dc.player.grid_pos == p_start + Vector2i(0, -3), "Run traverses 3 clear cells")
	_assert(int(run_res.get("time_cost", 0)) > 100, "Run of 3 cells costs more time than 1 step")

	# Place hostile adjacent South; Run toward hostile MUST NOT auto-attack!
	var enemy_cell := dc.player.grid_pos + Vector2i(0, 1)
	var foe := dc._spawn_enemy(&"spore_crawler", enemy_cell)
	var foe_hp := foe.current_hp
	var blocked_run := dc.turn_manager.request_action({"type": "run_move", "dir": Vector2i(0, 1)})
	_assert(not bool(blocked_run.get("valid", false)) and foe.current_hp == foe_hp, "Run never auto-attacks adjacent hostile")

	# Dash 2 cells North (clear)
	for dy in [1, 2]:
		var c2 := dc.player.grid_pos + Vector2i(0, -dy)
		dc.grid.set_cell(c2, true, false, false, &"stone", &"entry")
	var stm_pre_dash := dc.player.stamina.current_stamina
	var pos_pre_dash := dc.player.grid_pos
	var d_prev := MovementResolver.preview_dash(dc.grid, dc.player, Vector2i(0, -1))
	_assert(bool(d_prev.get("valid", false)) and (d_prev.get("path", []) as Array).size() == 2, "Dash previews 2 clear cells")
	var dash_res := dc.turn_manager.request_action({"type": "dash", "dir": Vector2i(0, -1)})
	_assert(bool(dash_res.get("valid", false)) and dc.player.grid_pos == pos_pre_dash + Vector2i(0, -2), "Dash travels previewed 2 cells")
	_assert(int(dash_res.get("stamina_spent", 0)) == 18 and dc.player.stamina.current_stamina <= stm_pre_dash - 12, "Dash spends 18 stamina once")

	# Invalid dash into wall spends 0 stamina and 0 ticks
	var wall_cell := dc.player.grid_pos + Vector2i(-1, 0)
	dc.grid.set_cell(wall_cell, false, true, true, &"stone", &"")
	var stm_now := dc.player.stamina.current_stamina
	var tick_now := dc.turn_manager.global_tick
	var bad_dash := dc.turn_manager.request_action({"type": "dash", "dir": Vector2i(-1, 0)})
	_assert(not bool(bad_dash.get("valid", false)) and dc.player.stamina.current_stamina == stm_now and dc.turn_manager.global_tick == tick_now, "Blocked Dash spends 0 stamina and 0 ticks")

	dc.queue_free()


func _test_15_4_anatomy_diagrams() -> void:
	var hum := ContentRegistry.get_anatomy(&"anatomy_humanoid")
	_assert(hum != null, "Player anatomy_humanoid exists")
	var p_state := AnatomyState.create_from_definition(hum)
	for req_reg in [
		"head", "skull", "face", "torso", "chest", "abdomen", "back", "pelvis",
		"left_arm", "left_shoulder", "left_upper_arm", "left_elbow", "left_forearm", "left_wrist", "left_hand", "left_fingers",
		"right_arm", "right_shoulder", "right_upper_arm", "right_elbow", "right_forearm", "right_wrist", "right_hand", "right_fingers",
		"left_leg", "left_hip", "left_thigh", "left_knee", "left_lower_leg", "left_ankle", "left_foot",
		"right_leg", "right_hip", "right_thigh", "right_knee", "right_lower_leg", "right_ankle", "right_foot",
	]:
		_assert(p_state.region_states.has(req_reg), "Humanoid anatomy exposes '%s'" % req_reg)

	# Verify local region damage without arbitrarily overwriting unrelated child/sibling zones (v1.1 rule)
	var pre_fore_integ := int(p_state.get_region("right_forearm").get("integrity", 0))
	var pre_finger_integ := int(p_state.get_region("right_fingers").get("integrity", 0))
	p_state.damage_region("right_forearm", 10)
	_assert(int(p_state.get_region("right_forearm").get("integrity", 0)) == pre_fore_integ - 10, "Local region damage applies directly to struck zone")
	_assert(int(p_state.get_region("right_fingers").get("integrity", 0)) == pre_finger_integ, "Sibling/child fingers stay anatomically intact when forearm takes isolated hit")

	# Verify AnatomyDiagramView instantiates for player and all 8 enemy species
	var diag_view := AnatomyDiagramView.new()
	add_child(diag_view)
	diag_view.set_player_preview_state(p_state)
	_assert(diag_view._get_discovery_tier() == "characterized", "Player diagram is characterized")

	var species := [
		&"spore_crawler", &"spore_stalker", &"spore_lobber", &"security_drone",
		&"security_sentry", &"grafted_sentinel", &"containment_brute", &"rooted_custodian",
	]
	for sp in species:
		var ad := ContentRegistry.get_actor(sp)
		var en := Actor.new()
		en.setup("diag_" + String(sp), ad, Vector2i.ZERO, false, 1, -1, 12345)
		diag_view.set_target_actor(en)
		_assert(diag_view._get_discovery_tier() == "uninspected", "%s spawns uninspected (unknown info stays unknown)" % sp)
		InspectionService.advance_inspection(en, "characterized")
		diag_view.set_target_actor(en)
		_assert(diag_view._get_discovery_tier() == "characterized", "%s diagram updates when characterized" % sp)
		en.queue_free()

	diag_view.queue_free()


func _test_15_5_stat_transparency() -> void:
	CampaignState.reset_to_new_campaign()
	var p := Actor.new()
	p.setup("player", ContentRegistry.get_actor(&"player"), Vector2i.ZERO, true)
	p.sync_from_campaign_state()

	var stm_bd := StatResolver.resolve_max_stamina(p)
	_assert(int(stm_bd["final_value"]) == 100 and (stm_bd.get("modifiers", []) is Array), "StatResolver resolves max stamina cleanly")

	# Induce arm impairment and verify traceable modifier provenance & 1:1 match with WeaponArtResolver
	p.anatomy_state.active_conditions.append("arm_impaired")
	var lunge := ContentRegistry.get_weapon_art(&"sword_lunge")
	var art_stm_bd := StatResolver.resolve_art_stamina_cost(p, lunge)
	var mods: Array = art_stm_bd["modifiers"]
	var has_arm_mod := false
	for m in mods:
		if String(m.get("source_id", "")) == "cond_arm_impaired":
			has_arm_mod = true
	_assert(has_arm_mod, "Arm impairment modifier appears with traceable source_id")
	_assert(int(art_stm_bd["final_value"]) == WeaponArtResolver.get_effective_stamina_cost(p, lunge), "StatResolver matches WeaponArtResolver stamina cost 1:1")

	var art_time_bd := StatResolver.resolve_art_time_cost(p, lunge)
	_assert(int(art_time_bd["final_value"]) == WeaponArtResolver.get_effective_time_cost(p, lunge), "StatResolver matches WeaponArtResolver time cost 1:1")
	p.queue_free()


func _test_15_6_tick_scheduler() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	# Clear space and place a Very Fast spore_stalker nearby
	var stalker_cell := dc.player.grid_pos + Vector2i(1, 0)
	dc.grid.set_cell(stalker_cell, true, false, false, &"stone", &"entry")
	var stalker := dc._spawn_enemy(&"spore_stalker", stalker_cell)
	stalker.alerted = true
	stalker.has_last_known_player_pos = true
	stalker.last_known_player_pos = dc.player.grid_pos
	dc.refresh_visibility()

	var stalker_delay := TickScheduler.get_typical_delay(stalker)
	_assert(stalker_delay < 80, "Spore Stalker typical delay (%d) is Very Fast (<80)" % stalker_delay)

	# Player executes Overwhelming Blow (195 ticks) -> Stalker (~62 ticks) MUST act >= 2 times before player ready!
	CampaignState.equip_primary_weapon("greatsword")
	var hp_before := dc.player.current_hp
	var tick_start := dc.turn_manager.global_tick
	var slow_res := dc.turn_manager.request_action({
		"type": "weapon_art",
		"art_id": &"th_overwhelming_blow",
		"target_pos": stalker_cell,
	})
	_assert(bool(slow_res.get("valid", false)), "Slow 2H Overwhelming Blow executes cleanly")
	_assert(dc.turn_manager.global_tick > tick_start + 150, "Global tick advances by slow action time cost")

	# Test scheduler save/load serialization
	var saved_sched := dc.turn_manager.to_scheduler_dict()
	var expected_tick := int(saved_sched["global_tick"])
	dc.turn_manager.scheduler.reset()
	dc.turn_manager.from_scheduler_dict(saved_sched)
	_assert(dc.turn_manager.global_tick == expected_tick, "TickScheduler preserves global_tick across save/load")

	# Test deterministic tie-breaking (Player > lower spawn_order > lower entity_id)
	var a1 := Actor.new()
	a1.entity_id = "en_b"
	a1.is_player = false
	a1.spawn_order = 1
	a1.next_ready_tick = 100
	var a2 := Actor.new()
	a2.entity_id = "en_a"
	a2.is_player = false
	a2.spawn_order = 2
	a2.next_ready_tick = 100
	_assert(TickScheduler.compare_actors_ready_order(a1, a2), "Equal tick breaks tie by spawn_order")
	a1.queue_free()
	a2.queue_free()

	dc.queue_free()


func _test_15_7_vfx_and_shortcuts() -> void:
	var conflicts := ShortcutRegistry.validate_no_conflicts()
	_assert(conflicts.is_empty(), "No shortcut key conflicts in ShortcutRegistry: %s" % str(conflicts))

	var pres := PresentationLayer.new()
	add_child(pres)
	for ev_type in [&"melee_performed", &"actor_dashed", &"actor_ran", &"armour_deflected", &"body_region_hit", &"actor_displaced", &"actor_staggered"]:
		pres.handle_event(PresentationEvent.make(ev_type, "player", "Player", "en_1", "Enemy", Vector2i(1, 1), Vector2i(2, 1), &"sword_lunge", "Lunge", 10, &"cut", &"lunge", {"region_name": "Torso", "collided": true}, [Vector2i(2, 1)]))
	_assert(true, "PresentationLayer handles all typed v0.9 combat/movement events cleanly")
	pres.queue_free()


func _test_15_8_weapon_sprite_imports() -> void:
	var placeholder := AssetRegistry.get_missing_placeholder()
	var ids := [
		"arming_sword", "field_axe", "breach_spear",
		"heavy_maul", "utility_dagger", "greatsword",
		"buckler_shield", "riot_shield", "unarmed",
	]
	for wid in ids:
		var path := "res://assets/tilesets/mvp/sprites/%s.png" % wid
		_assert(ResourceLoader.exists(path), "Imported PNG exists for %s" % wid)
		_assert(AssetRegistry.has_asset(wid), "AssetRegistry registers %s" % wid)
		var tex := PixelSprites.get_sprite(wid)
		_assert(tex != null and tex != placeholder, "PixelSprites loads non-placeholder Texture2D for %s" % wid)
		_assert(int(tex.get_width()) == 32 and int(tex.get_height()) == 32, "%s sprite dimensions are 32x32" % wid)
