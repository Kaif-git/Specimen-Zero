extends Node

var _stage := 0
var _frames := 0
var _main: MainController
var _failed := false


func _ready() -> void:
	SaveManager.save_path = "user://test_specimen_zero_v07_save.json"
	SaveManager.delete_save()
	CampaignState.reset_to_new_campaign()
	CampaignState.update_setting("reduced_animation", true)


func _process(_delta: float) -> void:
	if _failed:
		return
	_frames += 1
	if _stage == 0 and _frames >= 2:
		var main_packed: PackedScene = load("res://scenes/main/Main.tscn")
		_main = main_packed.instantiate() as MainController
		get_tree().root.add_child(_main)
		_stage = 1
		_frames = 0
	elif _stage == 1 and _frames >= 3:
		SceneRouter.go_to_dungeon()
		_stage = 2
		_frames = 0
	elif _stage == 2 and _frames >= 4:
		var dc := _get_dungeon()
		_assert_true(dc != null, "DungeonController must exist for WP1 tests")
		if _failed:
			return
		_run_wp1_input_tests(dc)
		if not _failed:
			_run_wp3_wp4_combat_presentation_tests(dc)
		if not _failed:
			_run_wp5_wp6_asset_and_gen_tests(dc)
		if not _failed:
			_run_wp7_wp8_remains_capture_tests(dc)
		if not _failed:
			_run_wp10_dungeon_onboarding_and_controls_check(dc)
		if not _failed:
			SceneRouter.go_to_headquarters()
			_stage = 3
			_frames = 0
	elif _stage == 3 and _frames >= 3:
		_run_wp9_hq_world_tests()
		var wp10_ok := false
		if not _failed:
			wp10_ok = _run_wp10_onboarding_migration_tests()
		_assert_true(wp10_ok, "WP10 migration/onboarding suite must complete cleanly")
		if not _failed:
			print("ALL V0.7 WP1-WP10 ACCEPTANCE TESTS PASSED!")
			SaveManager.delete_save()
			var bak_v6 := SaveManager.save_path + ".v6_backup.json"
			if FileAccess.file_exists(bak_v6):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(bak_v6))
			get_tree().quit(0)


func _get_dungeon() -> DungeonController:
	var wr := _main.get_node("WorldRoot")
	if wr.get_child_count() > 0:
		return wr.get_child(0) as DungeonController
	return null


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERT FAILED: " + msg)
		get_tree().quit(1)


func _make_key(keycode_val: int, action_name: StringName = &"") -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode_val
	ev.physical_keycode = keycode_val
	ev.pressed = true
	if action_name != &"":
		# Ensure action is matched by InputEvent.is_action_pressed
		pass
	return ev


