extends Node

const CombatFeedbackFmt := preload("res://scripts/systems/CombatFeedbackFormatter.gd")
const InjuryProse := preload("res://scripts/systems/InjuryProseService.gd")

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

	_test_v13_no_hp_survival_and_hud()
	_test_v13_armor_coverage_durability_and_tradeoffs()
	_test_v13_regional_functional_consequences()
	_test_v13_bleeding_and_medical_vs_armor_repair()
	_test_v13_hq_recovery_vs_separate_armor_repair()
	_test_v13_enemy_causal_defeat_and_projectile_pipeline()
	_test_v13_combat_feedback_and_wound_ui()
	_test_v13_crippled_enemy_obeys_incapacity_text()
	_test_v13_walk_cost_matches_injury_prose_and_limb_coherence()
	_test_v13_action_bar_differentiation()
	_test_v13_save_load_roundtrip()

	print("==================================================")
	print("V13 VERIFICATION COMPLETE: %d passed, %d failed" % [_passed, _failed])
	print("==================================================")
	get_tree().quit(0 if _failed == 0 else 1)


func _clear_arena(dc: DungeonController, center: Vector2i, radius: int = 3) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var c := center + Vector2i(dx, dy)
			if dc.grid.in_bounds(c):
				dc.grid.set_cell(c, true, false, false, &"stone", &"")


func _test_v13_no_hp_survival_and_hud() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("arming_sword")
	CampaignState.unequip_protection_slot("head")
	CampaignState.unequip_protection_slot("body")
	CampaignState.unequip_protection_slot("hands")
	CampaignState.unequip_protection_slot("feet")

	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	_assert(is_instance_valid(dc.hud._body_status_label) and "BODY:" in dc.hud._body_status_label.text,
		"HUD displays overall body condition label instead of HP bar (%s)" % dc.hud._body_status_label.text)
	_assert(dc.hud._body_tab_btns.size() == 5,
		"Body Inspector provides 5 v1.3 views (Overview, Functions, Armor, Injuries, Vitals)")

	# Destroying non-vital extremity (left_hand) must NOT kill player when core vitals remain intact!
	dc.player.anatomy_state.damage_region("left_hand", 80, &"cut", true, true)
	var bstat := dc.player.get_overall_body_status()
	_assert(not dc.player.is_defeated(),
		"Severely destroying non-vital Left Hand leaves player alive (status: %s)" % String(bstat.get("label", "")))
	_assert(dc.player.anatomy_state.get_region("left_hand").get("state", "") == "destroyed",
		"Left Hand integrity reached destroyed state independently")

	# Destroying vital Neural Core MUST causally defeat player
	dc.player.anatomy_state.organ_states["neural_core"]["integrity"] = 0
	dc.player.anatomy_state.organ_states["neural_core"]["state"] = "destroyed"
	_assert(dc.player.is_defeated(),
		"Failure of vital Neural Core causally incapacitates/defeats player")
	dc.queue_free()


