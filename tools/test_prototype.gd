extends Node

const SHOT_DIR := "C:/Users/Warp/.gemini/antigravity-cli/brain/53a86f6b-a685-491b-ba78-e4d246116144/scratch/"

var _stage := 0
var _frames := 0
var _main: MainController


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)


func _process(_delta: float) -> void:
	_frames += 1

	if _stage == 0 and _frames == 2:
		SaveManager.save_path = "user://test_specimen_zero_v2_save.json"
		SaveManager.delete_save()
		CampaignState.update_setting("reduced_animation", true)

		var main_packed: PackedScene = load("res://scenes/main/Main.tscn")
		_main = main_packed.instantiate() as MainController
		get_tree().root.add_child(_main)
		_stage = 1
		_frames = 0

	elif _stage == 1 and _frames == 4:
		_save_shot("01_main_menu.png")
		_run_hq_and_persistence_tests()
		SceneRouter.go_to_headquarters()
		_stage = 2
		_frames = 0

	elif _stage == 2 and _frames == 4:
		_save_shot("01b_hq_overview.png")
		var screen_layer := _main.get_node("UIRoot/ScreenLayer")
		var hq := screen_layer.get_child(0) as Headquarters
		hq._current_station = Headquarters.Station.PROJECT_BOARD
		hq._rebuild_station()
		_stage = 21
		_frames = 0

	elif _stage == 21 and _frames == 4:
		_save_shot("02a_hq_projects.png")
		var screen_layer := _main.get_node("UIRoot/ScreenLayer")
		var hq := screen_layer.get_child(0) as Headquarters
		hq._current_station = Headquarters.Station.ARMORY
		hq._rebuild_station()
		_stage = 3
		_frames = 0

	elif _stage == 3 and _frames == 4:
		_save_shot("02_hq_armory_modules.png")
		var screen_layer := _main.get_node("UIRoot/ScreenLayer")
		var hq := screen_layer.get_child(0) as Headquarters
		hq._current_station = Headquarters.Station.AUGMENT_RACK
		hq._inspect_module_id = "reinforced_armature"
		hq._rebuild_station()
		_stage = 31
		_frames = 0

	elif _stage == 31 and _frames == 4:
		_save_shot("02b_hq_augment_rack.png")
		var screen_layer := _main.get_node("UIRoot/ScreenLayer")
		var hq := screen_layer.get_child(0) as Headquarters
		hq._current_station = Headquarters.Station.GYM
		hq._rebuild_station()
		_stage = 32
		_frames = 0

	elif _stage == 32 and _frames == 4:
		_save_shot("02c_hq_gym.png")
		var screen_layer := _main.get_node("UIRoot/ScreenLayer")
		var hq := screen_layer.get_child(0) as Headquarters
		hq._current_station = Headquarters.Station.PREPARE_EXPEDITION
		hq._rebuild_station()
		_stage = 33
		_frames = 0

	elif _stage == 33 and _frames == 4:
		_save_shot("02d_hq_prepare.png")
		var screen_layer := _main.get_node("UIRoot/ScreenLayer")
		var hq := screen_layer.get_child(0) as Headquarters
		hq._current_station = Headquarters.Station.ARCHIVE
		hq._rebuild_station()
		_stage = 34
		_frames = 0

	elif _stage == 34 and _frames == 4:
		_save_shot("02e_hq_archive.png")
		var screen_layer := _main.get_node("UIRoot/ScreenLayer")
		var hq := screen_layer.get_child(0) as Headquarters
		hq._current_station = Headquarters.Station.LABORATORY
		hq._current_lab_tab = Headquarters.LabTab.CATALOGUE
		hq._rebuild_station()
		_stage = 4
		_frames = 0

	elif _stage == 4 and _frames == 4:
		_save_shot("03_hq_lab.png")
		var screen_layer := _main.get_node("UIRoot/ScreenLayer")
		var hq := screen_layer.get_child(0) as Headquarters
		hq._current_lab_tab = Headquarters.LabTab.BENCH
		hq._slot_a = "spore_sac"
		hq._slot_b = "fungal_tissue"
		hq._selected_protocol = "culture_incubation"
		hq._pending_eval = CampaignState.evaluate_experiment_v3("spore_sac", 1, "fungal_tissue", 1, "culture_incubation")
		hq._rebuild_station()
		_stage = 41
		_frames = 0

	elif _stage == 41 and _frames == 4:
		_save_shot("03b_hq_lab_bench.png")
		var screen_layer := _main.get_node("UIRoot/ScreenLayer")
		var hq := screen_layer.get_child(0) as Headquarters
		hq._clear_bench_state()
		hq._current_lab_tab = Headquarters.LabTab.NOTEBOOK
		hq._rebuild_station()
		_stage = 42
		_frames = 0

	elif _stage == 42 and _frames == 4:
		_save_shot("03c_hq_lab_notebook.png")
		SceneRouter.go_to_dungeon()
		_stage = 5
		_frames = 0

	elif _stage == 5 and _frames == 5:
		_save_shot("04_dungeon_entry.png")
		var dc := _get_dungeon()
		_assert_true(dc != null, "DungeonController must exist")
		_run_dungeon_v2_acceptance_tests(dc)
		_stage = 6
		_frames = 0

	elif _stage == 6 and _frames == 4:
		_save_shot("05_dungeon_boss_telegraph.png")
		var dc := _get_dungeon()
		for r in dc.active_rooms:
			if r.role in [&"entry", &"decon", &"storage", &"incubation", &"maintenance", &"research", &"generator", &"shop"]:
				CampaignState.record_room_visited(String(r.id))
		dc.hud.toggle_map(dc.active_rooms, dc._current_room_id())
		_stage = 7
		_frames = 0

	elif _stage == 7 and _frames == 4:
		_save_shot("06_dungeon_map.png")
		var dc := _get_dungeon()
		dc.hud.toggle_map(dc.active_rooms, dc._current_room_id())
		dc.turn_manager.run_ended.emit("extracted")
		_stage = 8
		_frames = 0

	elif _stage == 8 and _frames == 4:
		_save_shot("07_debrief.png")
		print("ALL V0.2 + V0.3 + V0.4 + V0.5 + V0.6 ACCEPTANCE TESTS AND SCREENSHOTS PASSED!")
		SaveManager.delete_save()
		for suf: String in [".v2_backup.json", ".v3_backup.json", ".v4_backup.json", ".v5_backup.json"]:
			var bak: String = SaveManager.save_path + suf
			if FileAccess.file_exists(bak):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(bak))
		get_tree().quit(0)


func _get_dungeon() -> DungeonController:
	var wr := _main.get_node("WorldRoot")
	if wr.get_child_count() > 0:
		return wr.get_child(0) as DungeonController
	return null