func _run_wp1_input_tests(dc: DungeonController) -> void:
	var pc := dc.player_controller
	var tm := dc.turn_manager
	var grid := dc.grid
	var player := dc.player
	var hud := dc.hud

	_assert_true(pc.get_input_state().mode == PlayerInputState.Mode.WORLD, "Initial mode must be WORLD")

	# Position player near a living enemy with clear LoS
	var target_enemy: Actor = null
	for en in dc.enemies:
		if is_instance_valid(en) and not en.is_dead and not en.data.is_boss:
			target_enemy = en
			break
	_assert_true(target_enemy != null, "Need a regular enemy for WP1 targeting tests")

	var shot_spot := Vector2i(-1, -1)
	for ofs in [Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(0, 3), Vector2i(-2, 0), Vector2i(2, 0)]:
		var cand: Vector2i = target_enemy.grid_pos + ofs
		if grid.is_walkable(cand) and grid.has_line_of_sight(cand, target_enemy.grid_pos, true):
			shot_spot = cand
			break
	_assert_true(shot_spot != Vector2i(-1, -1), "Need clear LoS spot near enemy")
	grid.move_actor(player, shot_spot)
	player.sync_visual_position(false, true)
	dc.refresh_visibility()

	# 1. Click Fire button -> enters TARGETING_ACTOR, no focus stolen
	hud._firearm_btn.emit_signal("pressed")
	_assert_true(pc.mode == PlayerController.Mode.TARGET_FIREARM, "Fire button must enter firearm targeting")
	_assert_true(pc.get_input_state().mode == PlayerInputState.Mode.TARGETING_ACTOR, "InputState must be TARGETING_ACTOR")
	_assert_true(get_viewport().gui_get_focus_owner() == null, "HUD button click must not steal keyboard focus")

	# 2. Invalid target click (out of range / empty cell) stays in targeting and spends nothing
	var turns_before := tm.turn_index
	var mag_before := CampaignState.get_firearm_mag("service_pistol")
	var invalid_cell := player.grid_pos + Vector2i(20, 0)
	var mb_invalid := InputEventMouseButton.new()
	mb_invalid.button_index = MOUSE_BUTTON_LEFT
	mb_invalid.pressed = true
	pc.handle_unhandled_input(mb_invalid, GridService.cell_to_world(invalid_cell) + Vector2(8, 8))
	_assert_true(pc.get_input_state().mode == PlayerInputState.Mode.TARGETING_ACTOR, "Invalid click must remain in TARGETING_ACTOR")
	_assert_true(tm.turn_index == turns_before, "Invalid click must consume 0 turns")
	_assert_true(CampaignState.get_firearm_mag("service_pistol") == mag_before, "Invalid click must consume 0 ammo")

	# 3. Hover updates preview without clicking
	var motion := InputEventMouseMotion.new()
	pc.handle_unhandled_input(motion, GridService.cell_to_world(target_enemy.grid_pos) + Vector2(8, 8))
	_assert_true(pc.get_input_state().hovered_cell == target_enemy.grid_pos, "Mouse motion must update hovered_cell")
	_assert_true(pc.get_input_state().hovered_target_id == target_enemy.entity_id, "Mouse motion must track hovered_target_id")

	# 4. Left-click valid enemy executes immediately without Enter and returns to WORLD
	var hp_before := target_enemy.current_hp
	var mb_valid := InputEventMouseButton.new()
	mb_valid.button_index = MOUSE_BUTTON_LEFT
	mb_valid.pressed = true
	pc.handle_unhandled_input(mb_valid, GridService.cell_to_world(target_enemy.grid_pos) + Vector2(8, 8))
	_assert_true(target_enemy.current_hp == hp_before - 5, "Left-clicking valid enemy in Fire mode must fire immediately")
	_assert_true(CampaignState.get_firearm_mag("service_pistol") == mag_before - 1, "Valid shot must spend 1 round")
	_assert_true(tm.turn_index == turns_before + 1, "Valid shot must advance turn")
	_assert_true(pc.get_input_state().mode == PlayerInputState.Mode.WORLD, "Post-shot mode must return to WORLD")

	# 5. Movement works immediately after shot (WASD and Arrow keys identical)
	var move_dir := Vector2i.ZERO
	var move_key := KEY_W
	for pair in [[Vector2i(0, -1), KEY_W], [Vector2i(0, 1), KEY_S], [Vector2i(-1, 0), KEY_A], [Vector2i(1, 0), KEY_D]]:
		if grid.is_walkable(player.grid_pos + pair[0]):
			move_dir = pair[0]
			move_key = pair[1]
			break
	_assert_true(move_dir != Vector2i.ZERO, "Need 1 adjacent walkable tile")
	var pos_before := player.grid_pos
	pc.handle_unhandled_input(_make_key(move_key), Vector2.ZERO)
	_assert_true(player.grid_pos == pos_before + move_dir, "WASD must move normally right after Fire resolution")

	# 6. Select ability -> Escape cancels -> WASD moves
	hud._ability_btns[1].emit_signal("pressed")
	_assert_true(pc.mode == PlayerController.Mode.TARGET_ABILITY, "Ability button must enter targeting")
	pc.handle_unhandled_input(_make_key(KEY_ESCAPE), Vector2.ZERO)
	_assert_true(pc.get_input_state().mode == PlayerInputState.Mode.WORLD, "Escape must cancel targeting back to WORLD")

	# 7. Select ability -> movement key cancels AND moves in the same keypress!
	hud._ability_btns[1].emit_signal("pressed")
	_assert_true(pc.mode == PlayerController.Mode.TARGET_ABILITY, "Ability button must enter targeting before move-cancel test")
	var back_dir := -move_dir
	var back_key := KEY_S if move_key == KEY_W else (KEY_W if move_key == KEY_S else (KEY_D if move_key == KEY_A else KEY_A))
	var pre_cancel_pos := player.grid_pos
	pc.handle_unhandled_input(_make_key(back_key), Vector2.ZERO)
	_assert_true(pc.get_input_state().mode == PlayerInputState.Mode.WORLD, "Movement key during targeting must return to WORLD")
	_assert_true(player.grid_pos == pre_cancel_pos + back_dir, "Movement key during targeting must cancel AND move 1 cell in same input")

	# 8. Arrow keys behave identically to WASD
	var arrow_key := KEY_UP if move_key == KEY_W else (KEY_DOWN if move_key == KEY_S else (KEY_LEFT if move_key == KEY_A else KEY_RIGHT))
	var arrow_pre := player.grid_pos
	pc.handle_unhandled_input(_make_key(arrow_key), Vector2.ZERO)
	_assert_true(player.grid_pos == arrow_pre + move_dir, "Arrow keys must have identical world movement semantics to WASD")