func _test_v13_armor_coverage_durability_and_tradeoffs() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("arming_sword")
	CampaignState.unequip_protection_slot("head")
	CampaignState.unequip_protection_slot("body")
	CampaignState.unequip_protection_slot("hands")
	CampaignState.unequip_protection_slot("feet")

	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	# 1. Unarmored torso hit causes integrity loss + reports Unarmored cleanly
	var unarmored_cov := ProtectionResolver.get_player_armor_for_region("chest", dc.player)
	_assert(unarmored_cov.is_empty(), "Unarmored chest reports empty coverage (no fake armor rating)")
	var atk_light := AttackProfile.new()
	atk_light.source_id = "spider"
	atk_light.source_name = "Spore Crawler"
	atk_light.action_name = "Slash"
	atk_light.damage_type = &"cut"
	atk_light.base_damage = 7
	atk_light.penetration = 1
	atk_light.target_zone_id = "chest"
	var pre_chest := int(dc.player.anatomy_state.get_region("chest").get("integrity", 55))
	var res_unarmored := dc.combat_resolver.apply_attack_profile(dc.player, atk_light, dc.player.grid_pos + Vector2i(0, 1), 0.7)
	var post_chest := int(dc.player.anatomy_state.get_region("chest").get("integrity", 55))
	_assert(not bool(res_unarmored["armor"]["is_armored"]) and post_chest < pre_chest,
		"Unarmored strike damages Chest directly (%d -> %d)" % [pre_chest, post_chest])

	# 2. Equip Heavy Assault Cuirass -> identical 7 cut dmg is fully deflected with zero chest trauma & wears durability
	dc.player.anatomy_state.repair_all_conditions()
	CampaignState.equip_protection_item("heavy_assault_cuirass")
	var slots_heavy := ProtectionResolver.get_player_armor_slots()
	var dur_start := int(slots_heavy["body"]["durability"])
	var chest_before_arm := int(dc.player.anatomy_state.get_region("chest").get("integrity", 55))
	var heavy_delay := float(StatResolver.resolve_action_delay_factor(dc.player).get("final_value", 1.0))
	var heavy_hdl := float(StatResolver.resolve_handling_score(dc.player, ContentRegistry.get_weapon(&"greatsword")).get("final_value", 5.0))
	var res_armored := dc.combat_resolver.apply_attack_profile(dc.player, atk_light, dc.player.grid_pos + Vector2i(0, 1), 0.7)
	var slots_after := ProtectionResolver.get_player_armor_slots()
	var dur_after := int(slots_after["body"]["durability"])
	var chest_after_arm := int(dc.player.anatomy_state.get_region("chest").get("integrity", 55))
	_assert(bool(res_armored.get("injury_prevented", false)) and chest_after_arm == chest_before_arm,
		"Heavy Assault Cuirass prevents chest injury against 7-dmg cut strike")
	_assert(dur_after < dur_start,
		"Armored hit wears down cuirass durability cleanly (%d -> %d/%d)" % [dur_start, dur_after, int(slots_after["body"]["max_durability"])])

	# 3. Unarmored Head remains exposed even while wearing Heavy Torso Cuirass
	var head_cov := ProtectionResolver.get_player_armor_for_region("head", dc.player)
	_assert(head_cov.is_empty(), "Head remains unarmored when only body cuirass is equipped")

	# 4. Light Recon Harness vs Heavy Cuirass mobility/flexibility trade-off
	CampaignState.equip_protection_item("light_recon_vest")
	var light_delay := float(StatResolver.resolve_action_delay_factor(dc.player).get("final_value", 1.0))
	var light_hdl := float(StatResolver.resolve_handling_score(dc.player, ContentRegistry.get_weapon(&"greatsword")).get("final_value", 5.0))
	_assert(heavy_delay > light_delay and heavy_hdl < light_hdl,
		"Heavy armor trades action speed (%.2fx vs %.2fx) & handling (%.0f vs %.0f) for high protection" % [heavy_delay, light_delay, heavy_hdl, light_hdl])
	dc.queue_free()


func _test_v13_regional_functional_consequences() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("arming_sword")
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	var base_run_t := MovementResolver.get_run_time_cost(dc.player, 1)
	var base_rec := float(StatResolver.resolve_stamina_recovery(dc.player).get("final_value", 20.0))
	var base_sight := dc.player.get_sight_range()

	# Injure right leg -> leg_impaired slows movement ticks
	dc.player.anatomy_state.damage_region("right_leg", 32, &"blunt", true, false)
	var slow_run_t := MovementResolver.get_run_time_cost(dc.player, 1)
	_assert(slow_run_t > base_run_t, "Leg injury slows movement ticks (%dt -> %dt)" % [base_run_t, slow_run_t])

	# Injure torso/chest -> respiratory_impaired drops Catch Breath recovery
	dc.player.anatomy_state.damage_region("chest", 38, &"blunt", true, false)
	var imp_rec := float(StatResolver.resolve_stamina_recovery(dc.player).get("final_value", 20.0))
	_assert(imp_rec < base_rec, "Chest/Respiratory injury reduces Catch Breath stamina recovery (%.0f -> %.0f)" % [base_rec, imp_rec])

	# Injure face/head -> sensory_impaired reduces sight range
	dc.player.anatomy_state.damage_region("face", 28, &"cut", true, false)
	var imp_sight := dc.player.get_sight_range()
	_assert(imp_sight < base_sight, "Head/Face injury reduces sight range (%d -> %d)" % [base_sight, imp_sight])
	dc.queue_free()