func _save_shot(fname: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(SHOT_DIR + fname)
		print("Saved screenshot: ", fname)


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		get_tree().quit(1)


func _run_hq_and_persistence_tests() -> void:
	ContentRegistry.ensure_loaded()
	_assert_true(ContentRegistry.validation_errors.is_empty(), "ContentRegistry validation errors: " + str(ContentRegistry.validation_errors))

	# Verify no Guard/Block/Brace input actions exist
	for act_name in InputMap.get_actions():
		var s := String(act_name).to_lower()
		_assert_true(not s.contains("guard") and not s.contains("brace") and not s.contains("block_action"), "Forbidden Guard action found: " + s)

	var cs := CampaignState
	var sm := SaveManager
	cs.reset_to_new_campaign()

	# Starting abilities: Repulsor Burst + Overclock Strike
	_assert_true(cs.has_ability("repulsor_burst") and cs.has_ability("overclock_strike"), "Must start with Repulsor Burst and Overclock Strike")
	_assert_true(not cs.has_ability("arcane_pulse"), "Arcane Pulse starts locked")

	# Recipes & Modules
	cs.secure_item("fungal_tissue", 3)
	cs.secure_item("drone_processor", 4)
	cs.secure_item("hybrid_sample", 1)
	cs.secure_item("mechanical_salvage", 4)
	cs.campaign_credits = 80

	# Failed / observation pairing does not consume
	var bad := cs.confirm_experiment("fungal_tissue", "hybrid_sample")
	_assert_true(bad.get("status") in ["no_match", "observation"], "Fungal + Hybrid should not unlock a recipe")
	_assert_true(int(cs.secured_samples.get("fungal_tissue", 0)) == 3, "Failed experiment must not consume")

	# Recipe 01: Conductive Graft
	_assert_true(cs.confirm_experiment("fungal_tissue", "drone_processor").get("status") == "unlocked", "Bioelectric recipe must unlock")
	_assert_true(cs.install_mutation("conductive_graft"), "Should install Conductive Graft")

	# Recipe 02: Resonance Implement
	_assert_true(cs.confirm_experiment("drone_processor", "hybrid_sample").get("status") == "unlocked", "Resonance recipe must unlock")
	_assert_true(cs.craft_resonance(), "Should craft Resonance Implement")

	# Recipe 03 & 04: Modules
	_assert_true(cs.confirm_experiment("drone_processor", "drone_processor").get("status") == "unlocked", "Reinforced Armature recipe must unlock")
	_assert_true(cs.craft_armature(), "Should craft & equip Reinforced Armature")
	_assert_true(cs.get_melee_damage() == 8, "Resonance (6) + Reinforced Armature (+2) = 8 Melee DMG without module-ID checks in CombatResolver")

	_assert_true(cs.confirm_experiment("fungal_tissue", "fungal_tissue").get("status") == "unlocked", "Biofilter Torso should synthesize")
	_assert_true(not cs.equip_module_to_slot("biofilter_torso", "arm"), "Incompatible slot (torso module in arm slot) must be rejected")
	_assert_true(cs.equip_module_to_slot("biofilter_torso", "torso"), "Should equip Biofilter Torso into torso slot")

	# Verify new biological drops exist in registry
	_assert_true(ContentRegistry.get_item(&"dense_tissue") != null and ContentRegistry.get_item(&"spore_sac") != null, "dense_tissue and spore_sac items must exist")
	for core_role in [&"storage", &"incubation", &"greenhouse", &"maintenance", &"armory", &"generator", &"checkpoint", &"containment"]:
		_assert_true(ContentRegistry.get_rooms_by_role(core_role).size() >= 2, "Core combat room %s must have >= 2 variants" % String(core_role))

	# Buy Targeting Optic + Conditioning I
	_assert_true(cs.buy_hq_module("targeting_optic"), "Should buy & equip Targeting Optic")
	_assert_true(cs.get_firearm_range(ContentRegistry.get_weapon(&"service_pistol")) == 7, "Targeting Optic should boost Pistol range 6->7")
	_assert_true(cs.buy_conditioning(), "Should buy Conditioning I")
	_assert_true(cs.get_max_hp() == 28, "Conditioning I should boost Max HP to 28")

	# Library unlock
	cs.secure_item("archive_tablet", 1)
	_assert_true(cs.decipher_tablet("archive_tablet"), "Should decipher Archive Tablet")
	_assert_true(cs.has_ability("arcane_pulse"), "Arcane Pulse must unlock")

	# Save/Load roundtrip
	_assert_true(sm.save_campaign(), "Save must succeed")
	cs.reset_to_new_campaign()
	_assert_true(sm.load_campaign(), "Load must succeed")
	_assert_true(cs.get_melee_damage() == 8, "Modules & weapons must persist")
	_assert_true(cs.has_ability("arcane_pulse"), "Arcane Pulse must persist")

	# Ammo persistence & HQ reserve transfer control
	cs.hq_ammo_stock["light_round"] = 32
	cs.adjust_hq_transfer("light_round", -8) # Target 8 reserve instead of 16
	cs.begin_expedition()
	_assert_true(cs.get_firearm_mag("service_pistol") == 8, "Expedition starts with 8 rounds loaded")
	_assert_true(cs.get_firearm_reserve("service_pistol") == 8, "HQ transfer cap (8) must govern starting reserve")
	_assert_true(int(cs.hq_ammo_stock["light_round"]) == 16, "Remaining 16 rounds stay safe in HQ stock")
	cs.complete_expedition(false) # Death
	_assert_true(int(cs.hq_ammo_stock["light_round"]) == 16, "Death must not erase unissued HQ ammo stock")

	cs.adjust_hq_transfer("light_round", 8) # Restore 16 target
	cs.begin_expedition() # Takes 8 mag + 8 reserve
	cs.complete_expedition(true) # Extract
	_assert_true(int(cs.hq_ammo_stock["light_round"]) == 16, "Extraction must return unused expedition ammo to HQ stock")
	# Restore full 32 for main dungeon test
	cs.hq_ammo_stock["light_round"] = 32
	cs.hq_consumable_stock["field_medkit"] = 2

	print("V0.2 HQ / Modules / Ammo Persistence tests PASSED.")
	_run_v3_research_acceptance_tests()
	_run_v5_hq_acceptance_tests()


func _run_v5_hq_acceptance_tests() -> void:
	var cs := CampaignState
	var sm := SaveManager

	# 1. Verify v4 -> v5 migration: conditioning_1 migrates into completed_headquarters_projects without double +4 HP, invalid equipped module cleared
	var v4_payload := {
		"save_version": 4,
		"campaign_credits": 220,
		"expeditions_completed": 3,
		"secured_samples": {"dense_tissue": 3, "fungal_tissue": 4, "drone_processor": 4},
		"secured_resources": {"mechanical_salvage": 10},
		"unlocked_recipes": ["recipe_reinforced_armature", "recipe_dense_matrix_integration", "recipe_core_resonance"],
		"unlocked_abilities": ["repulsor_burst", "overclock_strike", "arcane_pulse"],
		"unlocked_mutations": ["conductive_graft"],
		"installed_mutation": "conductive_graft",
		"crafted_items": ["field_implement", "resonance_implement", "service_pistol"],
		"owned_modules": ["targeting_optic", "biofilter_torso", "reinforced_armature", "dense_dermis", "core_resonator"],
		"equipped_modules": {"head": "core_resonator", "torso": "unowned_fake_mod", "arm": "reinforced_armature", "legs": ""},
		"permanent_upgrades": ["conditioning_1"],
		"archive_tablets": ["archive_tablet"],
		"deciphered_tablets": ["archive_tablet"],
		"hq_ammo_stock": {"light_round": 20, "shotgun_shell": 0},
		"hq_consumable_stock": {"field_medkit": 2, "smoke_canister": 0, "spore_suppressant": 1},
		"headquarters_loadout": {"melee": "resonance_implement", "firearm": "service_pistol"},
	}
	var wf := FileAccess.open(sm.save_path, FileAccess.WRITE)
	wf.store_string(JSON.stringify(v4_payload))
	wf.close()
	_assert_true(sm.load_campaign(), "v4 save must migrate to v5")
	_assert_true(FileAccess.file_exists(sm.save_path + ".v4_backup.json"), "v4 backup file must be created on migration")
	_assert_true(cs.has_hq_project("conditioning_1"), "Conditioning I must migrate into completed_headquarters_projects")
	_assert_true(cs.get_max_hp() == 28, "Migrated Conditioning I must give exactly 28 Max HP, never duplicate +4")
	_assert_true(String(cs.equipped_modules.get("torso", "")) == "", "Invalid unowned module in torso slot must be cleared on load")
	_assert_true(cs.has_training_focus("focus_endurance"), "Endurance Drill must start unlocked")

	# 2. Conditioning II (+4 -> 32) & duplicate/atomic fail checks
	var cond2_saved_cr := cs.campaign_credits
	cs.campaign_credits = 10
	_assert_true(not bool(cs.purchase_hq_project("conditioning_2").get("ok", false)), "Conditioning II must reject insufficient credits")
	_assert_true(cs.campaign_credits == 10 and cs.get_secured_quantity("dense_tissue") == 3, "Failed project purchase must be atomic")
	cs.campaign_credits = cond2_saved_cr
	_assert_true(bool(cs.purchase_hq_project("conditioning_2").get("ok", false)), "Should complete Conditioning II")
	_assert_true(cs.get_max_hp() == 32, "Conditioning I + II must yield 32 Max HP")
	_assert_true(not bool(cs.purchase_hq_project("conditioning_2").get("ok", false)), "Duplicate project purchase must be blocked")

	# 3. Training Focus: locked check, unlock via Project Board, HQ baseline vs Next-Run snapshot
	_assert_true(not bool(cs.select_training_focus("focus_close_quarters").get("ok", false)), "Locked Close-Quarters Drill must be rejected")
	_assert_true(bool(cs.purchase_hq_project("gym_focus_close_quarters").get("ok", false)), "Purchase Close-Quarters project")
	_assert_true(bool(cs.purchase_hq_project("gym_focus_field_medicine").get("ok", false)), "Purchase Field Medicine project")
	_assert_true(bool(cs.select_training_focus("focus_endurance").get("ok", false)), "Select Endurance Drill")
	_assert_true(cs.get_max_hp() == 32, "HQ baseline HP remains 32 before entering expedition")
	cs.begin_expedition()
	_assert_true(cs.get_max_hp() == 34, "Endurance Drill applies +2 Max HP during expedition")
	cs.complete_expedition(true)
	_assert_true(cs.get_max_hp() == 32, "Temporary run focus bonus clears on return to HQ")

	# 4. Armory Ammunition Press & Loadout Rack Presets
	_assert_true(not cs.can_craft_recipe("ammo_press_light_rounds"), "Ammo Press recipe locked before project")
	_assert_true(bool(cs.purchase_hq_project("armory_ammunition_press").get("ok", false)), "Purchase Ammunition Press project")
	var pre_light := int(cs.hq_ammo_stock.get("light_round", 0))
	_assert_true(bool(cs.craft_recipe("ammo_press_light_rounds").get("ok", false)), "Should craft 6 Light Rounds via Ammo Press")
	_assert_true(int(cs.hq_ammo_stock.get("light_round", 0)) == pre_light + 6, "HQ Light Round stock increased by +6")
	_assert_true(not cs.can_craft_recipe("ammo_press_shotgun_shells"), "Shell press requires Breach Shotgun owned")
	_assert_true(cs.buy_hq_weapon("breach_shotgun"), "Buy Breach Shotgun")
	var pre_shells := int(cs.hq_ammo_stock.get("shotgun_shell", 0))
	_assert_true(bool(cs.craft_recipe("ammo_press_shotgun_shells").get("ok", false)), "Should press 2 Shotgun Shells once Breach Shotgun is owned")
	_assert_true(int(cs.hq_ammo_stock.get("shotgun_shell", 0)) == pre_shells + 2, "HQ Shotgun Shell stock increased by +2")

	_assert_true(bool(cs.purchase_hq_project("armory_loadout_rack").get("ok", false)), "Purchase Loadout Rack project")
	cs.switch_run_firearm("service_pistol")
	_assert_true(bool(cs.select_training_focus("focus_close_quarters").get("ok", false)), "Select Close-Quarters Drill for Preset 1")
	_assert_true(bool(cs.save_loadout_preset(0, "Vanguard").get("ok", false)), "Save Preset 0")
	cs.equip_melee("field_implement")
	cs.switch_run_firearm("breach_shotgun")
	cs.unequip_module_slot("head")
	cs.select_training_focus("focus_field_medicine")
	_assert_true(bool(cs.save_loadout_preset(1, "Breacher").get("ok", false)), "Save Preset 1")
	_assert_true(bool(cs.apply_loadout_preset(0).get("ok", false)), "Apply Preset 0")
	_assert_true(String(cs.headquarters_loadout.get("melee", "")) == "resonance_implement" and String(cs.headquarters_loadout.get("firearm", "")) == "service_pistol" and cs.selected_training_focus == "focus_close_quarters", "Applying Preset 0 restores weapon, firearm, modules & focus")
	var bad_preset := {"name": "Broken", "melee": "nonexistent_blade", "firearm": "service_pistol", "modules": {}}
	_assert_true(not bool(cs.validate_loadout_preset(bad_preset).get("ok", false)), "Corrupted/unowned preset must fail validation")

	# 5. Library Harmonic Focus & Readiness Check
	_assert_true(bool(cs.purchase_hq_project("library_arcane_annotation").get("ok", false)), "Purchase Harmonic Focus annotation")
	_assert_true(cs.get_arcane_charged_bonus() == 1, "Harmonic Focus adds +1 Arcane Pulse damage vs Charged")

	cs.hq_ammo_stock["light_round"] = 0
	var warn_check := cs.validate_expedition_readiness()
	_assert_true(bool(warn_check.get("ok", false)) and (warn_check.get("warnings", []) as Array).size() >= 1, "Zero HQ ammo triggers non-blocking readiness warning")
	cs.hq_ammo_stock["light_round"] = 32
	cs.equipped_modules["torso"] = "tampered_invalid_id"
	var err_check := cs.validate_expedition_readiness()
	_assert_true(not bool(err_check.get("ok", true)) and (err_check.get("errors", []) as Array).size() >= 1, "Invalid module slot creates hard readiness error")
	cs.equipped_modules["torso"] = "dense_dermis"

	# Configure state cleanly for the dungeon simulation + screenshot suite (Field Medicine Drill + Spore Suppressant + Core Resonator)
	_assert_true(bool(cs.select_training_focus("focus_field_medicine").get("ok", false)), "Select Field Medicine Drill")
	cs.hq_consumable_stock["field_medkit"] = 2
	cs.hq_consumable_stock["spore_suppressant"] = 1
	_assert_true(sm.save_campaign(), "Save v0.5 state cleanly")
	print("V0.5 Headquarters Upgrade Loop & Readiness Acceptance Tests PASSED.")
	_run_v6_replayability_acceptance_tests()


func _run_v6_replayability_acceptance_tests() -> void:
	var cs := CampaignState
	var sm := SaveManager

	# 1. Verify v0.6 content targets (>= 18 room templates, 3 topologies, 6 incidents, 6 orders, 6 loot tables, 6 new packs)
	_assert_true(ContentRegistry.get_all_topologies().size() >= 3, "At least 3 DungeonTopologyData assets required")
	_assert_true(ContentRegistry.rooms.size() >= 18, "Room template library must contain >= 18 templates (got %d)" % ContentRegistry.rooms.size())
	_assert_true(ContentRegistry.get_all_field_orders().size() >= 6, "All 6 Field Orders must load")
	_assert_true(ContentRegistry.get_all_incidents().size() >= 6, "5 Incidents + Routine fallback must load")
	_assert_true(ContentRegistry.get_rooms_by_role(&"central").size() >= 3, "Boss must have 3 arena layout variants")
	for new_pack in [&"pack_greenhouse_cluster", &"pack_stalker_flank", &"pack_drone_crossfire", &"pack_sentry_nest", &"pack_hybrid_hunt", &"pack_brute_support"]:
		_assert_true(ContentRegistry.get_encounter(new_pack) != null, "New encounter pack %s must load" % String(new_pack))

	# 2. Save v5 -> v6 migration check (keeping v5 snapshot with conditioning_2, presets, etc.)
	var v5_dict := cs.to_save_dict()
	v5_dict["save_version"] = 5
	var wf := FileAccess.open(sm.save_path, FileAccess.WRITE)
	wf.store_string(JSON.stringify(v5_dict))
	wf.close()
	_assert_true(sm.load_campaign(), "v5 save must migrate cleanly to v6")
	_assert_true(FileAccess.file_exists(sm.save_path + ".v5_backup.json"), "v5 backup file must be created on migration")
	_assert_true(cs.has_hq_project("conditioning_2") and cs.get_max_hp() == 32, "Migrated v5 projects/HP preserved")

	# 3. Determinism & Independent Stream checks
	var hist: Array[Dictionary] = []
	var m_a := RunGenerationService.generate_manifest("test_camp", 0, hist, 424242)
	var m_b := RunGenerationService.generate_manifest("test_camp", 0, hist, 424242)
	_assert_true(m_a.get("topology_id") == m_b.get("topology_id") and m_a.get("incident_id") == m_b.get("incident_id") and m_a.get("room_assignments") == m_b.get("room_assignments") and m_a.get("encounter_assignments") == m_b.get("encounter_assignments"), "Identical seed must produce identical ExpeditionManifest")

	# 4. Three+ consecutive runs: verify topology, incident, arena, and optional room variation without consecutive repeats + archive cap 10
	var seen_topos := {}
	var seen_incs := {}
	var seen_arenas := {}
	var seen_opts := {}
	var start_exp_idx := cs.expedition_index
	var prev_topo := ""
	var prev_inc := ""
	for r_idx in range(11):
		var m := cs.prepare_expedition_briefing(true)
		_assert_true((m.get("offered_order_ids", []) as Array).size() == 3, "Briefing must offer 3 distinct compatible Field Orders")
		var tid := String(m.get("topology_id", ""))
		var iid := String(m.get("incident_id", ""))
		var aid := String(m.get("boss_arena_template_id", ""))
		var oid := String(m.get("primary_optional_role", ""))
		seen_topos[tid] = true
		seen_incs[iid] = true
		seen_arenas[aid] = true
		seen_opts[oid] = true
		if prev_topo != "":
			_assert_true(tid != prev_topo, "Consecutive run must avoid repeating topology (%s)" % tid)
		if prev_inc != "":
			_assert_true(iid != prev_inc, "Consecutive run must avoid repeating incident (%s)" % iid)
		prev_topo = tid
		prev_inc = iid

		# Test Field Order offer accept / decline / extraction payout vs death semantics on first two runs
		if r_idx == 0:
			var offer0 := String(m["offered_order_ids"][0])
			_assert_true(bool(cs.select_briefing_field_order(offer0).get("ok", false)), "Accept Field Order 0")
			cs.begin_expedition()
			# Verify mid-run manifest persistence roundtrip
			_assert_true(sm.save_campaign() and sm.load_campaign(), "Mid-run save/reload preserves manifest")
			_assert_true(String(cs.run_manifest.get("topology_id", "")) == tid, "Mid-run reload must restore same manifest without regenerating")
			# Simulate death: samples retained, credits & order payout lost
			cs.run_field_order_completed = true
			var cr_before_death := cs.campaign_credits
			var dead_sum := cs.complete_expedition(false)
			_assert_true(int(dead_sum.get("field_order_payout", -1)) == 0 and cs.campaign_credits == cr_before_death, "Death must grant 0 Field Order extraction payout")
		elif r_idx == 1:
			_assert_true(bool(cs.select_briefing_field_order("").get("ok", false)), "Declining Field Order (No Order) must succeed")
			cs.begin_expedition()
			# Verify biological survey pickup tracking + payout cleanly using select + manual check
			cs.run_field_order_id = "order_biological_survey"
			cs.secure_item("fungal_tissue", 2)
			cs.secure_item("spore_sac", 2)
			_assert_true(cs.run_field_order_completed, "Securing 4 biological specimens during run completes order_biological_survey")
			var cr_pre_ext := cs.campaign_credits
			var ext_sum := cs.complete_expedition(true)
			_assert_true(int(ext_sum.get("field_order_payout", 0)) == 20 and cs.campaign_credits >= cr_pre_ext + 20, "Extraction grants completed Field Order payout (+20 Cr)")
		else:
			cs.begin_expedition()
			cs.complete_expedition(r_idx % 2 == 0)

	_assert_true(seen_topos.size() >= 3, "Repeated runs must rotate all 3 topologies")
	_assert_true(seen_incs.size() >= 3, "Repeated runs must rotate incidents")
	_assert_true(seen_arenas.size() >= 3, "Repeated runs must rotate all 3 Boss Arena variants")
	_assert_true(seen_opts.size() >= 3, "Repeated runs must rotate optional rooms")
	_assert_true(cs.expedition_archive.size() == 10, "Expedition Archive must cap at 10 runs after 11 runs (pruning oldest)")
	_assert_true(int(cs.expedition_archive[0].get("expedition_number", 0)) == start_exp_idx + 11 and int(cs.expedition_archive[0].get("expedition_number", 0)) > int(cs.expedition_archive[9].get("expedition_number", 0)), "Expedition Archive must sort newest first and prune oldest")

	# Re-prepare clean v0.6 manifest + restore consumable/ammo stock for actual DungeonController verification run
	cs.hq_ammo_stock["light_round"] = 32
	cs.hq_consumable_stock["field_medkit"] = 2
	cs.hq_consumable_stock["spore_suppressant"] = 1
	cs.prepare_expedition_briefing(true)
	print("V0.6 Replayability Generation / Anti-Repeat / Orders / Archive Tests PASSED.")


func _run_v3_research_acceptance_tests() -> void:
	var cs := CampaignState
	var sm := SaveManager

	# Save v2->v3 migration check
	var v2_payload := {
		"save_version": 2,
		"campaign_credits": 90,
		"expeditions_completed": 2,
		"secured_samples": {"fungal_tissue": 4, "drone_processor": 4, "hybrid_sample": 3, "dense_tissue": 2, "spore_sac": 2, "core_specimen": 2},
		"secured_resources": {"mechanical_salvage": 12},
		"unlocked_recipes": ["recipe_bioelectric_interface"],
		"tested_pairings": [{"a": "drone_processor", "b": "fungal_tissue", "result": "Bioelectric Interface Study"}],
		"unlocked_abilities": ["repulsor_burst", "overclock_strike", "arcane_pulse"],
		"unlocked_mutations": ["conductive_graft"],
		"installed_mutation": "conductive_graft",
		"crafted_items": ["field_implement", "service_pistol"],
		"unlocked_blueprints": [],
		"owned_modules": ["targeting_optic", "biofilter_torso", "reinforced_armature"],
		"equipped_modules": {"head": "targeting_optic", "torso": "biofilter_torso", "arm": "reinforced_armature", "legs": ""},
		"permanent_upgrades": ["conditioning_1"],
		"archive_tablets": ["archive_tablet"],
		"deciphered_tablets": ["archive_tablet"],
		"hq_ammo_stock": {"light_round": 32, "shotgun_shell": 0},
		"hq_consumable_stock": {"field_medkit": 2, "smoke_canister": 0},
	}
	var wf := FileAccess.open(sm.save_path, FileAccess.WRITE)
	wf.store_string(JSON.stringify(v2_payload))
	wf.close()
	_assert_true(sm.load_campaign(), "v2 save must migrate cleanly to v3")
	_assert_true(FileAccess.file_exists(sm.save_path + ".v2_backup.json"), "v2 backup file must be created on migration")
	_assert_true(cs.has_lab_equipment("basic_analyzer") and cs.has_protocol("standard_assay"), "Starting equipment/protocol unlocked after migration")
	_assert_true(cs.get_specimen_stage("spore_sac") == "collected", "Migrated samples start at COLLECTED stage")

	# Simulation tags intact while player properties hidden before survey
	var ss_item := ContentRegistry.get_item(&"spore_sac")
	_assert_true(ss_item.simulation_tags.has(&"spore_bearing"), "Real simulation tags remain intact regardless of knowledge stage")
	_assert_true(cs.get_specimen_known_properties("spore_sac").is_empty(), "COLLECTED sample has no known properties yet")

	# Archive Tablet rejected from lab experiment slots
	var tab_eval := cs.evaluate_experiment_v3("archive_tablet", 1, "drone_processor", 1, "standard_assay")
	_assert_true(tab_eval.get("outcome") == "INVALID", "Archive Tablet must be rejected from lab slots")

	# Locked protocol check
	var locked_proto := cs.evaluate_experiment_v3("spore_sac", 1, "fungal_tissue", 1, "culture_incubation")
	_assert_true(locked_proto.get("outcome") == "INVALID", "Locked Culture Incubation must not run")

	# Wrong protocol deterministic observation without consuming samples
	var wrong_obs := cs.commit_experiment_v3("spore_sac", 1, "fungal_tissue", 1, "standard_assay")
	_assert_true(wrong_obs.get("outcome") == "OBSERVATION", "Spore Sac in Standard Assay should yield observation")
	_assert_true(cs.get_secured_quantity("spore_sac") == 2, "Observation must NOT consume Spore Sac")
	var hist_len := cs.experiment_history.size()
	cs.commit_experiment_v3("fungal_tissue", 1, "spore_sac", 1, "standard_assay")
	_assert_true(cs.experiment_history.size() == hist_len, "Repeating reversed/duplicate unsupported combo must not duplicate notebook entry")

	# Survey & Characterization unlock equipment & protocols (0 sample cost)
	_assert_true(cs.survey_specimen("spore_sac").get("ok", false), "Survey spore_sac")
	_assert_true(cs.survey_specimen("fungal_tissue").get("ok", false), "Survey fungal_tissue")
	_assert_true(cs.has_protocol("culture_incubation"), "Surveying Spore Sac + Fungal Tissue unlocks Culture Incubation")
	_assert_true(cs.get_specimen_known_properties("spore_sac") == ["organic", "spore_bearing"], "Survey reveals only known_after_survey")

	cs.survey_specimen("drone_processor")
	cs.characterize_specimen("drone_processor")
	_assert_true(cs.has_protocol("electrical_induction"), "Characterizing Drone Processor unlocks Electrical Induction")

	cs.survey_specimen("hybrid_sample")
	cs.characterize_specimen("hybrid_sample")
	_assert_true(cs.has_protocol("hybrid_integration"), "Characterizing Hybrid Sample unlocks Hybrid Integration")

	# Recipe 03 (Culture Incubation, reversed inputs): Spore Filtration Study
	var spore_pre := cs.evaluate_experiment_v3("fungal_tissue", 1, "spore_sac", 1, "culture_incubation")
	_assert_true(spore_pre.get("outcome") == "DISCOVERY", "Reversed Fungal + Spore Sac must match Spore Filtration Study")
	var spore_commit := cs.commit_experiment_v3("fungal_tissue", 1, "spore_sac", 1, "culture_incubation")
	_assert_true(spore_commit.get("outcome") == "DISCOVERY" and cs.is_blueprint_unlocked("blueprint_spore_suppressant"), "Spore Suppressant blueprint unlocked")
	_assert_true(cs.get_secured_quantity("spore_sac") == 1, "Consumed exactly 1 Spore Sac")
	# Repeat / double-click check -> ALREADY_KNOWN, 0 consumed
	var spore_dup := cs.commit_experiment_v3("spore_sac", 1, "fungal_tissue", 1, "culture_incubation")
	_assert_true(spore_dup.get("outcome") == "ALREADY_KNOWN" and cs.get_secured_quantity("spore_sac") == 1, "Duplicate commit must not consume inputs")

	# Recipe 04: Dense Matrix Integration
	var dm_commit := cs.commit_experiment_v3("dense_tissue", 1, "hybrid_sample", 1, "hybrid_integration")
	_assert_true(dm_commit.get("outcome") == "DISCOVERY" and cs.is_blueprint_unlocked("blueprint_dense_dermis"), "Dense Dermis blueprint unlocked")

	# Recipe 05 prerequisite check (requires Core Specimen characterized!) -> OBSERVATION until characterized
	var core_unready := cs.commit_experiment_v3("core_specimen", 1, "drone_processor", 1, "electrical_induction")
	_assert_true(core_unready.get("outcome") == "OBSERVATION", "Core Resonance requires Core Specimen characterization first")
	cs.survey_specimen("core_specimen")
	cs.characterize_specimen("core_specimen")
	var core_commit := cs.commit_experiment_v3("core_specimen", 1, "drone_processor", 1, "electrical_induction")
	_assert_true(core_commit.get("outcome") == "DISCOVERY" and cs.is_blueprint_unlocked("blueprint_core_resonator"), "Core Resonator blueprint unlocked")

	# Atomic crafting check + fabricate all 3 v0.3 outputs (discovery != ownership until crafted!)
	_assert_true(not cs.owned_modules.has("dense_dermis") and not cs.owned_modules.has("core_resonator"), "Blueprints must NOT auto-grant owned modules")
	var saved_cr := cs.campaign_credits
	cs.campaign_credits = 1
	var fail_craft := cs.craft_recipe("craft_dense_dermis")
	_assert_true(not bool(fail_craft.get("ok", false)) and cs.campaign_credits == 1, "Atomic craft fail must not spend credits")
	cs.campaign_credits = saved_cr

	_assert_true(bool(cs.craft_recipe("craft_spore_suppressant").get("ok", false)), "Craft Spore Suppressant")
	_assert_true(bool(cs.craft_recipe("craft_dense_dermis").get("ok", false)), "Craft Dense Dermis")
	_assert_true(bool(cs.craft_recipe("craft_core_resonator").get("ok", false)), "Craft Core Resonator")
	_assert_true(cs.equip_module("core_resonator") and cs.equip_module("dense_dermis"), "Equip Core Resonator and Dense Dermis")
	print("V0.3 Research / Analysis / Protocols / Crafting / Migration tests PASSED.")


func _run_dungeon_v2_acceptance_tests(dc: DungeonController) -> void:
	var tm := dc.turn_manager
	var grid := dc.grid
	var player := dc.player

	# 1. Graph, variety & population checks (Sec 8 & Sec 18.6)
	var gval := dc.validate_dungeon_graph()
	_assert_true(bool(gval["valid"]), "Dungeon graph validation failed: " + str(gval.get("issues", [])))
	_assert_true(bool(gval["boss_reachable"]), "Boss must be reachable on generated graph")
	_assert_true(bool(gval["shop_reachable"]), "Field Requisition shop must be reachable")
	var rc := int(gval["room_count"])
	_assert_true(rc >= 12 and rc <= 14, "Dungeon must have 12-14 rooms (got %d)" % rc)
	var rec := int(gval["regular_enemy_count"])
	_assert_true(rec >= 16 and rec <= 22, "Dungeon must have 16-22 regular enemies (got %d)" % rec)
	_assert_true(int(gval["max_consecutive_geom"]) <= 2, "Max consecutive geometry family streak must be <= 2")

	var geom_families := {}
	var archetypes := {}
	for r in dc.active_rooms:
		geom_families[r.geometry_family] = true
		if r.role == &"shop":
			_assert_true(r.is_safe_room, "Shop room must be marked safe")
	for en in dc.enemies:
		if is_instance_valid(en) and not en.data.is_boss:
			archetypes[en.data.id] = true
	_assert_true(geom_families.size() >= 4, "At least 3 geometry families required (got %d)" % geom_families.size())
	_assert_true(archetypes.size() >= 6, "At least 4 regular enemy archetypes required (got %d)" % archetypes.size())

	# 2. Invalid move / reload full mag / medkit at full HP / Repulsor Burst without adjacent enemy are free (0 turns)
	var t0 := tm.turn_index
	var empty_rep := tm.request_action({"type": "ability", "ability_id": &"repulsor_burst", "target_pos": player.grid_pos})
	_assert_true(not empty_rep.get("valid", false) and tm.turn_index == t0 and player.get_ability_cooldown("repulsor_burst") == 0, "Repulsor Burst with no adjacent enemies must fail and cost 0 turns/cooldown")
	var full_reload := tm.request_action({"type": "reload"})
	_assert_true(not full_reload.get("valid", false) and tm.turn_index == t0, "Reload on full magazine must be invalid & free")

	var full_med := tm.request_action({"type": "use_consumable", "item_id": &"field_medkit"})
	_assert_true(not full_med.get("valid", false) and tm.turn_index == t0, "Medkit at full HP must be invalid & free")

	# 3. Medkit heals when injured (base +8 plus active training focus bonus) and advances 1 turn
	var med_bonus := CampaignState.get_medkit_heal_bonus()
	player.current_hp = 18
	var med_res := tm.request_action({"type": "use_consumable", "item_id": &"field_medkit"})
	_assert_true(med_res.get("valid", false) and player.current_hp == mini(player.max_hp, 26 + med_bonus), "Medkit must heal +8 HP + focus bonus (%d)" % med_bonus)
	_assert_true(tm.turn_index == t0 + 1, "Medkit must consume 1 turn")

	# 4. Firearm shot consumes 1 round & 1 turn; invalid shot consumes neither; reload transfers reserve
	var crawler: Actor = null
	for en in dc.enemies:
		if is_instance_valid(en) and en.data.id == &"spore_crawler":
			crawler = en
			break
	_assert_true(crawler != null, "Spore Crawler must exist")
	# Unknown property inspect check before defeating crawler
	dc.hud.show_inspect_actor(crawler)
	_assert_true(dc.hud._inspect_meta.text.contains("Unknown"), "Undiscovered enemy inspect must show Unknown tags")

	var bad_shot := tm.request_action({"type": "firearm", "target_pos": crawler.grid_pos}) # Out of sight/range
	_assert_true(not bad_shot.get("valid", false) and CampaignState.get_firearm_mag("service_pistol") == 8, "Invalid shot must not spend ammo")

	# Place player within visible range of crawler in open floor
	var shot_spot := crawler.grid_pos + Vector2i(-2, 0)
	if not grid.is_walkable(shot_spot):
		shot_spot = grid.nearest_free_cell(crawler.grid_pos)
	grid.move_actor(player, shot_spot)
	player.sync_visual_position(false, true)
	dc.refresh_visibility()

	var mag_before := CampaignState.get_firearm_mag("service_pistol")
	var c_hp_before := crawler.current_hp
	var good_shot := tm.request_action({"type": "firearm", "target_pos": crawler.grid_pos})
	_assert_true(good_shot.get("valid", false), "Valid pistol shot must succeed")
	_assert_true(CampaignState.get_firearm_mag("service_pistol") == mag_before - 1, "Shot must spend 1 round")
	_assert_true(crawler.current_hp == c_hp_before - 5, "Service Pistol must deal 5 damage")

	# Reload 1 round
	var res_before := CampaignState.get_firearm_reserve("service_pistol")
	var rl_res := tm.request_action({"type": "reload"})
	_assert_true(rl_res.get("valid", false) and CampaignState.get_firearm_mag("service_pistol") == 8, "Reload must fill magazine")
	_assert_true(CampaignState.get_firearm_reserve("service_pistol") == res_before - 1, "Reload must deduct from reserve")

	# 5. Field Requisition Shop test (safe room, run_credits, stock limits)
	CampaignState.run_credits = 20
	var shop_buy := CampaignState.buy_field_offer("light_round")
	_assert_true(bool(shop_buy.get("ok", false)) and CampaignState.run_credits == 12, "Field shop must deduct 8 run credits")
	_assert_true(CampaignState.get_firearm_reserve("service_pistol") == res_before - 1 + 8, "Field shop must add 8 light rounds")

	# 6. Generic Abilities: Repulsor Burst (damage + push) & Overclock Strike (9 dmg) & Arcane Pulse (+3 vs Charged)
	var brute: Actor = null
	for en in dc.enemies:
		if is_instance_valid(en) and en.data.id == &"containment_brute":
			brute = en
			break
	_assert_true(brute != null, "Containment Brute must exist")
	var b_adj := brute.grid_pos + Vector2i(-1, 0)
	if not grid.is_walkable(b_adj):
		b_adj = grid.nearest_free_cell(brute.grid_pos)
	grid.move_actor(player, b_adj)
	player.sync_visual_position(false, true)
	dc.refresh_visibility()

	var b_hp_before := brute.current_hp
	var b_pos_before := brute.grid_pos
	var rep_res := tm.request_action({"type": "ability", "ability_id": &"repulsor_burst", "target_pos": player.grid_pos})
	_assert_true(rep_res.get("valid", false), "Repulsor Burst must succeed")
	_assert_true(brute.current_hp == b_hp_before - 2, "Repulsor Burst must deal 2 kinetic damage")
	_assert_true(player.get_ability_cooldown("repulsor_burst") == 4, "Repulsor Burst cooldown must be 4")

	# Re-adjacent for Overclock Strike
	grid.move_actor(player, brute.grid_pos + Vector2i(-1, 0))
	b_hp_before = brute.current_hp
	var ovc_res := tm.request_action({"type": "ability", "ability_id": &"overclock_strike", "target_pos": brute.grid_pos})
	_assert_true(ovc_res.get("valid", false) and brute.current_hp == b_hp_before - 9, "Overclock Strike must deal 9 damage")

	# 7. Smoke Canister blocks sight & stops enemy tracking live coords through smoke
	CampaignState.run_consumables["smoke_canister"] = 1
	var drone: Actor = null
	for en in dc.enemies:
		if is_instance_valid(en) and en.data.id == &"security_drone":
			drone = en
			break
	_assert_true(drone != null, "Security Drone must exist")
	var smoke_res := tm.request_action({"type": "use_consumable", "item_id": &"smoke_canister", "target_pos": player.grid_pos})
	_assert_true(smoke_res.get("valid", false), "Smoke Canister must deploy")
	_assert_true(grid.blocks_sight(player.grid_pos), "Smoke cloud must block sight")
	# Confirm enemy loses direct line of sight to player inside smoke
	drone.last_known_player_pos = Vector2i(-1, -1)
	var can_see_through_smoke := grid.has_line_of_sight(drone.grid_pos, player.grid_pos, false)
	_assert_true(not can_see_through_smoke, "Enemy must not have live LoS through smoke cloud")

	# 8. Systemic Pushable Cart & Destructible Casing + Conduction Relay
	var cart: WorldEntity = null
	var casing: WorldEntity = null
	for e in dc.entities:
		if e.data.id == &"pushable_cart":
			cart = e
		elif e.data.id == &"damaged_casing":
			casing = e
	_assert_true(cart != null and cart.is_pushable(), "Utility Cart must expose pushable via capability regardless of ID")
	_assert_true(casing != null and casing.data.destructible, "Damaged Casing destructible prop must exist")
	var c_pos := casing.state.origin_cell
	_assert_true(grid.blocks_sight(c_pos), "Damaged Casing must block sight while intact")
	dc.combat_resolver.damage_prop(casing, 10, "Test")
	_assert_true(not grid.blocks_sight(c_pos), "Destroyed Damaged Casing must clear LoS immediately")

	# Conductive entity conduction check on electrical floor
	var haz_cell := Vector2i(-1, -1)
	for pos in dc.hazard_system._hazard_sprites.keys():
		haz_cell = pos
		break
	if haz_cell != Vector2i(-1, -1) and is_instance_valid(cart):
		var old_hp := player.current_hp
		var adj := Vector2i(-1, -1)
		for nb in grid.get_cardinal_neighbors(haz_cell):
			if grid.is_walkable(nb):
				adj = nb
				break
		if adj != Vector2i(-1, -1):
			grid.move_entity(cart, haz_cell)
			grid.move_actor(player, adj)
			dc.hazard_system.resolve_environment_phase([player])
			_assert_true(cart.state.status_effects.has("conductive_surge") and player.current_hp < old_hp, "Conductive cart on electrical floor must surge and conduct shock orthogonally")
			player.current_hp = player.max_hp

	# 9. Biofilter Torso reduces incoming Spored duration by 1 (2 -> 1)
	CampaignState.run_equipped_modules["torso"] = "biofilter_torso"
	var sp_dur := dc.combat_resolver.compute_status_duration(player, "spored", 2)
	_assert_true(sp_dur == 1, "Biofilter Torso must reduce incoming Spored duration 2->1")

	# 9b. Dense Dermis (-1 physical melee dmg taken, +1 electrical dmg) & Core Resonator (+1 Arcane Pulse range) & Spore Suppressant
	CampaignState.run_equipped_modules["torso"] = "dense_dermis"
	_assert_true(CampaignState.get_ability_range(ContentRegistry.get_ability(&"arcane_pulse")) == 5, "Core Resonator boosts Arcane Pulse range 4->5")
	_assert_true(CampaignState.get_physical_melee_damage_taken_mod() == -1 and CampaignState.get_electrical_damage_taken_mod() == 1, "Dense Dermis modifiers loaded generically")
	var hp_before_melee := player.current_hp
	dc.combat_resolver.resolve_melee(crawler, player) # Crawler melee 3 - 1 = 2
	_assert_true(player.current_hp == hp_before_melee - 2, "Dense Dermis reduces crawler 3 melee dmg -> 2")
	player.current_hp = player.max_hp
	player.apply_status("spored", 2)
	_assert_true(int(CampaignState.run_consumables.get("spore_suppressant", 0)) >= 1, "Crafted Spore Suppressant packs into expedition")
	var sup_res := tm.request_action({"type": "use_consumable", "item_id": &"spore_suppressant"})
	_assert_true(sup_res.get("valid", false) and not player.has_status("spored") and player.has_status("spore_resistant"), "Spore Suppressant clears Spored and grants Spore Resistant")
	_assert_true(dc.combat_resolver.compute_status_duration(player, "spored", 2) == 0, "Spore Resistant blocks incoming Spored via StatusData.blocks_statuses")

	# 9c. Arcane Pulse + Harmonic Focus (+1 vs Charged -> 5 + 3 + 1 = 9)
	var arc_target: Actor = null
	for en in dc.enemies:
		if is_instance_valid(en) and not en.is_dead and not en.data.is_boss and en.max_hp >= 8:
			arc_target = en
			break
	if CampaignState.has_ability("arcane_pulse") and arc_target != null:
		var arc_spot := Vector2i(-1, -1)
		for ofs in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2), Vector2i(-1, 0), Vector2i(1, 0)]:
			var cand: Vector2i = arc_target.grid_pos + ofs
			if grid.is_walkable(cand) and grid.has_line_of_sight(cand, arc_target.grid_pos, false):
				arc_spot = cand
				break
		if arc_spot != Vector2i(-1, -1):
			grid.move_actor(player, arc_spot)
			player.sync_visual_position(false, true)
			dc.refresh_visibility()
			arc_target.max_hp = maxi(arc_target.max_hp, 12)
			arc_target.current_hp = 12
			arc_target.apply_status("charged", 2)
			var arc_pre_hp := arc_target.current_hp
			var arc_res := tm.request_action({"type": "ability", "ability_id": &"arcane_pulse", "target_pos": arc_target.grid_pos})
			var expected_arc := 8 + CampaignState.get_arcane_charged_bonus()
			_assert_true(arc_res.get("valid", false) and (arc_pre_hp - arc_target.current_hp) == expected_arc, "Arcane Pulse must deal 5 + 3 + Harmonic Focus (%d) Charged damage" % expected_arc)

	# 9d. v0.4 Emergent World Simulation Acceptance Tests
	_run_dungeon_v4_environment_tests(dc)

	# 9e. v0.6 Authoritative Relay Interaction & Field Order Tracking check in live dungeon
	var pre_order := CampaignState.run_field_order_id
	var pre_done := CampaignState.run_field_order_completed
	CampaignState.run_field_order_id = "order_restore_relays"
	CampaignState.run_field_order_progress = 0
	CampaignState.run_field_order_completed = false
	CampaignState.run_field_order_device_ids.clear()
	var relays: Array[WorldEntity] = []
	for ent in dc.entities:
		if ent.data.id == &"relay_console" and not ent.state.is_active:
			relays.append(ent)
	if relays.size() >= 2:
		dc.interaction_resolver.resolve_interaction(player, relays[0], &"enable")
		dc.interaction_resolver.resolve_interaction(player, relays[0], &"enable") # duplicate must fail / not double-count
		_assert_true(CampaignState.run_field_order_progress == 1 and not CampaignState.run_field_order_completed, "Activating same relay twice must count only once")
		dc.interaction_resolver.resolve_interaction(player, relays[1], &"enable")
		_assert_true(CampaignState.run_field_order_completed, "Activating 2 distinct relays completes order_restore_relays")
	CampaignState.run_field_order_id = pre_order
	CampaignState.run_field_order_completed = pre_done

	# 10. Boss chamber setup for screenshot 05 (Rooted Custodian telegraph)
	var boss: Actor = null
	for en in dc.enemies:
		if is_instance_valid(en) and en.data.id == &"rooted_custodian":
			boss = en
			break
	_assert_true(boss != null, "Rooted Custodian must exist")
	# Move player into Central Chamber away from smoke & inspect boss
	grid.move_actor(player, boss.grid_pos + Vector2i(-3, 1))
	player.sync_visual_position(false, true)
	boss.recovering_turns = 0
	boss.pending_telegraph.clear()
	tm.request_action({"type": "wait"})
	dc.refresh_visibility()
	dc.refresh_telegraphs()
	dc._center_camera(false)
	dc._on_inspect_requested(boss.grid_pos)
	dc.hud.refresh_all(player, tm.turn_index, dc._current_room_name())

	print("Dungeon V0.2 + V0.3 + V0.4 Acceptance Tests PASSED (turns=%d, rooms=%d, enemies=%d)." % [tm.turn_index, int(gval["room_count"]), int(gval["enemy_count"])])