func _run_wp3_wp4_combat_presentation_tests(dc: DungeonController) -> void:
	var tm := dc.turn_manager
	var grid := dc.grid
	var player := dc.player
	var bus := dc.event_bus
	_assert_true(bus != null, "PresentationEventBus must be wired on DungeonController")

	# Pick an open spot in storage room with at least 3 clear horizontal tiles
	var arena_origin := Vector2i(-1, -1)
	for r in dc.active_rooms:
		if r.role == &"storage":
			for ly in range(2, r.room_size.y - 2):
				for lx in range(2, r.room_size.x - 4):
					var p := r.grid_origin + Vector2i(lx, ly)
					if grid.is_terrain_and_props_walkable(p) and grid.is_terrain_and_props_walkable(p + Vector2i(1, 0)) and grid.is_terrain_and_props_walkable(p + Vector2i(2, 0)) and grid.is_terrain_and_props_walkable(p + Vector2i(0, 1)):
						arena_origin = p
						break
				if arena_origin != Vector2i(-1, -1):
					break
			break
	_assert_true(arena_origin != Vector2i(-1, -1), "Storage room open 3x2 patch required for WP3/WP4 tests")

	# Clear nearby actors around test spot
	for dx in range(-2, 5):
		for dy in range(-2, 4):
			var c := arena_origin + Vector2i(dx, dy)
			var occ := grid.get_actor_at(c)
			if occ != null and not occ.is_player:
				grid.unregister_actor(occ)
				occ.is_dead = true
				occ.queue_free()

	grid.move_actor(player, arena_origin)
	player.sync_visual_position(false, true)
	player.current_hp = player.max_hp

	# Spawn a fresh Spore Crawler adjacent for Heavy Strike stagger test
	var crawler := dc._spawn_enemy(&"spore_crawler", arena_origin + Vector2i(1, 0))
	crawler.max_hp = 20
	crawler.current_hp = 20
	dc.refresh_visibility()

	var ev_count_before := bus.history.size()
	var heavy_res := tm.request_action({"type": "melee_action", "action_id": &"attack_heavy_strike", "target_pos": crawler.grid_pos})
	_assert_true(bool(heavy_res.get("valid", false)), "Heavy Strike must execute on adjacent crawler")
	_assert_true(crawler.current_hp == 13, "Heavy Strike must deal 7 damage (20 -> 13)")
	_assert_true(crawler.has_status("staggered"), "Heavy Strike must stagger light enemy")
	_assert_true(bus.history.size() > ev_count_before, "PresentationEventBus must record melee/damage/stagger events")

	# Sweeping Strike hits cardinal target + flank
	var sweep_flank := dc._spawn_enemy(&"spore_stalker", arena_origin + Vector2i(0, -1))
	if not grid.is_terrain_and_props_walkable(arena_origin + Vector2i(0, -1)):
		grid.unregister_actor(sweep_flank)
		sweep_flank.is_dead = true
	else:
		sweep_flank.max_hp = 12
		sweep_flank.current_hp = 12
	dc.refresh_visibility()
	var c_hp_pre_sweep := crawler.current_hp
	var sf_hp_pre_sweep := sweep_flank.current_hp if not sweep_flank.is_dead else 0
	var sweep_res := tm.request_action({"type": "melee_action", "action_id": &"attack_sweeping_strike", "target_pos": crawler.grid_pos})
	_assert_true(bool(sweep_res.get("valid", false)), "Sweeping Strike must execute")
	_assert_true(crawler.current_hp == c_hp_pre_sweep - 3, "Sweeping Strike must deal 3 physical damage to primary target")
	if not sweep_flank.is_dead:
		_assert_true(sweep_flank.current_hp == sf_hp_pre_sweep - 3, "Sweeping Strike must also hit adjacent perpendicular flank")
		grid.unregister_actor(sweep_flank)
		sweep_flank.is_dead = true
	grid.unregister_actor(crawler)
	crawler.is_dead = true

	# Spawn a Spore Lobber with pending telegraph and test Disrupting Thrust interrupt + push
	var lobber := dc._spawn_enemy(&"spore_lobber", arena_origin + Vector2i(0, 1))
	lobber.max_hp = 20
	lobber.current_hp = 20
	lobber.pending_telegraph = {"attack_id": "spore_lob", "pattern": "aoe", "label": "Spore Lob", "cells": [player.grid_pos], "damage": 2}
	dc.refresh_visibility()

	var pre_lob_pos := lobber.grid_pos
	var dis_res := tm.request_action({"type": "melee_action", "action_id": &"attack_disrupting_thrust", "target_pos": lobber.grid_pos})
	_assert_true(bool(dis_res.get("valid", false)), "Disrupting Thrust must succeed")
	_assert_true(lobber.pending_telegraph.is_empty(), "Disrupting Thrust must interrupt Spore Lobber wind-up")
	_assert_true(lobber.current_hp == 16, "Disrupting Thrust must deal 4 base damage")
	var saw_interrupt := false
	var saw_push := false
	for ev in bus.history:
		if ev.event_type == &"actor_interrupted" and ev.target_id == lobber.entity_id:
			saw_interrupt = true
		if ev.event_type == &"actor_pushed" and ev.target_id == lobber.entity_id:
			saw_push = true
	_assert_true(saw_interrupt, "Disrupting Thrust must emit actor_interrupted event")
	if grid.is_terrain_and_props_walkable(pre_lob_pos + Vector2i(0, 1)):
		_assert_true(saw_push, "Disrupting Thrust must emit actor_pushed event when destination is clear")
	grid.unregister_actor(lobber)
	lobber.is_dead = true

	# Test Lunge at 2 cardinal cells when intermediate cell is clear
	var stalker := dc._spawn_enemy(&"spore_stalker", arena_origin + Vector2i(2, 0))
	stalker.max_hp = 15
	stalker.current_hp = 15
	dc.refresh_visibility()
	var lunge_origin := player.grid_pos
	var lunge_res := tm.request_action({"type": "melee_action", "action_id": &"attack_lunge", "target_pos": stalker.grid_pos})
	_assert_true(bool(lunge_res.get("valid", false)), "Lunge must succeed when 2 cardinal cells away with clear intermediate cell")
	_assert_true(player.grid_pos == lunge_origin + Vector2i(1, 0), "Lunge must step player into adjacent intermediate cell")
	_assert_true(stalker.current_hp == 10, "Lunge must deal 5 damage")
	_assert_true(player.get_ability_cooldown("attack_lunge") == 2, "Lunge must apply 2-turn cooldown")

	# Verify EventLogPresenter formats plain-language messages without simulation prose
	var sample_ev := PresentationEvent.make(&"damage_applied", "player", "Field Scientist", "crawler_1", "Spore Crawler", player.grid_pos, crawler.grid_pos, &"service_pistol", "Service Pistol", 5, &"physical")
	var msg := EventLogPresenter.format_event(sample_ev)
	_assert_true(msg.contains("Service Pistol") and msg.contains("Spore Crawler") and msg.contains("5"), "EventLogPresenter must name cause, target, and amount")