func _test_v13_bleeding_and_medical_vs_armor_repair() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("arming_sword")
	CampaignState.equip_protection_item("light_recon_vest")
	CampaignState.hq_consumable_stock["armor_repair_kit"] = 2
	CampaignState.hq_consumable_stock["hemostatic_bandage"] = 2

	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)

	# Inflict deep laceration + bleeding on unarmored arm
	var arm_atk := AttackProfile.new()
	arm_atk.source_id = "stalker"
	arm_atk.source_name = "Spore Stalker"
	arm_atk.action_name = "Rending Claw"
	arm_atk.damage_type = &"cut"
	arm_atk.base_damage = 10
	arm_atk.penetration = 2
	arm_atk.target_zone_id = "left_arm"
	dc.combat_resolver.apply_attack_profile(dc.player, arm_atk, dc.player.grid_pos + Vector2i(1, 0), 0.8)
	InjuryStatusService.try_apply_hit_bleed(dc.player, "left_arm", &"cut", 10, ContentRegistry.get_weapon_art(&"sword_quick_cut"), 10, null)

	var pre_circ := int(dc.player.anatomy_state.organ_states["circulatory_core"]["integrity"])
	var rec_with_bleed := float(StatResolver.resolve_stamina_recovery(dc.player).get("final_value", 20.0))
	InjuryStatusService.process_world_pulse_bleeds([dc.player], dc.combat_resolver, 100)
	var post_circ := int(dc.player.anatomy_state.organ_states["circulatory_core"]["integrity"])
	_assert(post_circ < pre_circ and rec_with_bleed < 20.0,
		"Bleeding penalizes stamina recovery (%.0f) and drains Circulatory Core (%d -> %d)" % [rec_with_bleed, pre_circ, post_circ])

	# Wear vest durability too
	CampaignState.run_armor_durability["body"] = 14
	var med_use := dc.turn_manager.request_action({"type": "use_consumable", "item_id": &"field_medkit"})
	_assert(bool(med_use.get("valid", false)) and dc.player.bleed_state.is_empty(),
		"Field Medkit stops active bleeding & treats wounds cleanly")
	_assert(int(CampaignState.run_armor_durability.get("body", 0)) == 14,
		"Field Medkit does NOT repair worn armor durability (still 14)")

	var patch_use := dc.turn_manager.request_action({"type": "use_consumable", "item_id": &"armor_repair_kit"})
	_assert(bool(patch_use.get("valid", false)) and int(CampaignState.run_armor_durability.get("body", 0)) > 14,
		"Armor Patch Kit restores worn armor durability separately (14 -> %d)" % int(CampaignState.run_armor_durability.get("body", 0)))
	dc.queue_free()


func _test_v13_hq_recovery_vs_separate_armor_repair() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_protection_item("sealed_field_suit")
	CampaignState.begin_expedition()

	var ast := AnatomyState.create_from_definition(ContentRegistry.get_anatomy(&"anatomy_humanoid"))
	ast.damage_region("left_leg", 24, &"blunt", true, false)
	CampaignState.player_anatomy_dict = ast.to_dict()
	CampaignState.run_armor_durability["body"] = 22

	CampaignState.complete_expedition(true)
	var rec_st := AnatomyState.from_dict(CampaignState.player_anatomy_dict)
	_assert(int(rec_st.get_region("left_leg").get("integrity", 0)) > 20,
		"Expedition return automatically heals Left Leg trauma at HQ (%d)" % int(rec_st.get_region("left_leg").get("integrity", 0)))
	_assert(int(CampaignState.equipped_armor_durability.get("body", 0)) == 22,
		"Armor wear persists across expedition boundary (22/52) separately from bodily recovery")

	var rep := CampaignState.repair_all_armor_at_hq(true)
	_assert(bool(rep.get("ok", false)) and int(CampaignState.equipped_armor_durability.get("body", 0)) == 52,
		"Explicit HQ Armor repair restores suit durability (22 -> 52/52)")


func _test_v13_enemy_causal_defeat_and_projectile_pipeline() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("arming_sword")
	CampaignState.equip_protection_item("heavy_assault_cuirass")
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_arena(dc, dc.player.grid_pos, 4)

	# Enemy fungal crawler defeated via causal vital core collapse
	var cr := dc._spawn_enemy(&"spore_crawler", dc.player.grid_pos + Vector2i(1, 0))
	var lethal_prof := AttackProfile.make_projectile_profile("player", "Operative", "AP Bolt", 40, 5, &"pierce", "mycelium_core")
	var r_cr := dc.combat_resolver.resolve_ranged_profile(dc.player, cr, lethal_prof, &"drone_bolt")
	_assert(bool(r_cr.get("defeated", false)) and cr.is_dead and cr.anatomy_state.defeat_cause != "",
		"Projectile profile defeats Spore Crawler causally (%s)" % cr.anatomy_state.defeat_cause)

	# Shared projectile pipeline against player: low-penetration vs high-penetration
	var pre_arm_dur := int(CampaignState.run_armor_durability.get("body", 75))
	var low_pen := AttackProfile.make_projectile_profile("drone", "Security Drone", "Light Slug", 6, 1, &"pierce", "chest")
	var r_low := dc.combat_resolver.apply_attack_profile(dc.player, low_pen, dc.player.grid_pos + Vector2i(2, 0), 0.7)
	_assert(bool(r_low.get("injury_prevented", false)) and int(CampaignState.run_armor_durability.get("body", 75)) < pre_arm_dur,
		"Low-penetration projectile absorbed by Heavy Cuirass without body injury")

	var high_pen := AttackProfile.make_projectile_profile("sniper", "Rail Turret", "Sabot Shot", 14, 8, &"pierce", "chest")
	var pre_chest := int(dc.player.anatomy_state.get_region("chest").get("integrity", 55))
	var r_high := dc.combat_resolver.apply_attack_profile(dc.player, high_pen, dc.player.grid_pos + Vector2i(2, 0), 0.7)
	var post_chest := int(dc.player.anatomy_state.get_region("chest").get("integrity", 55))
	_assert(bool(r_high["armor"]["penetrated"]) and post_chest < pre_chest,
		"High-penetration projectile punches through cuirass and injures Chest (%d -> %d)" % [pre_chest, post_chest])
	dc.queue_free()