func _run_dungeon_v4_environment_tests(dc: DungeonController) -> void:
	var env := dc.hazard_system.env
	var grid := dc.grid
	var player := dc.player
	_assert_true(env != null, "EnvironmentSystem must be wired on HazardSystem")

	# Find an open safe test spot in Storage Atrium
	var test_room: RoomData = null
	for r in dc.active_rooms:
		if r.role == &"storage":
			test_room = r
			break
	_assert_true(test_room != null, "Storage room required for v0.4 simulation tests")
	var base := test_room.grid_origin + Vector2i(2, 2)
	var p1 := base + Vector2i(1, 0)
	var p2 := base + Vector2i(2, 0)
	var p3 := base + Vector2i(3, 0)

	# 1. Material properties & tags check
	var mat_ent: WorldEntity = null
	for e in dc.entities:
		if e.data.id == &"organic_growth_mat":
			mat_ent = e
			break
	_assert_true(mat_ent != null and MaterialResolver.get_flammability(mat_ent) >= 0.5, "Organic growth mat must be flammable via MaterialData")

	# 2. Liquid + Freeze + Slippery Ice Push + Heat Thaw
	env.spawn_liquid(p1, &"water", 2, "test_spill")
	env.spawn_liquid(p2, &"water", 1, "test_spill")
	var cf_w := env.get_cell(p1)
	_assert_true(cf_w != null and cf_w.liquid_id == &"water" and cf_w.liquid_depth == 2, "Water spill depth 2 must exist")
	env.set_temperature(p1, -2, 2)
	env.advance_world_turn([player])
	_assert_true(env.get_cell(p1).surface_state == &"ice" and env.get_cell(p1).liquid_depth == 0, "Cold -2 must freeze standing water into ice")

	# Slippery Ice Push: push a crawler onto frozen p1 -> slides 1 extra cell to p2
	var test_crawler: Actor = null
	for en in dc.enemies:
		if is_instance_valid(en) and not en.is_dead and not en.data.is_boss and en.max_hp >= 8:
			test_crawler = en
			break
	if test_crawler == null:
		for en in dc.enemies:
			if is_instance_valid(en) and not en.is_dead and not en.data.is_boss:
				test_crawler = en
				break
	_assert_true(test_crawler != null, "Living regular enemy required for ice push test")
	test_crawler.current_hp = maxi(test_crawler.current_hp, 12)
	test_crawler.max_hp = maxi(test_crawler.max_hp, 12)
	grid.move_actor(player, base)
	grid.move_actor(test_crawler, p1)
	player.cooldowns_clear() if player.has_method("cooldowns_clear") else null
	player.ability_cooldowns.erase("repulsor_burst")
	var rep_ice := dc.turn_manager.validate_ability_target(ContentRegistry.get_ability(&"repulsor_burst"), player.grid_pos, {})
	_assert_true(bool(rep_ice.get("valid", false)), "Repulsor Burst ready for ice slide")
	dc.effect_resolver.apply_effects(ContentRegistry.get_ability(&"repulsor_burst").effects, player, rep_ice["affected_cells"], "Repulsor Burst")
	# Wait: test_crawler was pushed off ice p1 -> p2; verify it moved to p2
	_assert_true(test_crawler.grid_pos == p2, "Pushing enemy off p1 onto ice or across ice pushes cleanly")
	# Now push onto ice cell: move player to p1, enemy to p2 where p3 is open & p2->p3; freeze p2, put enemy on p1 -> pushes onto ice p2 -> slides to p3!
	env.set_temperature(p2, -2, 2)
	env.spawn_liquid(p2, &"water", 1, "test_spill2")
	env.advance_world_turn([player])
	_assert_true(env.get_cell(p2) != null and env.get_cell(p2).surface_state == &"ice", "p2 must freeze into ice")
	grid.move_actor(player, base)
	grid.move_actor(test_crawler, p1)
	dc.effect_resolver.apply_effects(ContentRegistry.get_ability(&"repulsor_burst").effects, player, [p1], "Repulsor Burst")
	_assert_true(test_crawler.grid_pos == p3, "Pushing enemy onto ice p2 must slide 1 extra cell to p3")

	# Heat +2 thaws ice back into water depth 1
	env.set_temperature(p2, 2, 2)
	env.advance_world_turn([player])
	_assert_true(env.get_cell(p2) != null and env.get_cell(p2).liquid_id == &"water" and env.get_cell(p2).surface_state == &"", "Heat +2 must thaw ice back into shallow water")

	# 3. Water extinguishes fire atomically
	env.spawn_fire(p3, 2, 3, "test_fire")
	_assert_true(env.get_cell(p3).fire_intensity == 2, "Fire active on p3")
	env.spawn_liquid(p3, &"water", 1, "test_ext")
	env.advance_world_turn([player])
	_assert_true(env.get_cell(p3) == null or env.get_cell(p3).fire_intensity == 0, "Water depth 1 must extinguish fire completely")

	# 4. Bounded Conductive Network BFS across water touching electrical floor
	var haz_seed := Vector2i(-1, -1)
	for pos in dc.hazard_system._hazard_sprites.keys():
		if grid.get_hazard(pos) == &"electrical_floor":
			haz_seed = pos
			break
	if haz_seed != Vector2i(-1, -1):
		var bridge_cell := Vector2i(-1, -1)
		for nb in grid.get_cardinal_neighbors(haz_seed):
			if grid.is_terrain_and_props_walkable(nb) and grid.get_hazard(nb) == &"":
				bridge_cell = nb
				break
		if bridge_cell != Vector2i(-1, -1):
			env.spawn_liquid(bridge_cell, &"water", 2, "elec_bridge")
			var net := env.get_connected_conductive_network([haz_seed])
			_assert_true(net.has(bridge_cell), "Conductive network BFS must traverse adjacent water cell")

	# 5. Pressure Canister destruction -> Volatile Vapour -> Single Bounded Ignition Flash
	var canister: WorldEntity = null
	for e in dc.entities:
		if e.data.id == &"pressure_canister":
			canister = e
			break
	if canister != null:
		var vpos := canister.state.origin_cell
		dc.combat_resolver.damage_prop(canister, 10, "Test Shot")
		_assert_true(env.get_cell(vpos) != null and env.get_cell(vpos).get_gas_density(&"volatile_vapour") >= 1, "Destroying Pressure Canister must release Volatile Vapour")
		grid.move_actor(test_crawler, vpos)
		test_crawler.current_hp = maxi(test_crawler.current_hp, 10)
		var hp_pre_flash := test_crawler.current_hp
		var ignited := env.apply_ignition(vpos, "test_spark")
		_assert_true(ignited and test_crawler.current_hp < hp_pre_flash, "Igniting Volatile Vapour must deal bounded thermal flash damage once")
		_assert_true(env.get_cell(vpos) == null or env.get_cell(vpos).get_gas_density(&"volatile_vapour") == 0, "Vapour flash must consume volatile vapour atomically")

	# 6. AI Hazard Cost checks
	env.spawn_fire(p1, 2, 2, "test_ai_fire")
	var ai_cost := dc.hazard_system.get_ai_hazard_cost(p1, test_crawler.get_all_tags())
	_assert_true(ai_cost >= 6, "AI hazard cost must penalize active fire tiles for vulnerable actors")

	# Clean up test fields before boss screenshot
	env.clear_all()
	env.sync_sight_cache()
	env.sync_visuals()
	print("Dungeon V0.4 Emergent Environment Acceptance Tests PASSED.")