func _run_wp5_wp6_asset_and_gen_tests(dc: DungeonController) -> void:
	AssetRegistry.ensure_loaded()
	var enemy_ids := ["spore_crawler", "spore_stalker", "spore_lobber", "security_drone", "security_sentry", "grafted_sentinel", "containment_brute", "rooted_custodian"]
	var tex_hashes: Dictionary = {}
	for eid in enemy_ids:
		_assert_true(AssetRegistry.has_asset(eid), "Enemy %s must have an asset entry" % eid)
		var tex := AssetRegistry.resolve_texture(eid)
		_assert_true(tex != null and tex != AssetRegistry.get_missing_placeholder(), "Enemy %s must resolve a real sprite" % eid)
		var img := tex.get_image()
		var sig: String = img.get_data().hex_encode() if img != null else eid
		_assert_true(not tex_hashes.has(sig), "Enemy %s must have a distinct visual from %s" % [eid, tex_hashes.get(sig, "")])
		tex_hashes[sig] = eid

	# Verify no room overlaps in live dungeon
	for i in range(dc.active_rooms.size()):
		var ra := dc.active_rooms[i]
		var rect_a := Rect2i(ra.grid_origin, ra.room_size)
		for j in range(i + 1, dc.active_rooms.size()):
			var rb := dc.active_rooms[j]
			var rect_b := Rect2i(rb.grid_origin, rb.room_size)
			_assert_true(not rect_a.intersects(rect_b), "Rooms %s and %s must not overlap" % [ra.id, rb.id])

	# Batch seed test across 10 expeditions (indices 1..10)
	var seen_archetypes_batch: Dictionary = {}
	for exp_idx in range(1, 11):
		var man := RunGenerationService.generate_manifest("test_wp6_campaign", exp_idx, [])
		var r_assign: Dictionary = man.get("room_assignments", {})
		var size_classes: Dictionary = {}
		var geoms: Dictionary = {}
		for rinfo in r_assign.values():
			size_classes[String(rinfo.get("size_class", "standard"))] = true
			geoms[String(rinfo.get("geometry_family", ""))] = true
		_assert_true(size_classes.size() >= 3, "Run %d must have >= 3 distinct room size classes (got %s)" % [exp_idx, str(size_classes.keys())])
		_assert_true(geoms.size() >= 3, "Run %d must have >= 3 distinct geometry families (got %s)" % [exp_idx, str(geoms.keys())])

		var enc_assign: Dictionary = man.get("encounter_assignments", {})
		var run_archetypes: Dictionary = {}
		var total_en := 0
		for einfo in enc_assign.values():
			var elist: Array = einfo.get("enemies", [])
			total_en += elist.size()
			for aid in elist:
				run_archetypes[String(aid)] = true
				seen_archetypes_batch[String(aid)] = true
		_assert_true(total_en >= 16 and total_en <= 22, "Run %d regular enemy count %d must stay in 16..22" % [exp_idx, total_en])
		_assert_true(run_archetypes.size() >= 4, "Run %d must feature >= 4 distinct enemy archetypes (got %s)" % [exp_idx, str(run_archetypes.keys())])

	for reg_eid in ["spore_crawler", "spore_stalker", "spore_lobber", "security_drone", "security_sentry", "grafted_sentinel", "containment_brute"]:
		_assert_true(seen_archetypes_batch.has(reg_eid), "Batch seeds must spawn regular archetype %s" % reg_eid)