func _test_v13_combat_feedback_and_wound_ui() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("arming_sword")
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_arena(dc, dc.player.grid_pos, 4)
	var cr := dc._spawn_enemy(&"spore_crawler", dc.player.grid_pos + Vector2i(1, 0))
	cr.anatomy_state.discovery_tier = "observed"

	var bite := CombatFeedbackFmt.attack_family("Low Bite", "cut", "melee")
	_assert(String(bite.get("label", "")) == "BITE", "Attack family classifies bites from intent name")
	var slam := CombatFeedbackFmt.attack_family("Heavy Slam", "blunt", "melee")
	_assert(String(slam.get("label", "")) == "BLUNT STRIKE", "Attack family classifies blunt slams")
	var shock := CombatFeedbackFmt.attack_family("Security Pulse", "electrical", "beam")
	_assert(String(shock.get("label", "")) == "ELECTRIC SHOCK", "Attack family classifies electrical discharges")
	var shot := CombatFeedbackFmt.attack_family("Sentry Line Shot", "pierce", "projectile")
	_assert(String(shot.get("label", "")) == "SHOT", "Attack family classifies projectile shots")

	var pain := CombatFeedbackFmt.pain_tier(12, "severe", "cut", 1)
	_assert(String(pain.get("label", "")) in ["SEAR", "AGONY", "SHOCK"], "Pain tier escalates with severe trauma (%s)" % String(pain.get("label", "")))
	var none_pain := CombatFeedbackFmt.pain_tier(0, "", "", 0)
	_assert(String(none_pain.get("label", "")) == "NONE", "No body damage reports no pain")

	var wp_txt := CombatFeedbackFmt.weak_point_text(cr, 2)
	_assert(wp_txt != "" and (wp_txt.contains("KILL") or wp_txt.contains("DISABLE")),
		"Weak-point guidance names a kill/disable target (%s)" % wp_txt)
	var wp_bb := CombatFeedbackFmt.weak_point_line(cr, 2)
	_assert(wp_bb.contains("[b]") and wp_bb.contains("color="), "Weak-point banner line is BBCode formatted")

	var dv := PresentationEvent.make(
		&"armour_deflected", "spore_crawler", "Spore Crawler", "player", "Operative",
		Vector2i.ZERO, Vector2i.ZERO, &"right_arm", "Right Arm", 6, &"cut", &"deflect",
		{"region_name": "Right Arm", "absorbed": 4, "armor_name": "Sealed Field Suit"}
	)
	var dv_txt := CombatFeedbackFmt.format_deflected(dv)
	_assert(dv_txt.contains("BLOCKED") and dv_txt.contains("Right Arm"),
		"Deflection feedback names the blocked body part")
	dc.hud.show_defence_feedback(dv)
	_assert(dc.hud._hit_feedback_panel.visible and dc.hud._hit_feedback_lbl.text.contains("BLOCKED"),
		"HUD shows blocked/guard feedback")

	var miss := PresentationEvent.make(
		&"attack_missed_or_blocked", "spore_crawler", "Spore Crawler", "player", "Operative",
		Vector2i.ZERO, Vector2i.ZERO, &"bite", "Bite", 0, &"cut", &"miss", {}
	)
	_assert(CombatFeedbackFmt.format_missed(miss).contains("EVADED"),
		"Enemy miss reports that the player evaded")

	var captured: Array = []
	var on_ev := func(ev: PresentationEvent) -> void:
		if ev.event_type == &"body_region_hit" and ev.target_id == cr.entity_id:
			captured.append(ev)
	dc.event_bus.event_emitted.connect(on_ev)

	var prof := AttackProfile.new()
	prof.source_id = "player"
	prof.source_name = "Operative"
	prof.action_id = &"sword_thrust"
	prof.action_name = "Arming Sword Thrust"
	prof.delivery_kind = &"melee"
	prof.damage_type = &"pierce"
	prof.base_damage = 14
	prof.penetration = 3
	prof.target_zone_id = "mycelium_core"
	dc.combat_resolver.apply_attack_profile(cr, prof, dc.player.grid_pos, 0.9)
	_assert(captured.size() == 1, "Enriched body_region_hit emitted once for the struck enemy")
	if not captured.is_empty():
		var ev: PresentationEvent = captured[0]
		_assert(String(ev.extra.get("action_name", "")) == "Arming Sword Thrust",
			"Hit event carries the attack name for feedback (%s)" % String(ev.extra.get("action_name", "")))
		_assert(String(ev.extra.get("damage_type", "")) == "pierce" and String(ev.extra.get("delivery_kind", "")) == "melee",
			"Hit event carries damage type and delivery kind")
		_assert(ev.extra.has("injury_severity") and ev.extra.has("bleed_rate") and ev.extra.has("vital_impacted"),
			"Hit event carries structured injury and vital metadata")
		var incoming := CombatFeedbackFmt.format_incoming(ev)
		_assert(incoming.contains("PIERCE") and incoming.contains("PAIN") and incoming.contains("integrity"),
			"Incoming hit feedback reads attack family, pain, and body integrity: %s" % incoming.replace("\n", " | "))
		var outgoing := CombatFeedbackFmt.format_outgoing(ev, cr)
		_assert(outgoing.contains("YOUR PIERCE") and outgoing.contains("Mycelium Core") and (outgoing.contains("It is now") or outgoing.contains("It can no longer")),
			"Outgoing hit feedback names the strike and the body-part consequence: %s" % outgoing.replace("\n", " | "))
		dc.hud.show_enemy_hit_feedback(ev, cr)
		_assert(dc.hud._hit_feedback_panel.visible and dc.hud._hit_feedback_lbl.text.contains("YOUR PIERCE"),
			"HUD displays enemy hit feedback without an HP bar")
		var plain_wounds := CombatFeedbackFmt.wound_summary(cr, 6, false)
		_assert(plain_wounds != "" and not plain_wounds.contains("[color"),
			"Plain wound summary carries no BBCode for the inspect card (%s)" % plain_wounds)
		dc.hud.show_inspect_actor(cr)
		var inspect_txt: String = dc.hud._inspect_desc.text
		_assert(inspect_txt.contains("STRIKE HERE") and inspect_txt.contains("WOUNDS") \
				and inspect_txt.contains("Mycelium Core") and inspect_txt.contains("[color="),
			"Inspect card uses headed, colour-coded body-part guidance: %s" % inspect_txt.replace("\n", " | "))
		var inc := CombatFeedbackFmt.incapacity_status(cr)
		_assert(not (inc.get("cannot", []) as Array).is_empty() or not (inc.get("weakened", []) as Array).is_empty(),
			"Injury readout lists what the creature can no longer do or has lost")
		var core_cons := AnatomyCapabilityService.get_region_consequence(cr.anatomy_state.get_region("mycelium_core"))
		_assert(core_cons != "", "Region consequence explains what damaging the core does (%s)" % core_cons)
		var art_fc := ContentRegistry.get_weapon_art(&"sword_quick_cut")
		var fc := CombatForecastService.forecast_weapon_art(dc.grid, dc.player, [cr], art_fc, cr.grid_pos, "mycelium_core", 0, dc.visible_cells)
		var ftxt := CombatForecastService.format_compact_bbcode(fc)
		_assert(not fc.is_empty() and not ftxt.contains("Expected:") and not ftxt.contains("Hit:") \
				and not ftxt.contains("Cost:") and ftxt.contains("Aiming:"),
			"Attack forecast uses prose instead of hard stat blocks: %s" % ftxt.replace("\n", " | "))
		# Sticky targeting: moving off the enemy toward the right-hand card must not drop it.
		dc.player_controller.enter_weapon_art(&"sword_quick_cut")
		var router := dc.player_controller.input_router
		var empty := cr.grid_pos + Vector2i(0, -1)
		if dc.grid.get_actor_at(empty) != null:
			empty = cr.grid_pos + Vector2i(0, 1)
		router._handle_mouse_motion(GridCoordinateService.grid_to_world_center(cr.grid_pos))
		router._handle_mouse_motion(GridCoordinateService.grid_to_world_center(empty))
		_assert(router.state.selected_target_cell == cr.grid_pos,
			"Sticky targeting keeps the enemy selected when hovering empty ground")
		router.cancel_action()

	dc.event_bus.event_emitted.disconnect(on_ev)
	_assert(cr.condition_pips.get_child_count() > 0,
		"Wounded enemy shows injury pips instead of an HP bar")

	var fake := PresentationEvent.make(
		&"body_region_hit", "spore_crawler", "Spore Crawler", "player", "Operative",
		Vector2i.ZERO, Vector2i.ZERO, &"right_arm", "Right Arm", 8, &"cut", &"region_hit",
		{
			"action_name": "Crawler Snap", "damage_type": "cut", "delivery_kind": "melee",
			"region_name": "Right Arm", "local_dmg": 7, "hp_dmg": 8,
			"old_state": "normal", "new_state": "impaired", "integrity": 12, "max_integrity": 38,
			"injury_title": "Deep Laceration (Right Arm)", "injury_severity": "moderate",
			"injury_bleeding": true, "bleed_rate": 1,
			"effect_summary": "Attack force reduced & weapon handling strained.",
			"armor": {"is_armored": false, "absorbed_damage": 0},
		}
	)
	dc.hud.show_player_hit_feedback(fake)
	_assert(dc.hud._hit_feedback_panel.visible and dc.hud._hit_feedback_lbl.text.contains("BITE") and dc.hud._hit_feedback_lbl.text.contains("PAIN "),
		"Player hit toast explains bite, pain, injury, and body-part consequence")
	dc.queue_free()


