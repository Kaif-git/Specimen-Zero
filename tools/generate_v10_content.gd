extends SceneTree

func _init() -> void:
	print("=== Generating v1.0 Weapon Art Audit & Anatomy Metadata ===")
	_update_weapon_arts()
	_update_anatomies()
	print("=== v1.0 Content Update Complete ===")
	quit(0)


func _update_weapon_arts() -> void:
	var art_patches := {
		# Sword (6 distinct tactical roles)
		"sword_quick_cut": {"stamina_cost": 6, "time_cost": 80, "accuracy_bonus": 5, "bleed_chance": 0.25, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Fast low-cost reliable slash that keeps your tempo tight."},
		"sword_lunge": {"stamina_cost": 11, "time_cost": 118, "damage_multiplier": 1.15, "base_damage_bonus": 2, "accuracy_bonus": 0, "bleed_chance": 0.30, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Close a 2-tile gap cleanly while striking."},
		"sword_feint": {"stamina_cost": 6, "time_cost": 70, "damage_multiplier": 0.55, "base_damage_bonus": -2, "accuracy_bonus": 14, "applies_opening_turns": 2, "audit_status": &"KEEP", "ideal_use_case": "Fast setup feint that exposes an enemy guard for follow-up strikes."},
		"sword_draw_cut": {"stamina_cost": 10, "time_cost": 95, "damage_multiplier": 0.95, "accuracy_bonus": 4, "bleed_chance": 0.45, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Slash and step back out of an incoming melee bite lane."},
		"sword_riposte": {"stamina_cost": 9, "time_cost": 78, "damage_multiplier": 1.35, "base_damage_bonus": 6, "interrupt_power": 26, "accuracy_bonus": 10, "bleed_chance": 0.35, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "High-payoff counter into a telegraphing or Off-Guard enemy."},
		"sword_passing_cut": {"stamina_cost": 12, "time_cost": 115, "damage_multiplier": 1.05, "base_damage_bonus": 2, "bleed_chance": 0.35, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Slip past a slow opponent to escape cornering and expose its flank."},

		# Axe (7 arts, sharp distinction between Deep Chop AP/Bleed vs Falling Axe Interrupt Overhead)
		"axe_chop": {"stamina_cost": 8, "time_cost": 105, "bleed_chance": 0.25, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Bread-and-butter chopping cut with modest posture damage."},
		"axe_deep_chop": {"stamina_cost": 14, "time_cost": 130, "damage_multiplier": 1.20, "base_damage_bonus": 3, "armor_penetration": 4, "precision_capable": true, "bleed_chance": 0.65, "bleed_severity": 2, "accuracy_bonus": 0, "audit_status": &"REDESIGN", "ideal_use_case": "Precision carapace-cleaving chop: bypasses heavy plating and inflicts Bleeding."},
		"axe_falling_axe": {"stamina_cost": 20, "time_cost": 160, "damage_multiplier": 1.45, "base_damage_bonus": 7, "armor_penetration": 0, "posture_damage": 36, "interrupt_power": 32, "stagger_turns": 1, "audit_status": &"REDESIGN", "ideal_use_case": "Heavy committed overhead: breaks enemy wind-up with maximum posture shock."},
		"axe_wide_swing": {"stamina_cost": 15, "time_cost": 130, "bleed_chance": 0.35, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Stationary 3-tile sweep against multiple adjacent targets."},
		"axe_cleaving_step": {"stamina_cost": 17, "time_cost": 148, "bleed_chance": 0.30, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Step forward into a crowd sweep from 2 tiles away."},
		"axe_hook": {"stamina_cost": 14, "time_cost": 120, "interrupt_power": 22, "pull_distance": 1, "audit_status": &"KEEP", "ideal_use_case": "Pull ranged kiters out of position or interrupt mid-range wind-ups."},
		"axe_hurl": {"stamina_cost": 19, "time_cost": 140, "interrupt_power": 20, "bleed_chance": 0.45, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Ranged corridor throw; drops the axe on impact tile for retrieval."},

		# Spear
		"spear_thrust": {"stamina_cost": 7, "time_cost": 90, "accuracy_bonus": 6, "audit_status": &"KEEP", "ideal_use_case": "Fast 1..2 reach poke without closing into bite range."},
		"spear_long_thrust": {"stamina_cost": 11, "time_cost": 105, "min_range": 1, "max_range": 3, "armor_penetration": 2, "audit_status": &"KEEP", "ideal_use_case": "Safe 3-tile corridor skewer that chips through carapace."},
		"spear_advancing_thrust": {"stamina_cost": 12, "time_cost": 118, "audit_status": &"KEEP", "ideal_use_case": "Close 1 step while lunging with momentum."},
		"spear_retreating_thrust": {"stamina_cost": 11, "time_cost": 95, "min_range": 1, "max_range": 2, "audit_status": &"REDESIGN", "ideal_use_case": "Strike at 1..2 range and disengage 1 step backward cleanly."},
		"spear_brace": {"stamina_cost": 11, "time_cost": 105, "interrupt_power": 32, "sets_brace_turns": 2, "shield_arc_mode": &"front_narrow", "audit_status": &"KEEP", "ideal_use_case": "Brace a 2-tile lane to impale and stagger approaching/charging foes before impact."},
		"spear_impale": {"stamina_cost": 14, "time_cost": 122, "precision_capable": true, "accuracy_bonus": 10, "armor_penetration": 4, "bleed_chance": 0.60, "bleed_severity": 2, "applies_opening_turns": 2, "audit_status": &"REDESIGN", "ideal_use_case": "Precision puncture targeting specific organs/joints through plating (causes Bleeding)."},
		"spear_twist": {"stamina_cost": 11, "time_cost": 95, "exposed_bonus_damage": 9, "interrupt_power": 20, "stagger_turns": 1, "audit_status": &"REDESIGN", "ideal_use_case": "Punish an already Off-Guard or Bleeding target up close for bonus impact and stagger."},

		# Hammer
		"hammer_smash": {"stamina_cost": 9, "time_cost": 115, "audit_status": &"KEEP", "ideal_use_case": "Solid crushing blow with high posture damage and zero bleed."},
		"hammer_stunning_blow": {"stamina_cost": 17, "time_cost": 148, "interrupt_power": 38, "stagger_turns": 1, "posture_damage": 38, "audit_status": &"KEEP", "ideal_use_case": "Cancel dangerous wind-ups and stagger light/medium enemies."},
		"hammer_knockback": {"stamina_cost": 13, "time_cost": 112, "knockback_distance": 2, "audit_status": &"KEEP", "ideal_use_case": "Blast foes away into walls or hazards (collision bonus damage)."},
		"hammer_bonebreaker": {"stamina_cost": 17, "time_cost": 152, "precision_capable": true, "accuracy_bonus": 6, "posture_damage": 36, "audit_status": &"REDESIGN", "ideal_use_case": "Targeted structural shatter: crushes limbs/carapace with amplified local integrity damage."},
		"hammer_crushing_leap": {"stamina_cost": 21, "time_cost": 178, "audit_status": &"KEEP", "ideal_use_case": "Leap onto ranged/backline targets across 2..3 tiles."},
		"hammer_area_smash": {"stamina_cost": 18, "time_cost": 158, "audit_status": &"KEEP", "ideal_use_case": "Sweep adjacent foes with blunt shockwaves."},

		# Short Blade (Dagger — resolve dagger_gap_strike vs dagger_impale overlap via MERGE!)
		"dagger_quick_cut": {"stamina_cost": 4, "time_cost": 65, "accuracy_bonus": 8, "bleed_chance": 0.25, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Fastest low-stamina strike in the arsenal (beats almost any wind-up)."},
		"dagger_slip_inside": {"stamina_cost": 6, "time_cost": 75, "audit_status": &"KEEP", "ideal_use_case": "Sidestep into an enemy flank and leave them Off-Guard."},
		"dagger_gap_strike": {"stamina_cost": 10, "time_cost": 92, "armor_penetration": 6, "exposed_bonus_damage": 8, "precision_capable": true, "accuracy_bonus": 15, "applies_opening_turns": 1, "bleed_chance": 0.55, "bleed_severity": 2, "audit_status": &"REDESIGN", "ideal_use_case": "Focused armour-gap puncture (+15% accuracy, AP 6, Bleed + Off-Guard exploit)."},
		"dagger_impale": {"stamina_cost": 11, "time_cost": 100, "armor_penetration": 4, "precision_capable": true, "bleed_chance": 0.50, "bleed_severity": 2, "applies_opening_turns": 2, "audit_status": &"MERGE", "merged_into_art_id": &"dagger_gap_strike", "active_in_combat_bar": false, "ideal_use_case": "Merged into Gap Strike on active bar to eliminate precision redundancy (full access preserved in Setup/Debug)."},
		"dagger_backstep_cut": {"stamina_cost": 8, "time_cost": 78, "bleed_chance": 0.35, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Fast slash that retreats out of counterattack range."},
		"dagger_twist": {"stamina_cost": 10, "time_cost": 82, "exposed_bonus_damage": 10, "stagger_turns": 1, "audit_status": &"REDESIGN", "ideal_use_case": "Capitalize on Opening/Bleeding wounds for high burst and Stagger."},
		"dagger_rush_of_cuts": {"stamina_cost": 15, "time_cost": 118, "bleed_chance": 0.45, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "3 quick cuts stacking Bleeding on soft, unarmoured targets."},

		# Two-Handed
		"th_heavy_cleave": {"stamina_cost": 11, "time_cost": 128, "bleed_chance": 0.35, "bleed_severity": 1, "audit_status": &"KEEP", "ideal_use_case": "Wide heavy reach-1 cleave with strong raw damage."},
		"th_weapon_guard": {"stamina_cost": 11, "time_cost": 100, "sets_guard_turns": 2, "shield_arc_mode": &"front_wide", "mitigation_ratio": 0.55, "applies_opening_turns": 2, "audit_status": &"REDESIGN", "ideal_use_case": "Half-sword broad guard: cuts incoming frontal/side damage 55% and primes a riposte opening."},
		"th_hard_parry": {"stamina_cost": 14, "time_cost": 92, "interrupt_power": 42, "stagger_turns": 1, "parry_window_ticks": 110, "shield_arc_mode": &"weapon_parry", "mitigation_ratio": 0.85, "audit_status": &"REDESIGN", "ideal_use_case": "Timed blade parry against a winding/committed strike: nullifies impact, PARRIES enemy (+75t delay), and opens counter."},
		"th_driving_blow": {"stamina_cost": 17, "time_cost": 150, "knockback_distance": 1, "audit_status": &"KEEP", "ideal_use_case": "Advance into the enemy and shove them backward 1 tile."},
		"th_overwhelming_blow": {"stamina_cost": 24, "time_cost": 190, "posture_damage": 48, "audit_status": &"KEEP", "ideal_use_case": "Slow high-commitment finisher during enemy Recovery/Stagger windows."},

		# Small Shield (Buckler)
		"shield_deflect": {"stamina_cost": 7, "time_cost": 72, "sets_guard_turns": 1, "shield_arc_mode": &"front_narrow", "parry_window_ticks": 100, "mitigation_ratio": 0.80, "applies_opening_turns": 2, "audit_status": &"REDESIGN", "ideal_use_case": "Quick frontal deflection stance: PARRIES light/medium strikes inside 90° arc (+55t enemy recovery & Opening). Overwhelmed by massive Brute charges."},
		"shield_tap": {"stamina_cost": 7, "time_cost": 78, "interrupt_power": 26, "audit_status": &"KEEP", "ideal_use_case": "Fast buckler rim jab to interrupt enemy wind-up before impact."},
		"shield_check": {"stamina_cost": 11, "time_cost": 98, "knockback_distance": 1, "applies_opening_turns": 1, "audit_status": &"KEEP", "ideal_use_case": "Shoulder/shield slam pushing foes back 1 tile and leaving them Off-Guard."},

		# Large Shield (Riot Shield)
		"shield_advance": {"stamina_cost": 11, "time_cost": 110, "sets_guard_turns": 2, "shield_arc_mode": &"front_wide", "mitigation_ratio": 0.75, "audit_status": &"REDESIGN", "ideal_use_case": "Advance behind a 180° Riot Wall: blocks 75% of heavy hits & corridor charges and prevents knockback."},
		"shield_bash": {"stamina_cost": 14, "time_cost": 122, "interrupt_power": 36, "stagger_turns": 1, "audit_status": &"KEEP", "ideal_use_case": "Heavy shield impact that halts committed threats and staggers."},
		"shield_wall_press": {"stamina_cost": 17, "time_cost": 145, "knockback_distance": 2, "audit_status": &"KEEP", "ideal_use_case": "2-tile heavy riot shove creating breathing room or wall collisions."},

		# Unarmed
		"unarmed_quick_jab": {"stamina_cost": 3, "time_cost": 65, "accuracy_bonus": 8, "audit_status": &"KEEP", "ideal_use_case": "Near-free 65-tick strike always usable even when low on stamina."},
		"unarmed_palm_strike": {"stamina_cost": 7, "time_cost": 88, "interrupt_power": 16, "knockback_distance": 1, "audit_status": &"KEEP", "ideal_use_case": "Quick open-palm shove creating 1-tile separation."},
		"unarmed_clinch": {"stamina_cost": 8, "time_cost": 92, "applies_opening_turns": 2, "audit_status": &"KEEP", "ideal_use_case": "Twist enemy facing sideways and expose flank."},
		"unarmed_trip": {"stamina_cost": 8, "time_cost": 90, "precision_capable": true, "accuracy_bonus": 8, "stagger_turns": 1, "interrupt_power": 22, "applies_opening_turns": 2, "audit_status": &"REDESIGN", "ideal_use_case": "Targeted leg sweep that trips and staggers grounded foes."},
		"unarmed_disengage_step": {"stamina_cost": 6, "time_cost": 75, "audit_status": &"KEEP", "ideal_use_case": "Quick check + step back out of danger."},
	}

	var updated := 0
	for aid: String in art_patches.keys():
		var path := "res://data/weapon_arts/%s.tres" % aid
		if not ResourceLoader.exists(path):
			push_warning("Missing art resource: %s" % path)
			continue
		var res := ResourceLoader.load(path) as WeaponArtData
		if res == null:
			continue
		var p: Dictionary = art_patches[aid]
		for k: String in p.keys():
			res.set(k, p[k])
		ResourceSaver.save(res, path)
		updated += 1
	print("Updated weapon arts: %d" % updated)


func _update_anatomies() -> void:
	var anat_specs := {
		"anatomy_humanoid": {
			"tissue_type": &"organic", "bleed_capable": true,
			"regions": {
				"head": {"structural_group": &"sensory", "size_class": &"small", "precision_difficulty": -12, "bleed_susceptible": true},
				"skull": {"structural_group": &"protection", "size_class": &"small", "precision_difficulty": -10, "bleed_susceptible": false},
				"face": {"structural_group": &"sensory", "size_class": &"tiny", "precision_difficulty": -18, "bleed_susceptible": true},
				"torso": {"structural_group": &"core", "size_class": &"large", "precision_difficulty": 8, "bleed_susceptible": true},
				"chest": {"structural_group": &"respiratory", "size_class": &"medium", "precision_difficulty": 5, "bleed_susceptible": true},
				"abdomen": {"structural_group": &"core", "size_class": &"medium", "precision_difficulty": 4, "bleed_susceptible": true},
				"back": {"structural_group": &"stabilizer", "size_class": &"large", "precision_difficulty": 6, "bleed_susceptible": true},
				"pelvis": {"structural_group": &"stabilizer", "size_class": &"medium", "precision_difficulty": 0, "bleed_susceptible": true},
				"skin_barrier": {"structural_group": &"protection", "size_class": &"large", "precision_difficulty": 10, "targetable": false, "non_targetable_reason": "Continuous outer epidermis rolled into primary hit zones."},
				"left_arm": {"structural_group": &"attack", "size_class": &"medium", "precision_difficulty": -4},
				"right_arm": {"structural_group": &"attack", "size_class": &"medium", "precision_difficulty": -4},
				"left_leg": {"structural_group": &"locomotion", "size_class": &"medium", "precision_difficulty": -2},
				"right_leg": {"structural_group": &"locomotion", "size_class": &"medium", "precision_difficulty": -2},
			},
		},
		"anatomy_spore_crawler": {
			"tissue_type": &"organic", "bleed_capable": true,
			"regions": {
				"sensory_cluster": {"structural_group": &"sensory", "size_class": &"small", "precision_difficulty": -15, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, -4)},
				"carapace": {"structural_group": &"protection", "size_class": &"large", "precision_difficulty": 12, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, -1)},
				"mycelium_core": {"structural_group": &"core", "size_class": &"medium", "precision_difficulty": -10, "exposure_state": &"covered_by_parent", "protected_by_region_id": &"carapace", "non_targetable_reason": "Protected beneath Dorsal Carapace — impair carapace or flank first.", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, 2)},
				"forelimbs": {"structural_group": &"attack", "size_class": &"medium", "precision_difficulty": -2, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(-4, 2)},
				"hind_legs": {"structural_group": &"locomotion", "size_class": &"medium", "precision_difficulty": -2, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(4, 4)},
			},
		},
		"anatomy_spore_stalker": {
			"tissue_type": &"organic", "bleed_capable": true,
			"regions": {
				"head": {"structural_group": &"sensory", "size_class": &"small", "precision_difficulty": -15, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, -5)},
				"torso": {"structural_group": &"core", "size_class": &"medium", "precision_difficulty": 6, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, 0)},
				"hind_limbs": {"structural_group": &"locomotion", "size_class": &"medium", "precision_difficulty": -4, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, 5)},
			},
		},
		"anatomy_spore_lobber": {
			"tissue_type": &"organic", "bleed_capable": true,
			"regions": {
				"spore_sac": {"structural_group": &"core", "size_class": &"medium", "precision_difficulty": 4, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(2, -4)},
				"carapace": {"structural_group": &"protection", "size_class": &"large", "precision_difficulty": 10, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, 0)},
				"legs": {"structural_group": &"locomotion", "size_class": &"medium", "precision_difficulty": -2, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, 5)},
			},
		},
		"anatomy_security_drone": {
			"tissue_type": &"mechanical", "bleed_capable": false,
			"regions": {
				"optic_array": {"structural_group": &"sensory", "size_class": &"small", "precision_difficulty": -16, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, -4)},
				"chassis_shell": {"structural_group": &"protection", "size_class": &"large", "precision_difficulty": 12, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, 0)},
				"processor_bay": {"structural_group": &"neural", "size_class": &"small", "precision_difficulty": -12, "exposure_state": &"covered_by_parent", "protected_by_region_id": &"chassis_shell", "non_targetable_reason": "Shielded inside Chassis Shell — break Chassis Shell or use high-AP pierce.", "bleed_susceptible": false, "target_anchor_offset": Vector2(2, -1)},
				"stabilizers": {"structural_group": &"locomotion", "size_class": &"medium", "precision_difficulty": -4, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, 4)},
			},
		},
		"anatomy_security_sentry": {
			"tissue_type": &"mechanical", "bleed_capable": false,
			"regions": {
				"turret_head": {"structural_group": &"sensory", "size_class": &"small", "precision_difficulty": -12, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, -4)},
				"pedestal": {"structural_group": &"protection", "size_class": &"large", "precision_difficulty": 12, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, 3)},
			},
		},
		"anatomy_grafted_sentinel": {
			"tissue_type": &"hybrid", "bleed_capable": true,
			"regions": {
				"sensor_eye": {"structural_group": &"sensory", "size_class": &"small", "precision_difficulty": -18, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, -5)},
				"outer_graft": {"structural_group": &"protection", "size_class": &"large", "precision_difficulty": 8, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, 0)},
				"limb_rig": {"structural_group": &"locomotion", "size_class": &"medium", "precision_difficulty": -2, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, 5)},
			},
		},
		"anatomy_containment_brute": {
			"tissue_type": &"organic", "bleed_capable": true,
			"regions": {
				"head": {"structural_group": &"sensory", "size_class": &"small", "precision_difficulty": -15, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, -5)},
				"plated_shoulder": {"structural_group": &"protection", "size_class": &"large", "precision_difficulty": 12, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(-3, -2)},
				"structural_core": {"structural_group": &"stabilizer", "size_class": &"medium", "precision_difficulty": -8, "exposure_state": &"covered_by_parent", "protected_by_region_id": &"plated_shoulder", "non_targetable_reason": "Guarded behind Plated Shoulder — crack plating or flank.", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, 1)},
				"crushing_arms": {"structural_group": &"attack", "size_class": &"medium", "precision_difficulty": 0, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(4, 0)},
				"heavy_legs": {"structural_group": &"locomotion", "size_class": &"medium", "precision_difficulty": -2, "exposure_state": &"exposed", "bleed_susceptible": true, "target_anchor_offset": Vector2(0, 5)},
			},
		},
		"anatomy_rooted_custodian": {
			"tissue_type": &"hybrid", "bleed_capable": false,
			"regions": {
				"canopy_crown": {"structural_group": &"sensory", "size_class": &"small", "precision_difficulty": -14, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, -5)},
				"bark_shell": {"structural_group": &"protection", "size_class": &"large", "precision_difficulty": 12, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, 0)},
				"root_tendrils": {"structural_group": &"locomotion", "size_class": &"medium", "precision_difficulty": 2, "exposure_state": &"exposed", "bleed_susceptible": false, "target_anchor_offset": Vector2(0, 5)},
			},
		},
	}

	var updated := 0
	for aid: String in anat_specs.keys():
		var path := "res://data/anatomies/%s.tres" % aid
		if not ResourceLoader.exists(path):
			continue
		var anat := ResourceLoader.load(path) as AnatomyDefinition
		if anat == null:
			continue
		var spec: Dictionary = anat_specs[aid]
		anat.tissue_type = spec.get("tissue_type", &"organic")
		anat.bleed_capable = bool(spec.get("bleed_capable", true))
		var rmap: Dictionary = spec.get("regions", {})
		for reg: BodyRegionDefinition in anat.body_regions:
			if reg == null:
				continue
			var rid := String(reg.id)
			if rmap.has(rid):
				var rp: Dictionary = rmap[rid]
				for k: String in rp.keys():
					reg.set(k, rp[k])
		ResourceSaver.save(anat, path)
		updated += 1
	print("Updated anatomies: %d" % updated)