func _run_wp7_wp8_remains_capture_tests(dc: DungeonController) -> void:
	var tm := dc.turn_manager
	var grid := dc.grid
	var player := dc.player

	# Find clear patch in storage
	var spot := Vector2i(-1, -1)
	for r in dc.active_rooms:
		if r.role == &"storage":
			for ly in range(2, r.room_size.y - 2):
				for lx in range(2, r.room_size.x - 4):
					var p := r.grid_origin + Vector2i(lx, ly)
					if grid.is_walkable(p) and grid.is_walkable(p + Vector2i(1, 0)) and grid.is_walkable(p + Vector2i(2, 0)):
						spot = p
						break
				if spot != Vector2i(-1, -1):
					break
			break
	_assert_true(spot != Vector2i(-1, -1), "Need open spot for WP7/WP8 tests")
	for en in dc.enemies:
		if is_instance_valid(en) and not en.is_dead and not en.data.is_boss:
			grid.unregister_actor(en)
			en.is_dead = true
			en.queue_free()
	grid.move_actor(player, spot)
	player.sync_visual_position(false, true)
	player.current_hp = player.max_hp

	# 1. Defeating enemy spawns RemainsEntity and does NOT auto-grant specimen!
	var samples_before := int(CampaignState.secured_samples.get("fungal_tissue", 0))
	var test_crawler := dc._spawn_enemy(&"spore_crawler", spot + Vector2i(1, 0))
	test_crawler.max_hp = 4
	test_crawler.current_hp = 4
	dc.refresh_visibility()
	tm.request_action({"type": "melee_action", "action_id": &"attack_quick_strike", "target_pos": test_crawler.grid_pos})
	_assert_true(test_crawler.is_dead, "Crawler must be defeated by 4 dmg Quick Strike")
	_assert_true(int(CampaignState.secured_samples.get("fungal_tissue", 0)) == samples_before, "Defeating enemy must NOT auto-grant specimen")

	var rem: RemainsEntity = null
	for ent in grid.get_entities_at(spot + Vector2i(1, 0)):
		if ent is RemainsEntity:
			rem = ent as RemainsEntity
			break
	_assert_true(rem != null, "Defeating enemy must spawn a RemainsEntity at its cell")
	_assert_true(not rem.blocks_movement(), "Remains must not silently block corridors")

	# 2. Inspecting remains is free (0 turns) and reveals condition + options
	var t_pre := tm.turn_index
	var ins_res := tm.request_action({"type": "interact", "entity": rem, "verb": &"inspect_remains"})
	_assert_true(bool(ins_res.get("valid", false)) and tm.turn_index == t_pre, "Inspecting remains must be free (0 turns)")
	_assert_true(rem.inspection_complete, "Inspect must mark inspection_complete")

	# 3. Recovering sample seals into container and secures item
	var case_before := CampaignState.run_specimen_container_used
	var rec_res := tm.request_action({"type": "interact", "entity": rem, "verb": &"recover_sample", "option_id": "recover_fungal"})
	_assert_true(bool(rec_res.get("valid", false)) and tm.turn_index == t_pre + 1, "Recovering sample must consume 1 turn")
	_assert_true(int(CampaignState.secured_samples.get("fungal_tissue", 0)) == samples_before + 1, "Recovered sample must enter secured_samples")
	_assert_true(CampaignState.run_specimen_container_used == case_before + 1, "Recovering sample must use container capacity")
	# Duplicate recovery of same option must fail
	var dup_res := tm.request_action({"type": "interact", "entity": rem, "verb": &"recover_sample", "option_id": "recover_fungal"})
	_assert_true(not bool(dup_res.get("valid", false)), "Cannot recover same option twice")

	# 4. Carry whole remains as unsecured cargo
	var carry_res := tm.request_action({"type": "interact", "entity": rem, "verb": &"carry_cargo"})
	_assert_true(bool(carry_res.get("valid", false)) and not CampaignState.run_carried_cargo.is_empty(), "Carry whole remains must populate run_carried_cargo")

	# Drop carried cargo so cargo slot is free for live capture test
	var drop_res := tm.request_action({"type": "drop_cargo"})
	_assert_true(bool(drop_res.get("valid", false)) and CampaignState.run_carried_cargo.is_empty(), "Drop cargo must free carry slot")

	# 5. Live Capture state machine: ACTIVE -> DISABLED -> CONTAINED -> SECURED
	var cap_target := dc._spawn_enemy(&"spore_stalker", spot + Vector2i(1, 0))
	cap_target.max_hp = 10
	cap_target.current_hp = 10
	dc.refresh_visibility()

	# Cannot contain active creature
	var early_contain := tm.request_action({"type": "contain_target", "target_actor": cap_target})
	_assert_true(not bool(early_contain.get("valid", false)), "Active creature cannot be contained before disabling")

	# Apply Field Stasis Net -> DISABLED
	var stasis_res := tm.request_action({"type": "capture_stasis", "target_pos": cap_target.grid_pos})
	_assert_true(bool(stasis_res.get("valid", false)) and cap_target.has_status("disabled"), "Stasis Net must disable eligible creature")

	# Contain disabled creature -> CONTAINED capsule -> Carry capsule -> Extract -> SECURED at HQ!
	var contain_res := tm.request_action({"type": "contain_target", "target_actor": cap_target})
	_assert_true(bool(contain_res.get("valid", false)), "Disabled eligible creature must contain into capsule")
	var cap_ent: RemainsEntity = null
	for ent in grid.get_entities_at(spot + Vector2i(1, 0)):
		if ent is RemainsEntity and (ent as RemainsEntity).is_contained_capsule:
			cap_ent = ent as RemainsEntity
			break
	_assert_true(cap_ent != null, "Containment must spawn visible occupied capture capsule")
	var carry_cap := tm.request_action({"type": "interact", "entity": cap_ent, "verb": &"carry_cargo"})
	_assert_true(bool(carry_cap.get("valid", false)) and String(CampaignState.run_carried_cargo.get("cargo_kind", "")) == "live_capture", "Carrying capsule must track live_capture cargo")

	# Extraction transfers capsule to HQ Recovery Bay and processes into persistent live specimen record (once-only observation)
	var summary := CampaignState.complete_expedition(true)
	_assert_true((summary.get("cargo_recovered", []) as Array).size() >= 1, "Extracted summary must list Recovered Cargo")
	_assert_true(CampaignState.hq_pending_recovery.size() >= 1, "HQ pending recovery queue must hold extracted capsule")
	var proc := CampaignState.process_hq_recovery_item(0)
	_assert_true(bool(proc.get("ok", false)), "HQ Recovery Bay must process live capture")
	_assert_true(CampaignState.captured_live_specimens.has("spore_stalker"), "Processed captive must persist in captured_live_specimens")