func _test_v13_crippled_enemy_obeys_incapacity_text() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_arena(dc, dc.player.grid_pos, 6)

	# Destroyed locomotors must actually stop the creature walking toward you,
	# otherwise the "cannot move, charge or lunge" line is a lie.
	var crawler := dc._spawn_enemy(&"spore_crawler", dc.player.grid_pos + Vector2i(0, 3))
	crawler.anatomy_state.damage_region("hind_legs", 99, &"cut", true, true)
	_assert(String(crawler.anatomy_state.get_region("hind_legs").get("state", "")) == "destroyed",
		"Hind legs reach destroyed state")
	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(crawler)
	_assert(not bool(caps.get("can_move", true)), "Destroyed legs hard-disable movement capability")
	_assert(not bool(caps.get("can_charge_or_lunge", true)), "Destroyed legs disable charge/lunge")
	var inc := CombatFeedbackFmt.incapacity_status(crawler)
	var cannot: Array = inc.get("cannot", [])
	var lists_move := false
	for s in cannot:
		if String(s).contains("move"):
			lists_move = true
	_assert(lists_move, "Crippled creature reports it cannot move: %s" % str(cannot))

	var leg_pos := crawler.grid_pos
	crawler.alerted = true
	crawler.has_last_known_player_pos = true
	crawler.last_known_player_pos = dc.player.grid_pos
	crawler.current_intent.clear()
	crawler.combat_state = "FREE"
	dc.enemy_ai.take_turn(crawler, dc.player)
	_assert(crawler.grid_pos == leg_pos, "Crippled enemy cannot walk toward the player")
	_assert(crawler.ai_state == "crippled", "Crippled enemy reports a crippled AI state")

	# Destroyed sensory tissue must really blind the creature and drop its fix.
	var blind_one := dc._spawn_enemy(&"spore_crawler", dc.player.grid_pos + Vector2i(3, 0))
	blind_one.anatomy_state.damage_region("sensory_cluster", 99, &"cut", true, true)
	var b_caps := AnatomyCapabilityService.evaluate_actor_capabilities(blind_one)
	_assert(bool(b_caps.get("blind", false)) and not bool(b_caps.get("can_track", true)),
		"Destroyed sensory cluster hard-disables tracking capability")
	_assert(blind_one.get_sight_range() == 1,
		"Blinded creature only senses adjacent cells (got %d)" % blind_one.get_sight_range())
	var b_inc := CombatFeedbackFmt.incapacity_status(blind_one)
	var b_cannot: Array = b_inc.get("cannot", [])
	var lists_sight := false
	for s in b_cannot:
		if String(s).contains("see") or String(s).contains("track"):
			lists_sight = true
	_assert(lists_sight, "Blinded creature reports it cannot see or track: %s" % str(b_cannot))

	var blind_pos := blind_one.grid_pos
	blind_one.alerted = true
	blind_one.has_last_known_player_pos = true
	blind_one.last_known_player_pos = dc.player.grid_pos
	blind_one.current_intent.clear()
	blind_one.combat_state = "FREE"
	dc.enemy_ai.take_turn(blind_one, dc.player)
	_assert(blind_one.grid_pos == blind_pos, "Blinded enemy does not chase a distant player")
	_assert(not blind_one.has_last_known_player_pos, "Blinded enemy drops its last-known player position")

	# Destroyed weapon tissue is not a hard disable, so it must not be claimed as one.
	var seedling := dc._spawn_enemy(&"spore_crawler", dc.player.grid_pos + Vector2i(0, 5))
	seedling.anatomy_state.damage_region("forelimbs", 99, &"cut", true, true)
	var arm_inc := CombatFeedbackFmt.incapacity_status(seedling)
	var arm_cannot: Array = arm_inc.get("cannot", [])
	var wrongly_hard := false
	for s in arm_cannot:
		if String(s).contains("bite") or String(s).contains("strike"):
			wrongly_hard = true
	_assert(not wrongly_hard,
		"Ruined forelimbs read as weakened, not an unenforced absolute: %s" % str(arm_cannot))

	dc.queue_free()