func _run_wp10_dungeon_onboarding_and_controls_check(dc: DungeonController) -> void:
	# Verify pause Controls & Help modal opens and closes cleanly
	_assert_true(dc.hud._controls_modal != null and not dc.hud._controls_modal.visible, "Dungeon Controls modal must start hidden")
	dc.hud.toggle_pause_menu()
	_assert_true(dc.hud._pause_modal.visible, "Pause modal must open")
	dc.hud._pause_modal.visible = false
	dc.hud._controls_modal.visible = true
	dc.hud._sync_modal_flag()
	_assert_true(dc.hud._controls_modal.visible, "Controls modal must be displayable from pause")
	dc.hud.toggle_pause_menu()
	_assert_true(not dc.hud._controls_modal.visible, "Esc/toggle_pause_menu must close Controls modal cleanly")


func _run_wp9_hq_world_tests() -> void:
	var wr := _main.get_node("WorldRoot")
	var sl := _main.get_node("UIRoot/ScreenLayer")
	var hq_world: HeadquartersWorld = wr.get_child(0) as HeadquartersWorld if wr.get_child_count() > 0 else null
	var hq: Headquarters = sl.get_child(0) as Headquarters if sl.get_child_count() > 0 else null
	_assert_true(hq_world != null, "HQ transition must instantiate HeadquartersWorld in WorldRoot")
	_assert_true(hq != null and hq.world_mode, "HQ transition must instantiate Headquarters in world_mode")
	_assert_true(not hq._panel_open and not hq_world.input_blocked, "HQ overlay must start closed so player can walk freely")

	# All 6 canonical facilities exist in walkable room tiles
	var area_set := {}
	for v in hq_world.walkable_cells.values():
		area_set[String(v)] = true
	for fac in ["Central Operations", "Laboratory", "Gym", "Library", "Armory", "Augmentation Rack"]:
		_assert_true(area_set.has(fac), "HQ world missing walkable facility: %s" % fac)

	# Every station has a valid texture and distinct ID
	_assert_true(hq_world.stations.size() >= 12, "HQ world must populate physical facility stations")
	var crawler_tex := AssetRegistry.resolve_texture("spore_crawler")
	for st in hq_world.stations:
		var spr: Sprite2D = st["sprite"]
		_assert_true(spr != null and spr.texture != null, "HQ station missing texture: %s" % String(st["id"]))
		_assert_true(spr.texture != crawler_tex, "HQ station fell back to crawler sprite: %s" % String(st["id"]))

	# Walking steps move player_cell without advancing expedition turns
	var start_cell := hq_world.player_cell
	hq_world._try_step(Vector2i(1, 0))
	_assert_true(hq_world.player_cell == start_cell + Vector2i(1, 0), "HQ walking must move player_cell")
	var walked_cell := hq_world.player_cell

	# Activating facility stations opens matching overlay and closing restores exact player_cell
	var station_checks := [
		["lab_analyzer", Headquarters.Station.LABORATORY],
		["gym_apparatus", Headquarters.Station.GYM],
		["library_shelf", Headquarters.Station.LIBRARY],
		["armory_rack", Headquarters.Station.ARMORY],
		["augment_rack", Headquarters.Station.AUGMENT_RACK],
		["project_board", Headquarters.Station.PROJECT_BOARD],
	]
	for chk in station_checks:
		var st_id := String(chk[0])
		var exp_station := int(chk[1])
		var found := {}
		for st in hq_world.stations:
			if String(st["id"]) == st_id:
				found = st
				break
		_assert_true(not found.is_empty(), "Missing HQ station %s" % st_id)
		hq_world._activate_station(found)
		_assert_true(hq._panel_open and int(hq._current_station) == exp_station, "Activating %s must open matching overlay" % st_id)
		_assert_true(hq_world.input_blocked, "Opening HQ overlay must block background HQ movement")
		hq.close_station_overlay()
		_assert_true(not hq._panel_open and not hq_world.input_blocked, "Closing HQ overlay must unblock HQ movement")
		_assert_true(hq_world.player_cell == walked_cell, "Closing HQ overlay must preserve player position")

	# Unlocking armory_ammunition_press switches Ammunition Press from locked to usable
	var press_st := {}
	for st in hq_world.stations:
		if String(st["id"]) == "armory_press":
			press_st = st
			break
	_assert_true(not press_st.is_empty(), "Armory Press station must exist")
	hq_world._activate_station(press_st)
	_assert_true(not hq._panel_open, "Locked Ammunition Press must stay closed until project unlocked")
	CampaignState.completed_headquarters_projects.append("armory_ammunition_press")
	hq_world._refresh_station_visuals()
	hq_world._activate_station(press_st)
	_assert_true(hq._panel_open and int(hq._current_station) == int(Headquarters.Station.ARMORY) and int(hq._current_armory_tab) == int(Headquarters.ArmoryTab.AMMO_PRESS), "Unlocked Ammunition Press must open Armory Press tab")
	hq.close_station_overlay()

	# HQ Controls modal works cleanly
	hq._open_controls_modal()
	_assert_true(hq._controls_modal.visible and hq_world.input_blocked, "HQ Controls modal must open and pause HQ movement")
	hq._close_controls_modal()
	_assert_true(not hq._controls_modal.visible and not hq_world.input_blocked, "Closing HQ Controls modal must restore HQ movement")