func _test_v13_walk_cost_matches_injury_prose_and_limb_coherence() -> void:
	CampaignState.reset_to_new_campaign()
	var d_scene: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := d_scene.instantiate() as DungeonController
	add_child(dc)
	_clear_arena(dc, dc.player.grid_pos, 4)
	var p := dc.player

	# The displayed movement penalty must be the cost the scheduler really charges.
	var clean := MovementResolver.get_walk_timing(p)
	p.anatomy_state.damage_region("left_leg", 39, &"blunt", true, false)
	var hurt := MovementResolver.get_walk_timing(p)
	_assert(int(hurt.get("ticks", 0)) > int(clean.get("ticks", 0)),
		"Damaged leg makes walking slower (%d -> %d ticks)" % [int(clean.get("ticks", 0)), int(hurt.get("ticks", 0))])
	_assert(int(hurt.get("percent", 0)) == 25,
		"Leg impairment reports the enforced +25%% (+%d%%)" % int(hurt.get("percent", 0)))

	var real_cost := -1
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var r: Dictionary = dc.turn_manager._validate_and_resolve_player_action("move", {"type": "move", "dir": dir})
		if bool(r.get("valid", false)):
			real_cost = int(r.get("time_cost", -1))
			break
	_assert(real_cost == int(hurt.get("ticks", -2)),
		"Walk actually costs the stated ticks (stated %d, charged %d)" % [int(hurt.get("ticks", 0)), real_cost])

	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(p)
	var explained := ""
	for e in (caps.get("provenance", []) as Array):
		if String((e as Dictionary).get("capability", "")) == "Movement Delay":
			explained = String((e as Dictionary).get("explanation", ""))
			break
	_assert(explained.contains(str(hurt.get("ticks", 0))) and explained.contains(str(hurt.get("clean_ticks", 0))),
		"Movement provenance quotes the real walk cost: %s" % explained)

	# A mid-run stat/level sync must not rebuild the body from the stale pre-run save.
	CampaignState.player_speed += 1
	p.sync_from_campaign_state()
	var resynced := MovementResolver.get_walk_timing(p)
	_assert(p.anatomy_state.has_condition("leg_impaired"),
		"Level-up sync keeps the run's leg injury instead of healing it")
	_assert(int(resynced.get("ticks", 0)) > int(resynced.get("clean_ticks", 0)),
		"Injured walk stays slower than clean walk after level-up (%d > %d)" % [int(resynced.get("ticks", 0)), int(resynced.get("clean_ticks", 0))])
	_assert((CampaignState.player_anatomy_dict.get("active_conditions", []) as Array).has("leg_impaired"),
		"Live run injury is published to the campaign snapshot")

	# Parent/child coherence: the leg's segments read with the limb.
	var inh := p.anatomy_state.get_inherited_region_state("left_knee")
	_assert(String(inh.get("state", "")) == "critical" and String(inh.get("source_id", "")) == "left_leg",
		"Knee inherits the wrecked Left Leg state instead of showing 100%%")

	# Plain-language prose for cut vs bruise vs internal damage.
	var cut_p := InjuryProse.describe_injury({"region_name": "Left Leg", "damage_type": "cut", "severity": "moderate", "bleeding": true, "bleed_rate": 1})
	_assert(cut_p.contains("cut") and cut_p.contains("bleeding"),
		"Cut injury prose names the cut and the bleeding: %s" % cut_p)
	var blunt_p := InjuryProse.describe_injury({"region_name": "Left Leg", "damage_type": "blunt", "severity": "minor"})
	_assert(blunt_p.contains("bruised") and blunt_p.contains("swollen"),
		"Bruise prose explains intact-but-painful swelling: %s" % blunt_p)
	var pierce_p := InjuryProse.describe_injury({"region_name": "Chest", "damage_type": "pierce", "severity": "severe", "bleeding": true, "bleed_rate": 2})
	_assert(pierce_p.contains("inside") and pierce_p.contains("bleeding"),
		"Puncture prose explains internal bleeding: %s" % pierce_p)
	var leg_prose := InjuryProse.describe_region(p.anatomy_state.get_region("left_leg"), hurt)
	_assert(leg_prose.contains("Walking costs") and leg_prose.contains(str(hurt.get("ticks", 0))),
		"Leg prose states the concrete walk cost: %s" % leg_prose)

	# The HUD surfaces the same numbers and prose, not a separate estimate.
	dc.hud._body_view_mode = 1
	dc.hud._refresh_body_inspector(p)
	_assert(dc.hud._body_stats_lbl.text.contains("Walk %d ticks" % int(resynced.get("ticks", 0))),
		"Body stats panel shows the real walk cost: %s" % dc.hud._body_stats_lbl.text.left(160))
	dc.hud._body_view_mode = 3
	dc.hud._refresh_body_inspector(p)
	_assert(dc.hud._body_stats_lbl.text.contains("bruised"),
		"Injuries tab uses plain-language prose: %s" % dc.hud._body_stats_lbl.text.left(220))

	dc.queue_free()


func _test_v13_action_bar_differentiation() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_primary_weapon("dagger")
	var packed: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
	var dc := packed.instantiate() as DungeonController
	add_child(dc)
	var p := dc.player
	_clear_arena(dc, p.grid_pos, 4)
	for e in dc.enemies.duplicate():
		if is_instance_valid(e):
			dc.enemies.erase(e)
			e.queue_free()
	dc.hud.refresh_all(p, 1, "Audit Arena")

	# 1. Merged legacy arts (active_in_combat_bar == false) are excluded and slots match keys 1..N.
	var bar_arts := WeaponArtResolver.get_combat_bar_weapon_arts(p, false)
	_assert(not bar_arts.is_empty() and dc.hud._art_slot_ids.size() == bar_arts.size(),
		"Action bar renders exact combat-bar art list (%d arts)" % bar_arts.size())
	_assert(not dc.hud._art_slot_ids.has(&"dagger_impale"),
		"Merged legacy art dagger_impale is hidden from combat bar")

	if bar_arts.size() >= 2:
		dc.player_controller.input_router.select_weapon_art_slot(1)
		var st := dc.player_controller.get_input_state()
		_assert(st != null and st.selected_action_id == bar_arts[1].id,
			"Slot key 2 selects combat-bar index 1 (%s)" % String(bar_arts[1].id))
		dc.player_controller.input_router.cancel_action()

	# 2. Role tags, stamina/tick costs, category left borders, and real Rest recovery.
	var first_art := bar_arts[0]
	var first_btn: Button = dc.hud._art_btns[first_art.id]
	_assert(first_btn.text.contains("[1]") and first_btn.text.contains("Stm") and first_btn.text.contains("t"),
		"Art button shows key, stamina cost, and tick time: %s" % first_btn.text.replace("\n", " | "))
	_assert(first_btn.text.contains("ATK") or first_btn.text.contains("MOV") or first_btn.text.contains("CTL") or first_btn.text.contains("DEF"),
		"Art button shows 3-letter role tag: %s" % first_btn.text.replace("\n", " | "))
	var sb := first_btn.get_theme_stylebox("normal") as StyleBoxFlat
	_assert(sb != null and sb.border_width_left == 3,
		"Art button uses 3px category-colored left border")

	var expected_rec := int(StatResolver.resolve_stamina_recovery(p).get("final_value", 20))
	_assert(dc.hud._recover_btn.text == "[F] Rest +%d" % expected_rec,
		"Rest button shows real stamina recovery (%s)" % dc.hud._recover_btn.text)

	# 3. Advisory availability (⚠ without disabling affordable out-of-range arts) & hover detail.
	_assert(first_btn.text.contains("⚠") and not first_btn.disabled,
		"Out-of-range affordable art shows ⚠ marker while staying clickable")
	dc.hud._show_art_detail(p, first_art)
	_assert(dc.hud._art_detail_lbl.text.contains(first_art.role_label) and dc.hud._art_detail_lbl.text.contains(first_art.ideal_use_case),
		"Art detail line shows role label and ideal use case")

	p.stamina.current_stamina = 0
	dc.hud.refresh_all(p, 1, "Audit Arena")
	var unavail_btn: Button = dc.hud._art_btns[first_art.id]
	_assert(unavail_btn.disabled,
		"Art button disables when player cannot pay stamina cost")

	# 4. Advisor recommendation marks ★ on the recommended art button.
	p.stamina.current_stamina = p.stamina.max_stamina
	var enemy := dc._spawn_enemy(&"spore_crawler", p.grid_pos + Vector2i(1, 0))
	dc.refresh_visibility()
	dc.hud.refresh_all(p, 2, "Audit Arena")
	var adv := CombatAdvisor.recommend(dc.grid, p, dc.enemies, dc.turn_manager.global_tick, dc.visible_cells)
	if bool(adv.get("has_suggestion", false)) and StringName(adv.get("action_kind", &"")) == &"weapon_art":
		var rec_id := StringName(adv.get("action_id", &""))
		var rec_btn: Button = dc.hud._art_btns.get(rec_id, null)
		_assert(rec_btn != null and rec_btn.text.contains("★"),
			"Recommended art button shows ★ marker (%s)" % String(rec_id))
	else:
		_assert(dc.hud._threat_lbl.text.contains("["),
			"Advisor suggestion includes key hint in threat strip")

	dc.queue_free()


func _test_v13_save_load_roundtrip() -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.equip_protection_item("sealed_field_suit")
	CampaignState.equipped_armor_durability["body"] = 31
	var ast := AnatomyState.create_from_definition(ContentRegistry.get_anatomy(&"anatomy_humanoid"))
	ast.damage_region("right_arm", 18, &"cut", true, true)
	CampaignState.player_anatomy_dict = ast.to_dict()

	var payload := CampaignState.to_save_dict()
	CampaignState.reset_to_new_campaign()
	CampaignState.from_save_dict(payload)

	var restored := AnatomyState.from_dict(CampaignState.player_anatomy_dict)
	_assert(int(CampaignState.equipped_armor_durability.get("body", 0)) == 31,
		"Save/load preserves worn armor durability (31/52)")
	_assert(not restored.injuries.is_empty() and int(restored.get_region("right_arm").get("integrity", 0)) < 38,
		"Save/load preserves structured injuries and region integrity")