func _run_wp10_onboarding_migration_tests() -> bool:
	# 1. Onboarding step persistence across save/load
	SaveManager.delete_save()
	CampaignState.reset_to_new_campaign()
	_assert_true(not CampaignState.is_tutorial_step_done("hq_arrival"), "New campaign starts with incomplete hq_arrival")
	CampaignState.complete_tutorial_step("hq_arrival")
	CampaignState.complete_tutorial_step("tut_move")
	CampaignState.complete_tutorial_step("tut_inspect")
	CampaignState.complete_tutorial_step("tut_melee_target")
	CampaignState.complete_tutorial_step("tut_remains_recover")
	CampaignState.complete_tutorial_step("tut_hq_lab")
	CampaignState.reset_transient_run()
	_assert_true(SaveManager.load_campaign(), "Saved onboarding progress must reload")
	for sid in ["hq_arrival", "tut_move", "tut_inspect", "tut_melee_target", "tut_remains_recover", "tut_hq_lab"]:
		_assert_true(CampaignState.is_tutorial_step_done(sid), "Tutorial step %s must persist across save/load" % sid)

	# 2. v6 -> v7 Save migration preserves secured samples cleanly with zero extra samples
	var v6_save := {
		"save_version": 6,
		"campaign_credits": 145,
		"expeditions_completed": 3,
		"secured_samples": {"fungal_tissue": 2, "feral_chitin": 1},
		"owned_modules": ["optic_sensor"],
		"completed_headquarters_projects": ["lab_expansion_1"],
		"unlocked_training_focuses": ["focus_endurance"],
	}
	var sf := FileAccess.open(SaveManager.save_path, FileAccess.WRITE)
	sf.store_string(JSON.stringify(v6_save, "\t"))
	sf.close()
	CampaignState.reset_to_new_campaign()
	_assert_true(SaveManager.load_campaign(), "v6 save must load cleanly into v7")
	_assert_true(int(CampaignState.secured_samples.get("fungal_tissue", 0)) == 2 and int(CampaignState.secured_samples.get("feral_chitin", 0)) == 1, "v6 -> v7 migration must preserve exact secured_samples")
	_assert_true(CampaignState.get_total_samples() == 3, "v6 -> v7 migration must not inject free extra samples")
	_assert_true(CampaignState.campaign_credits == 145 and CampaignState.completed_headquarters_projects.has("lab_expansion_1"), "v6 -> v7 migration must preserve credits and projects")

	# 3. Death vs Extraction persistence: death keeps sealed samples while dropping unsecured carried cargo
	CampaignState.begin_expedition()
	var sealed_pre: int = int(CampaignState.get_total_samples())
	var pending_pre: int = CampaignState.hq_pending_recovery.size()
	CampaignState.secure_item("fungal_tissue", 1)
	CampaignState.run_carried_cargo = {"cargo_kind": "remains", "species_id": "spore_crawler", "species_name": "Spore Crawler"}
	var death_sum := CampaignState.complete_expedition(false)
	_assert_true(not (death_sum.get("cargo_lost", []) as Array).is_empty(), "Death summary must list lost unsecured cargo")
	_assert_true(CampaignState.get_total_samples() == sealed_pre + 1, "Death must preserve sealed secured_samples")
	_assert_true(CampaignState.hq_pending_recovery.size() == pending_pre, "Death must NOT transfer dropped unsecured cargo to HQ Recovery Bay")

	# 4. Full Starter Tutorial progression: Pre-descent Gym -> Armory -> Prepare -> Field -> Return -> Research -> Invention -> Unlocks
	CampaignState.reset_to_new_campaign()
	CampaignTutorial.restart_all()
	var t_gym := CampaignTutorial.get_hq_prompt(-1, -1)
	_assert_true(bool(t_gym.get("active", false)) and String(t_gym.get("step_id", "")) == "tut_hq_gym", "Starter tutorial begins at Gym Conditioning")
	CampaignState.select_training_focus("focus_endurance")
	var t_arm := CampaignTutorial.get_hq_prompt(-1, -1)
	_assert_true(String(t_arm.get("step_id", "")) == "tut_hq_armory", "Selecting Gym focus advances starter tutorial to Armory")
	CampaignState.complete_tutorial_step("tut_hq_armory")
	var t_prep := CampaignTutorial.get_hq_prompt(-1, -1)
	_assert_true(String(t_prep.get("step_id", "")) == "tut_hq_prepare", "Completing Armory advances starter tutorial to Prepare & Descend")
	CampaignState.begin_expedition()
	_assert_true(CampaignState.is_tutorial_step_done("tut_hq_prepare"), "Beginning expedition completes Prepare step")
	var t_move := CampaignTutorial.get_dungeon_prompt(false, false, true)
	_assert_true(bool(t_move.get("active", false)) and String(t_move.get("text", "")).contains("4/10"), "First descent starts at field move prompt")
	CampaignState.complete_tutorial_step("tut_move")
	CampaignState.complete_tutorial_step("tut_inspect")
	CampaignState.complete_tutorial_step("tut_melee_target")
	var t_rem := CampaignTutorial.get_dungeon_prompt(true, false, false)
	_assert_true(String(t_rem.get("text", "")).contains("7/10"), "Remains prompt guides sample recovery")
	CampaignState.complete_tutorial_step("tut_remains_recover")
	var t_ext := CampaignTutorial.get_dungeon_prompt(false, false, false)
	_assert_true(String(t_ext.get("text", "")).contains("Extraction"), "Recovering sample prompts returning to Extraction")
	CampaignState.secure_item("fungal_tissue", 1)
	CampaignState.complete_expedition(true)
	var t_lab := CampaignTutorial.get_hq_prompt(-1, -1)
	_assert_true(String(t_lab.get("step_id", "")) == "tut_hq_survey_analyze", "Returning with specimen prompts Lab Survey/Analyze")
	CampaignState.survey_specimen("fungal_tissue")
	var t_inv := CampaignTutorial.get_hq_prompt(-1, -1)
	_assert_true(String(t_inv.get("step_id", "")) == "tut_hq_invention", "Surveying specimen advances tutorial to Experiments & Inventions")
	CampaignState.secure_item("bio_sludge", 1)
	CampaignState.commit_experiment_v3("fungal_tissue", 1, "bio_sludge", 1, "standard_assay")
	CampaignState.complete_tutorial_step("tut_hq_invention")
	var t_unl := CampaignTutorial.get_hq_prompt(-1, -1)
	_assert_true(String(t_unl.get("step_id", "")) == "tut_hq_unlocks", "Experiment/invention advances tutorial to Projects & Augmentations")
	CampaignState.complete_tutorial_step("tut_hq_unlocks")
	_assert_true(CampaignTutorial.is_tutorial_finished(), "Starter tutorial marks complete after unlocks step")
	CampaignTutorial.restart_all()
	_assert_true(not CampaignTutorial.is_tutorial_finished() and bool(CampaignTutorial.get_hq_prompt(-1, -1).get("active", false)), "Replay Starter Guide cleanly reactivates tutorial")
	CampaignState.expeditions_completed = 0
	_assert_true(String(CampaignTutorial.get_hq_prompt(-1, -1).get("step_id", "")) == "tut_hq_gym", "Replay Starter Guide restarts at Gym when pre-descent")
	CampaignTutorial.skip_all()
	_assert_true(not bool(CampaignTutorial.get_hq_prompt(-1, -1).get("active", false)), "Skip Guide suppresses all tutorial banners")
	return not _failed
