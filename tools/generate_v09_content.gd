extends SceneTree

const PrototypeFeatureConfigScript = preload("res://scripts/data/PrototypeFeatureConfig.gd")
const MovementActionDataScript = preload("res://scripts/data/MovementActionData.gd")

func _init() -> void:
	_gen_configs()
	_update_and_add_weapon_arts()
	_update_weapons()
	_enrich_anatomies()
	_tune_enemy_speeds()
	print("V0.9 CONTENT GENERATION COMPLETE!")
	quit(0)


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Failed saving %s (err=%d)" % [path, err])


func _gen_configs() -> void:
	var cfg = PrototypeFeatureConfigScript.new()
	cfg.id = &"prototype_features"
	cfg.combat_first_mode = true
	cfg.show_research_ui = false
	cfg.show_hq_progression_ui = false
	cfg.show_specimen_management_ui = false
	cfg.show_old_firearm_content = false
	cfg.show_old_magic_content = false
	cfg.show_debug_combat_panel = true
	cfg.unlock_all_weapons_for_test = true
	cfg.unlock_all_weapon_arts_for_test = true
	cfg.show_anatomy_debug_detail = true
	_save(cfg, "res://data/config/prototype_features.tres")

	var dash = MovementActionDataScript.new()
	dash.id = &"dash_default"
	dash.display_name = "Dash"
	dash.description = "Burst cardinal movement up to 2 clear cells. Stops before obstacles and actors."
	dash.max_cells = 2
	dash.stamina_cost = 18
	dash.min_stamina = 18
	dash.time_cost = 145
	dash.cardinal_only = true
	dash.attack_during_move = false
	dash.stops_on_blockers = true
	_save(dash, "res://data/config/dash_default.tres")

	var run_cfg = MovementActionDataScript.new()
	run_cfg.id = &"run_default"
	run_cfg.display_name = "Run"
	run_cfg.description = "Traverse up to 3 consecutive clear cardinal cells. Stops before hostiles, doors, and walls."
	run_cfg.max_cells = 3
	run_cfg.stamina_cost = 0
	run_cfg.min_stamina = 0
	run_cfg.time_cost = 85
	run_cfg.cardinal_only = true
	run_cfg.attack_during_move = false
	run_cfg.stops_on_blockers = true
	_save(run_cfg, "res://data/config/run_default.tres")


func _make_art(
	id: StringName, dname: String, desc: String, fam: StringName,
	stam: int, tcost: int, min_r: int, max_r: int, shape: StringName,
	chan: StringName, bonus: int, mult: float, posture: int,
	opts: Dictionary = {}
) -> WeaponArtData:
	var a := WeaponArtData.new()
	a.id = id
	a.display_name = dname
	a.description = desc
	a.weapon_family = fam
	a.stamina_cost = stam
	a.time_cost = tcost
	a.min_range = min_r
	a.max_range = max_r
	a.targeting_shape = shape
	a.damage_channel = chan
	a.base_damage_bonus = bonus
	a.damage_multiplier = mult
	a.posture_damage = posture
	a.is_basic_fallback = bool(opts.get("basic", false))
	a.starter_unlocked = bool(opts.get("starter", true))
	a.unlock_order = int(opts.get("unlock_order", 0))
	a.mastery_unlock_uses = int(opts.get("unlock_uses", 0))
	a.target_limit = int(opts.get("target_limit", 1))
	a.secondary_target_mult = float(opts.get("sec_mult", 0.75))
	a.multi_hit_count = int(opts.get("multi", 1))
	a.armor_penetration = int(opts.get("ap", 0))
	a.exposed_bonus_damage = int(opts.get("exposed_bonus", 0))
	a.interrupt_power = int(opts.get("interrupt", 0))
	a.knockback_distance = int(opts.get("kb", 0))
	a.pull_distance = int(opts.get("pull", 0))
	a.stagger_turns = int(opts.get("stagger", 0))
	a.movement_pattern = StringName(opts.get("move", &"none"))
	a.requires_enemy_telegraph = bool(opts.get("req_tele", false))
	a.applies_opening_turns = int(opts.get("opening", 0))
	a.precision_capable = bool(opts.get("precision", false))
	a.crowded_penalty_mult = float(opts.get("crowded_mult", 1.0))
	a.disarms_weapon = bool(opts.get("disarm", false))
	a.sets_brace_turns = int(opts.get("brace", 0))
	a.sets_guard_turns = int(opts.get("guard", 0))
	a.handling_requirement_bonus = int(opts.get("req_str", 0))
	for tg in opts.get("tags", []):
		a.tags.append(StringName(tg))
	a.role_label = String(opts.get("role", "Attack"))
	a.action_category = StringName(opts.get("cat", &"attack"))
	a.animation_id = StringName(opts.get("anim", &"slash"))
	a.sound_id = StringName(opts.get("sfx", &"melee"))
	a.vfx_id = StringName(opts.get("vfx", &"quick_cut"))
	a.icon_id = String(opts.get("icon", "art_" + String(fam)))
	return a


func _update_and_add_weapon_arts() -> void:
	# Create missing v0.9 required arts & refine existing ones
	var new_arts: Array[WeaponArtData] = [
		_make_art(&"axe_deep_chop", "Deep Chop", "Committed splitting chop that bites past surface plating and jars posture.", &"axe", 14, 135, 1, 1, &"single", &"cut", 4, 1.25, 22, {
			"starter": true, "unlock_order": 0, "ap": 2, "tags": [&"edge", &"heavy"],
			"role": "Armor Break", "cat": &"attack", "vfx": &"heavy_strike", "icon": "art_axe",
		}),
		_make_art(&"spear_impale", "Impale", "Driven spear point at 1-2 range; pierces armour and creates an Exposed Opening.", &"spear", 14, 120, 1, 2, &"line", &"pierce", 3, 1.2, 18, {
			"starter": true, "unlock_order": 3, "ap": 3, "opening": 2, "tags": [&"reach", &"pierce"],
			"role": "Precision", "cat": &"attack", "vfx": &"thrust", "icon": "art_spear",
		}),
		_make_art(&"spear_twist", "Twist", "Wrench the spearhead inside an adjacent foe, punishing Openings and disrupting balance.", &"spear", 11, 95, 1, 1, &"single", &"pierce", 1, 1.05, 20, {
			"starter": true, "unlock_order": 4, "exposed_bonus": 8, "interrupt": 18, "tags": [&"punish", &"control"],
			"role": "Punish", "cat": &"control", "vfx": &"thrust", "icon": "art_spear",
		}),
		_make_art(&"hammer_area_smash", "Area Smash", "Sweeping ground-shaking hammer slam across up to 3 adjacent tiles.", &"hammer", 19, 165, 1, 1, &"arc", &"blunt", 3, 1.1, 32, {
			"starter": true, "unlock_order": 3, "target_limit": 3, "sec_mult": 0.8, "tags": [&"multi_target", &"sweep", &"blunt"],
			"role": "Area Control", "cat": &"attack", "vfx": &"hammer_impact", "icon": "art_hammer",
		}),
		_make_art(&"dagger_impale", "Impale", "Surgical deep thrust with the short blade into unarmoured seams, creating an Opening.", &"short_blade", 11, 100, 1, 1, &"single", &"pierce", 2, 1.15, 12, {
			"starter": true, "unlock_order": 3, "ap": 4, "opening": 2, "precision": true, "tags": [&"precision", &"pierce"],
			"role": "Precision", "cat": &"attack", "vfx": &"thrust", "icon": "art_dagger",
		}),
		_make_art(&"dagger_twist", "Twist", "Twist the short blade inside an Exposed Opening for burst damage and stagger.", &"short_blade", 10, 85, 1, 1, &"single", &"cut", 0, 1.0, 18, {
			"starter": true, "unlock_order": 4, "exposed_bonus": 9, "stagger": 1, "tags": [&"punish", &"stagger"],
			"role": "Punish", "cat": &"control", "vfx": &"quick_cut", "icon": "art_dagger",
		}),
		_make_art(&"unarmed_trip", "Trip", "Sweep an adjacent opponent's legs, staggering them and opening their guard.", &"unarmed", 8, 90, 1, 1, &"single", &"blunt", -2, 0.75, 26, {
			"starter": true, "unlock_order": 4, "stagger": 1, "opening": 2, "interrupt": 20, "tags": [&"control", &"stagger"],
			"role": "Control", "cat": &"control", "vfx": &"knockback", "icon": "art_unarmed",
		}),
	]
	for a in new_arts:
		_save(a, "res://data/weapon_arts/%s.tres" % String(a.id))

	# Metadata table for all existing weapon arts (role_label, action_category, vfx_id, icon_id, optional display_name fix)
	var meta := {
		"sword_quick_cut": {"role": "Basic Strike", "cat": &"attack", "vfx": &"quick_cut", "icon": "art_sword"},
		"sword_lunge": {"role": "Gap Closer", "cat": &"movement", "vfx": &"lunge", "icon": "art_sword"},
		"sword_draw_cut": {"role": "Retreat", "cat": &"movement", "vfx": &"retreat_cut", "icon": "art_sword"},
		"sword_feint": {"role": "Opening", "cat": &"control", "vfx": &"feint", "icon": "art_sword"},
		"sword_riposte": {"role": "Counter", "cat": &"defence", "vfx": &"parry", "icon": "art_sword"},
		"sword_passing_cut": {"role": "Displacement", "cat": &"movement", "vfx": &"lunge", "icon": "art_sword"},

		"axe_chop": {"role": "Basic Strike", "cat": &"attack", "vfx": &"heavy_strike", "icon": "art_axe"},
		"axe_wide_swing": {"role": "Sweep", "cat": &"attack", "vfx": &"wide_swing", "icon": "art_axe"},
		"axe_hook": {"role": "Displacement", "cat": &"control", "vfx": &"hook", "icon": "art_axe"},
		"axe_cleaving_step": {"role": "Gap Closer", "cat": &"movement", "vfx": &"wide_swing", "icon": "art_axe"},
		"axe_falling_axe": {"role": "Heavy Overhead", "cat": &"attack", "vfx": &"heavy_strike", "icon": "art_axe"},
		"axe_hurl": {"role": "Ranged Throw", "cat": &"attack", "vfx": &"projectile", "icon": "art_axe"},

		"spear_thrust": {"role": "Basic Reach", "cat": &"attack", "vfx": &"thrust", "icon": "art_spear"},
		"spear_long_thrust": {"role": "Long Reach", "cat": &"attack", "vfx": &"thrust", "icon": "art_spear"},
		"spear_retreating_thrust": {"role": "Retreat", "cat": &"movement", "vfx": &"retreat_cut", "icon": "art_spear"},
		"spear_advancing_thrust": {"role": "Gap Closer", "cat": &"movement", "vfx": &"lunge", "icon": "art_spear"},
		"spear_brace": {"name": "Brace", "role": "Area Control", "cat": &"defence", "vfx": &"parry", "icon": "art_spear"},

		"hammer_smash": {"role": "Basic Strike", "cat": &"attack", "vfx": &"hammer_impact", "icon": "art_hammer"},
		"hammer_stunning_blow": {"role": "Interrupt", "cat": &"control", "vfx": &"hammer_impact", "icon": "art_hammer"},
		"hammer_knockback": {"role": "Displacement", "cat": &"control", "vfx": &"knockback", "icon": "art_hammer"},
		"hammer_bonebreaker": {"role": "Precision", "cat": &"attack", "vfx": &"hammer_impact", "icon": "art_hammer"},
		"hammer_crushing_leap": {"role": "Gap Closer", "cat": &"movement", "vfx": &"hammer_impact", "icon": "art_hammer"},

		"dagger_quick_cut": {"role": "Fast Strike", "cat": &"attack", "vfx": &"quick_cut", "icon": "art_dagger"},
		"dagger_slip_inside": {"role": "Flank Step", "cat": &"movement", "vfx": &"lunge", "icon": "art_dagger"},
		"dagger_backstep_cut": {"role": "Retreat", "cat": &"movement", "vfx": &"retreat_cut", "icon": "art_dagger"},
		"dagger_gap_strike": {"role": "Precision", "cat": &"attack", "vfx": &"thrust", "icon": "art_dagger"},
		"dagger_rush_of_cuts": {"role": "Multi-Hit", "cat": &"attack", "vfx": &"quick_cut", "icon": "art_dagger"},

		"th_heavy_cleave": {"role": "Basic Cleave", "cat": &"attack", "vfx": &"heavy_strike", "icon": "art_two_handed"},
		"th_weapon_guard": {"role": "Active Defence", "cat": &"defence", "vfx": &"parry", "icon": "art_two_handed"},
		"th_hard_parry": {"role": "Counter", "cat": &"defence", "vfx": &"parry", "icon": "art_two_handed"},
		"th_overwhelming_blow": {"role": "Posture Break", "cat": &"attack", "vfx": &"hammer_impact", "icon": "art_two_handed"},
		"th_driving_blow": {"role": "Displacement", "cat": &"movement", "vfx": &"knockback", "icon": "art_two_handed"},

		"shield_deflect": {"role": "Counter", "cat": &"defence", "vfx": &"parry", "icon": "art_shield"},
		"shield_tap": {"role": "Interrupt", "cat": &"control", "vfx": &"parry", "icon": "art_shield"},
		"shield_check": {"role": "Displacement", "cat": &"control", "vfx": &"knockback", "icon": "art_shield"},
		"shield_bash": {"role": "Interrupt", "cat": &"control", "vfx": &"hammer_impact", "icon": "art_shield"},
		"shield_advance": {"role": "Advance Guard", "cat": &"defence", "vfx": &"parry", "icon": "art_shield"},
		"shield_wall_press": {"role": "Displacement", "cat": &"control", "vfx": &"knockback", "icon": "art_shield"},

		"unarmed_quick_jab": {"role": "Basic Strike", "cat": &"attack", "vfx": &"quick_cut", "icon": "art_unarmed"},
		"unarmed_palm_strike": {"role": "Displacement", "cat": &"control", "vfx": &"knockback", "icon": "art_unarmed"},
		"unarmed_clinch": {"role": "Control", "cat": &"control", "vfx": &"hook", "icon": "art_unarmed"},
		"unarmed_disengage_step": {"role": "Retreat", "cat": &"movement", "vfx": &"retreat_cut", "icon": "art_unarmed"},
	}

	for aid in meta.keys():
		var path := "res://data/weapon_arts/%s.tres" % aid
		var wa := load(path) as WeaponArtData
		if wa == null:
			continue
		var m: Dictionary = meta[aid]
		if m.has("name"):
			wa.display_name = String(m["name"])
		wa.role_label = String(m["role"])
		wa.action_category = m["cat"]
		wa.vfx_id = m["vfx"]
		wa.icon_id = String(m["icon"])
		_save(wa, path)


func _update_weapons() -> void:
	var updates := {
		"field_axe": {
			"arts": [&"axe_chop", &"axe_deep_chop", &"axe_wide_swing", &"axe_hook", &"axe_cleaving_step", &"axe_falling_axe", &"axe_hurl"],
			"starters": [&"axe_chop", &"axe_deep_chop", &"axe_wide_swing", &"axe_hook"],
		},
		"breach_spear": {
			"arts": [&"spear_thrust", &"spear_long_thrust", &"spear_advancing_thrust", &"spear_retreating_thrust", &"spear_brace", &"spear_impale", &"spear_twist"],
			"starters": [&"spear_thrust", &"spear_long_thrust", &"spear_retreating_thrust", &"spear_impale"],
		},
		"heavy_maul": {
			"arts": [&"hammer_smash", &"hammer_stunning_blow", &"hammer_knockback", &"hammer_bonebreaker", &"hammer_crushing_leap", &"hammer_area_smash"],
			"starters": [&"hammer_smash", &"hammer_stunning_blow", &"hammer_knockback", &"hammer_area_smash"],
		},
		"utility_dagger": {
			"arts": [&"dagger_quick_cut", &"dagger_slip_inside", &"dagger_gap_strike", &"dagger_impale", &"dagger_twist", &"dagger_backstep_cut", &"dagger_rush_of_cuts"],
			"starters": [&"dagger_quick_cut", &"dagger_slip_inside", &"dagger_backstep_cut", &"dagger_impale"],
		},
		"unarmed": {
			"arts": [&"unarmed_quick_jab", &"unarmed_palm_strike", &"unarmed_clinch", &"unarmed_trip", &"unarmed_disengage_step"],
			"starters": [&"unarmed_quick_jab", &"unarmed_palm_strike", &"unarmed_clinch", &"unarmed_trip", &"unarmed_disengage_step"],
		},
	}
	for wid in updates.keys():
		var path := "res://data/weapons/%s.tres" % wid
		var w := load(path) as WeaponData
		if w == null:
			continue
		w.available_art_ids.clear()
		for aid in updates[wid]["arts"]:
			w.available_art_ids.append(aid)
		w.starter_art_ids.clear()
		for sid in updates[wid]["starters"]:
			w.starter_art_ids.append(sid)
		_save(w, path)


func _r(id: StringName, dname: String, parent: StringName, roll: bool, ntype: StringName, role: String, pos: Vector2, sz: Vector2, integ: int, wf: float, wfl: float, woh: float, cap: Array, imp: StringName, arm: Array = [0, 0, 0], tags: Array = [], vuln: bool = false) -> BodyRegionDefinition:
	var r := BodyRegionDefinition.new()
	r.id = id
	r.display_name = dname
	r.parent_region_id = parent
	r.rolls_up_to_parent = roll
	r.node_type = ntype
	r.functional_role = role
	r.diagram_pos = pos
	r.diagram_size = sz
	r.base_integrity = integ
	r.hit_weight_front = wf
	r.hit_weight_flank = wfl
	r.hit_weight_overhead = woh
	for c in cap:
		r.linked_capabilities.append(StringName(c))
	r.impairment_condition_id = imp
	r.cut_armor = int(arm[0])
	r.pierce_armor = int(arm[1])
	r.blunt_armor = int(arm[2])
	for t in tags:
		r.tissue_tags.append(StringName(t))
	r.is_vulnerable = vuln
	return r


func _o(id: StringName, dname: String, reg: StringName, pos: Vector2, role: String, integ: int, eff: StringName, desc: String, clue: String, traits: Array = []) -> OrganDefinition:
	var o := OrganDefinition.new()
	o.id = id
	o.display_name = dname
	o.region_id = reg
	o.diagram_pos = pos
	o.functional_role = role
	o.base_integrity = integ
	o.impairment_effect_id = eff
	o.inspection_description = desc
	o.clue_text = clue
	for tr in traits:
		o.known_traits.append(String(tr))
	return o


func _enrich_anatomies() -> void:
	# 1. Humanoid Player (complete hierarchy from Section 5.3)
	var hum := AnatomyDefinition.new()
	hum.id = &"anatomy_humanoid"
	hum.display_name = "Human Physiology"
	hum.tissue_type = &"organic"
	hum.formation_label = "Bipedal Humanoid Frame"
	hum.formation_summary = "Central torso & pelvis linking cranial core, articulated arms, and bipedal legs."
	hum.footprint_cells = [Vector2i(0, 0)]
	hum.diagram_size = Vector2(500, 440)
	hum.capabilities = [&"grip", &"locomotion", &"vision", &"breathing", &"posture"]
	hum.body_regions = [
		# Major hit regions
		_r(&"head", "Head", &"", false, &"region", "Cognition, sight & breathing entry", Vector2(190, 8), Vector2(120, 48), 36, 0.7, 0.7, 1.8, [&"vision", &"breathing"], &"sensory_impaired"),
		_r(&"skull", "Skull / Outer Head", &"head", true, &"segment", "Cranial impact barrier", Vector2(142, 62), Vector2(102, 26), 36, 0.0, 0.0, 0.0, [&"vision"], &"sensory_impaired"),
		_r(&"face", "Face / Sensory", &"head", true, &"interface", "Optic & respiratory entry", Vector2(256, 62), Vector2(102, 26), 36, 0.0, 0.0, 0.0, [&"vision", &"breathing"], &"sensory_impaired"),

		_r(&"torso", "Torso", &"", false, &"region", "Core vitality, posture & breathing", Vector2(182, 102), Vector2(136, 48), 55, 2.2, 1.5, 1.4, [&"breathing", &"posture"], &"respiratory_impaired"),
		_r(&"chest", "Chest", &"torso", true, &"segment", "Protects heart & lungs", Vector2(142, 156), Vector2(68, 26), 55, 0.0, 0.0, 0.0, [&"breathing"], &"respiratory_impaired"),
		_r(&"abdomen", "Abdomen", &"torso", true, &"segment", "Core stability & viscera", Vector2(216, 156), Vector2(68, 26), 55, 0.0, 0.0, 0.0, [&"posture"], &"respiratory_impaired"),
		_r(&"back", "Back / Spine", &"torso", true, &"segment", "Central structural support", Vector2(290, 156), Vector2(74, 26), 55, 0.0, 0.0, 0.0, [&"posture"], &"respiratory_impaired"),
		_r(&"pelvis", "Pelvis / Core", &"torso", true, &"segment", "Lower trunk structural link", Vector2(192, 194), Vector2(116, 30), 55, 0.0, 0.0, 0.0, [&"posture", &"locomotion"], &"leg_impaired"),
		_r(&"skin_barrier", "Skin / Outer Tissue", &"", false, &"interface", "Surface contact & spore barrier", Vector2(382, 102), Vector2(108, 34), 35, 0.6, 0.6, 0.5, [&"contact_barrier"], &""),

		# Left Arm + Sub-regions
		_r(&"left_arm", "Left Arm", &"", false, &"limb", "Offhand guard & balance", Vector2(16, 102), Vector2(104, 30), 38, 1.0, 1.4, 1.0, [&"grip"], &"arm_impaired"),
		_r(&"left_shoulder", "L. Shoulder", &"left_arm", true, &"segment", "Torso-arm joint", Vector2(16, 136), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"left_upper_arm", "L. Upper Arm", &"left_arm", true, &"segment", "Arm leverage", Vector2(16, 161), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"left_elbow", "L. Elbow", &"left_arm", true, &"segment", "Articulation hinge", Vector2(16, 186), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"left_forearm", "L. Forearm", &"left_arm", true, &"segment", "Shield / parry bracing", Vector2(16, 211), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"left_wrist", "L. Wrist", &"left_arm", true, &"segment", "Offhand rotation", Vector2(16, 236), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"left_hand", "L. Hand", &"left_arm", true, &"appendage", "Shield & item grip", Vector2(16, 261), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"left_fingers", "L. Fingers", &"left_arm", true, &"appendage", "Fine grip control", Vector2(16, 286), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),

		# Right Arm + Sub-regions
		_r(&"right_arm", "Right Arm", &"", false, &"limb", "Primary weapon handling", Vector2(380, 144), Vector2(104, 30), 38, 1.2, 1.4, 1.0, [&"grip"], &"arm_impaired"),
		_r(&"right_shoulder", "R. Shoulder", &"right_arm", true, &"segment", "Strike power transfer", Vector2(380, 178), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"right_upper_arm", "R. Upper Arm", &"right_arm", true, &"segment", "Swing force", Vector2(380, 203), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"right_elbow", "R. Elbow", &"right_arm", true, &"segment", "Articulation hinge", Vector2(380, 228), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"right_forearm", "R. Forearm", &"right_arm", true, &"segment", "Weapon handling", Vector2(380, 253), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"right_wrist", "R. Wrist", &"right_arm", true, &"segment", "Blade alignment", Vector2(380, 278), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"right_hand", "R. Hand", &"right_arm", true, &"appendage", "Weapon grip", Vector2(380, 303), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),
		_r(&"right_fingers", "R. Fingers", &"right_arm", true, &"appendage", "Fine grip control", Vector2(380, 328), Vector2(104, 22), 38, 0.0, 0.0, 0.0, [&"grip"], &"arm_impaired"),

		# Left Leg + Sub-regions
		_r(&"left_leg", "Left Leg", &"", false, &"limb", "Stride & dash thrust", Vector2(138, 240), Vector2(104, 28), 40, 0.8, 1.2, 0.4, [&"locomotion"], &"leg_impaired"),
		_r(&"left_hip", "L. Hip", &"left_leg", true, &"segment", "Pelvis-leg socket", Vector2(138, 272), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"left_thigh", "L. Thigh", &"left_leg", true, &"segment", "Drive musculature", Vector2(138, 297), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"left_knee", "L. Knee", &"left_leg", true, &"segment", "Stride articulation", Vector2(138, 322), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"left_lower_leg", "L. Lower Leg", &"left_leg", true, &"segment", "Load bearing", Vector2(138, 347), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"left_ankle", "L. Ankle", &"left_leg", true, &"segment", "Pivot stability", Vector2(138, 372), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"left_foot", "L. Foot", &"left_leg", true, &"appendage", "Ground traction", Vector2(138, 397), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),

		# Right Leg + Sub-regions
		_r(&"right_leg", "Right Leg", &"", false, &"limb", "Stride & dash thrust", Vector2(258, 240), Vector2(104, 28), 40, 0.8, 1.2, 0.4, [&"locomotion"], &"leg_impaired"),
		_r(&"right_hip", "R. Hip", &"right_leg", true, &"segment", "Pelvis-leg socket", Vector2(258, 272), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"right_thigh", "R. Thigh", &"right_leg", true, &"segment", "Drive musculature", Vector2(258, 297), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"right_knee", "R. Knee", &"right_leg", true, &"segment", "Stride articulation", Vector2(258, 322), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"right_lower_leg", "R. Lower Leg", &"right_leg", true, &"segment", "Load bearing", Vector2(258, 347), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"right_ankle", "R. Ankle", &"right_leg", true, &"segment", "Pivot stability", Vector2(258, 372), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
		_r(&"right_foot", "R. Foot", &"right_leg", true, &"appendage", "Ground traction", Vector2(258, 397), Vector2(104, 22), 40, 0.0, 0.0, 0.0, [&"locomotion"], &"leg_impaired"),
	]
	hum.organ_definitions = [
		_o(&"neural_core", "Neural Core", &"head", Vector2(14, 16), "Reaction & action timing", 32, &"neural_impairment", "Coordinates reaction timing, perception, and stagger recovery.", "Head trauma disrupts action timing.", ["Controls action delay multiplier"]),
		_o(&"sensory_system", "Sensory System", &"head", Vector2(14, 54), "Sight & intent detection", 30, &"sensory_impairment", "Maintains sight range and detailed enemy intent cues.", "Visual strain shortens sight and intent reads.", ["Supports enemy intent reading"]),
		_o(&"respiratory_system", "Respiratory System", &"torso", Vector2(204, 108), "Supports stamina recovery", 38, &"respiratory_impairment", "Sustains stamina recovery and filters airborne irritants.", "Airborne irritation slows stamina recovery.", ["Spore-sensitive lining"]),
		_o(&"circulatory_core", "Circulatory Core", &"torso", Vector2(204, 148), "Supports vitality & healing", 42, &"circulatory_impairment", "Supports overall vitality and physical resilience.", "Torso strain reduces vitality recovery.", ["Distributes metabolic stamina"]),
		_o(&"digestive_system", "Digestive System", &"torso", Vector2(204, 188), "Baseline metabolic support", 30, &"inert", "Long-term metabolic support (minimal combat impact).", "Baseline metabolic state.", ["Low immediate combat priority"]),
	]
	_save(hum, "res://data/anatomies/anatomy_humanoid.tres")

	# 2. Spore Crawler (Low wide multi-limbed body)
	var crw := AnatomyDefinition.new()
	crw.id = &"anatomy_spore_crawler"
	crw.display_name = "Mycelium Scavenger Anatomy"
	crw.tissue_type = &"organic"
	crw.formation_label = "Low Multi-Limbed Quadruped"
	crw.formation_summary = "Wide armoured carapace over central mycelium core, front sensory cluster, and splayed limbs."
	crw.footprint_cells = [Vector2i(0, 0)]
	crw.diagram_size = Vector2(460, 340)
	crw.capabilities = [&"locomotion", &"sensory_cluster", &"spore_sac"]
	crw.body_regions = [
		_r(&"sensory_cluster", "Sensory Cluster", &"", false, &"interface", "Target detection & light tracking", Vector2(165, 16), Vector2(130, 42), 16, 0.9, 1.3, 1.0, [&"sensory_cluster"], &"sensory_impaired", [0, 0, 0], [&"vulnerable"], true),
		_r(&"carapace", "Dorsal Carapace", &"", false, &"segment", "Front cut plating", Vector2(150, 82), Vector2(160, 52), 24, 1.8, 0.6, 1.6, [&"posture"], &"", [2, 1, 0], [&"chitin"]),
		_r(&"mycelium_core", "Mycelium Core", &"carapace", false, &"region", "Central fungal power reservoir", Vector2(155, 158), Vector2(150, 52), 22, 1.0, 1.2, 0.8, [&"spore_sac"], &"respiratory_impaired"),
		_r(&"forelimbs", "Forelimbs (L/R)", &"carapace", false, &"limb", "Grappling & scuttling", Vector2(18, 92), Vector2(114, 48), 18, 1.2, 1.5, 0.8, [&"grip"], &"arm_impaired"),
		_r(&"hind_legs", "Hind Legs (L/R)", &"mycelium_core", false, &"limb", "Low-slung propulsion", Vector2(328, 158), Vector2(114, 48), 18, 0.6, 1.6, 0.4, [&"locomotion"], &"leg_impaired"),
	]
	crw.organ_definitions = [
		_o(&"crawler_sensor", "Sensory Node", &"sensory_cluster", Vector2(180, 22), "Fungal optical tracking", 16, &"sensory_impairment", "Light-sensitive fungal cluster guiding target detection.", "The exposed sensory cluster is vulnerable.", ["Soft unarmoured tissue"]),
		_o(&"crawler_spore_sac", "Mycelium Spore Matrix", &"mycelium_core", Vector2(170, 232), "Spore & tissue reservoir", 20, &"respiratory_impairment", "Dense fungal reservoir inside lower thorax.", "Intact tissue yields clean fungal samples.", ["Yields clean Fungal Tissue if preserved"]),
	]
	_save(crw, "res://data/anatomies/anatomy_spore_crawler.tres")

	# 3. Spore Stalker (Narrow elongated body)
	var stk := AnatomyDefinition.new()
	stk.id = &"anatomy_spore_stalker"
	stk.display_name = "Stalker Mycelial Frame"
	stk.tissue_type = &"organic"
	stk.formation_label = "Elongated High-Tempo Predator"
	stk.formation_summary = "Narrow elongated body: front crest cluster, lean sinew thorax, and spring-loaded hind limbs."
	stk.footprint_cells = [Vector2i(0, 0)]
	stk.diagram_size = Vector2(460, 340)
	stk.capabilities = [&"locomotion", &"vision", &"posture"]
	stk.body_regions = [
		_r(&"head", "Stalker Crest", &"", false, &"region", "Predatory tracking & balance", Vector2(165, 18), Vector2(130, 44), 18, 0.9, 1.0, 1.3, [&"vision"], &"sensory_impaired", [0, 0, 0], [&"vulnerable"], true),
		_r(&"torso", "Sinew Thorax", &"", false, &"segment", "Elongated high-flex trunk", Vector2(160, 96), Vector2(140, 58), 20, 1.8, 1.4, 1.2, [&"posture"], &"", [0, 0, 0]),
		_r(&"hind_limbs", "Rear Hind Limbs", &"torso", false, &"limb", "Rapid lunge & flanking speed", Vector2(150, 188), Vector2(160, 52), 18, 0.7, 1.8, 0.5, [&"locomotion"], &"leg_impaired"),
	]
	stk.organ_definitions = [
		_o(&"stalker_neural_node", "Predator Neural Node", &"head", Vector2(320, 24), "Reflexive tempo pacing", 16, &"neural_impairment", "Accelerates action cadence and flanking decision loops.", "Head trauma slows Stalker bursts.", ["Drives high action cadence"]),
		_o(&"stalker_gas_sac", "Reflexive Gas Bladder", &"torso", Vector2(320, 108), "Burst sprint pressurization", 16, &"respiratory_impairment", "Pressurizes lean muscle fibres for rapid dashes.", "Rupturing thorax blunts mobility.", ["Low armour, high tempo"]),
	]
	_save(stk, "res://data/anatomies/anatomy_spore_stalker.tres")

	# 4. Spore Lobber (Bulky central body with prominent dorsal/side sac)
	var lob := AnatomyDefinition.new()
	lob.id = &"anatomy_spore_lobber"
	lob.display_name = "Lobber Sac Anatomy"
	lob.tissue_type = &"organic"
	lob.formation_label = "Bulky Sac-Bearing Artillery"
	lob.formation_summary = "Bloated central thorax carrying an oversized dorsal/side spore sac on stubby stalks."
	lob.footprint_cells = [Vector2i(0, 0)]
	lob.diagram_size = Vector2(460, 340)
	lob.capabilities = [&"spore_sac", &"locomotion", &"posture"]
	lob.body_regions = [
		_r(&"spore_sac", "Dorsal Spore Sac", &"", false, &"appendage", "Pressurized ranged spore artillery", Vector2(280, 62), Vector2(150, 74), 20, 1.8, 1.6, 1.3, [&"spore_sac"], &"respiratory_impaired", [0, 0, 0], [&"vulnerable"], true),
		_r(&"carapace", "Bloat Thorax", &"", false, &"region", "Central mass & sensory front", Vector2(96, 86), Vector2(152, 62), 22, 1.3, 1.0, 1.2, [&"posture"], &"", [1, 0, 0]),
		_r(&"legs", "Stubby Stalks", &"carapace", false, &"limb", "Slow weight-bearing locomotion", Vector2(106, 186), Vector2(132, 46), 16, 0.6, 1.2, 0.4, [&"locomotion"], &"leg_impaired"),
	]
	lob.organ_definitions = [
		_o(&"lobber_sac_organ", "Pressurized Spore Gland", &"spore_sac", Vector2(284, 158), "Generates toxic spore volleys", 18, &"respiratory_impairment", "Produces and launches aerosolized spore clusters.", "Interrupting during wind-up disrupts volleys.", ["Exposed dorsal target"]),
		_o(&"lobber_sensory", "Basal Sensory Cluster", &"carapace", Vector2(22, 92), "Slow perimeter targeting", 14, &"sensory_impairment", "Guides lob arcs across medium range.", "Limited close-quarters awareness.", ["Short sight baseline"]),
	]
	_save(lob, "res://data/anatomies/anatomy_spore_lobber.tres")

	# 5. Security Drone (Compact chassis with articulated arms & optics)
	var drn := AnatomyDefinition.new()
	drn.id = &"anatomy_security_drone"
	drn.display_name = "Autonomous Patrol Chassis"
	drn.tissue_type = &"mechanical"
	drn.formation_label = "Compact Hover Patrol Chassis"
	drn.formation_summary = "Armoured central chassis housing optical ring, side processor bay, weapon mount, and thruster stabilizers."
	drn.footprint_cells = [Vector2i(0, 0)]
	drn.diagram_size = Vector2(460, 340)
	drn.capabilities = [&"optic_array", &"propulsion", &"ranged_mount"]
	drn.body_regions = [
		_r(&"optic_array", "Optic Array", &"", false, &"interface", "Target acquisition & rangefinder", Vector2(168, 18), Vector2(124, 42), 18, 1.1, 1.0, 1.1, [&"vision"], &"sensory_impaired", [1, 0, 0], [&"exposed_lens"], true),
		_r(&"chassis_shell", "Chassis Shell", &"", false, &"segment", "Armoured pulse mount & housing", Vector2(158, 92), Vector2(144, 58), 28, 2.0, 1.2, 1.6, [&"posture"], &"", [3, 2, 0], [&"metal"]),
		_r(&"processor_bay", "Processor Bay", &"chassis_shell", false, &"interface", "Pathfinding & tactical logic", Vector2(18, 98), Vector2(118, 46), 20, 0.7, 1.4, 0.7, [&"neural"], &"neural_impairment", [1, 1, 0]),
		_r(&"stabilizers", "Drive Stabilizers", &"chassis_shell", false, &"appendage", "Hover propulsion & kiting", Vector2(324, 98), Vector2(118, 46), 20, 0.7, 1.6, 0.5, [&"locomotion"], &"leg_impaired", [1, 1, 0]),
	]
	drn.organ_definitions = [
		_o(&"drone_optics", "Optical Sensor Ring", &"optic_array", Vector2(316, 20), "Tracks targets down corridors", 16, &"sensory_impairment", "Tracks targets across patrol corridors.", "Damaging the optic ring shrinks patrol range.", ["Cut/Blunt vulnerable lens"]),
		_o(&"drone_processor", "Pathfinding Processor", &"processor_bay", Vector2(18, 174), "Tactical logic & hazard avoidance", 18, &"neural_impairment", "Tactical logic module; flank or blunt impact shakes mounting.", "Targeting array relies on side-mounted processor bay.", ["Valuable salvage if intact"]),
		_o(&"drone_power_cell", "Power Cell Core", &"chassis_shell", Vector2(168, 186), "Pulse weapon & drive power", 20, &"circulatory_impairment", "Supplies energy to ranged pulse emitter and thrusters.", "Heavy blunt hits destabilize output.", ["Conductive capacitor core"]),
	]
	_save(drn, "res://data/anatomies/anatomy_security_drone.tres")

	# 6. Security Sentry (Fixed turret chassis)
	var sen := AnatomyDefinition.new()
	sen.id = &"anatomy_security_sentry"
	sen.display_name = "Fixed Turret Assembly"
	sen.tissue_type = &"mechanical"
	sen.formation_label = "Anchored Corridor Turret"
	sen.formation_summary = "Immovable pedestal supporting a rotating sensor turret, firing barrel, and internal capacitor."
	sen.footprint_cells = [Vector2i(0, 0)]
	sen.diagram_size = Vector2(460, 340)
	sen.capabilities = [&"vision", &"posture", &"ranged_mount"]
	sen.body_regions = [
		_r(&"turret_head", "Sensor & Barrel Turret", &"", false, &"interface", "Lane lock & beam actuator", Vector2(150, 32), Vector2(160, 56), 24, 1.4, 1.4, 1.5, [&"vision"], &"sensory_impaired", [2, 1, 0], [&"exposed_lens"], true),
		_r(&"pedestal", "Anchored Pedestal", &"", false, &"segment", "Heavy floor mount & power cell", Vector2(140, 128), Vector2(180, 68), 42, 1.8, 1.5, 1.0, [&"posture"], &"", [3, 2, 1], [&"metal"]),
	]
	sen.organ_definitions = [
		_o(&"sentry_processor", "Targeting Processor", &"turret_head", Vector2(332, 36), "Corridor lane lock", 18, &"neural_impairment", "Controls laser lock-on and firing cadence.", "Interrupts break lane lock.", ["Precision weak spot"]),
		_o(&"sentry_power_core", "Turret Power Cell", &"pedestal", Vector2(332, 140), "Beam discharge capacitor", 26, &"circulatory_impairment", "Stores high-voltage charge for corridor sweeps.", "Armoured pedestal shields core.", ["Immovable mount"]),
	]
	_save(sen, "res://data/anatomies/anatomy_security_sentry.tres")

	# 7. Grafted Sentinel (Hybrid organic + mechanical)
	var grf := AnatomyDefinition.new()
	grf.id = &"anatomy_grafted_sentinel"
	grf.display_name = "Grafted Sentinel Anatomy"
	grf.tissue_type = &"hybrid"
	grf.formation_label = "Hybrid Bio-Mechanical Frame"
	grf.formation_summary = "Organic circulatory/spore core encased in grafted alloy plating with optical node and rig limbs."
	grf.footprint_cells = [Vector2i(0, 0)]
	grf.diagram_size = Vector2(460, 340)
	grf.capabilities = [&"vision", &"posture", &"locomotion"]
	grf.body_regions = [
		_r(&"sensor_eye", "Grafted Optic Node", &"", false, &"interface", "Hybrid target tracking", Vector2(165, 18), Vector2(130, 44), 22, 0.8, 1.1, 1.2, [&"vision"], &"sensory_impaired", [1, 0, 0], [], true),
		_r(&"outer_graft", "Reinforced Outer Graft", &"", false, &"segment", "Fused carapace & alloy plates", Vector2(148, 92), Vector2(164, 58), 34, 2.0, 1.0, 1.6, [&"posture"], &"", [3, 2, 0], [&"hybrid"]),
		_r(&"limb_rig", "Grafted Limbs", &"outer_graft", false, &"limb", "Heavy stride & spore burst brace", Vector2(156, 188), Vector2(148, 50), 28, 0.9, 1.7, 0.6, [&"locomotion"], &"leg_impaired", [1, 1, 0]),
	]
	grf.organ_definitions = [
		_o(&"sentinel_neural_core", "Command Neural Core", &"sensor_eye", Vector2(326, 22), "Coordinates hybrid reflexes", 20, &"neural_impairment", "Fused neural relay bridging fungal nerves and circuitry.", "Targeting optic node disrupts coordination.", ["Hybrid neural link"]),
		_o(&"sentinel_circulatory", "Bio-Circulatory Graft", &"outer_graft", Vector2(326, 102), "Sustains spore burst & vigour", 26, &"circulatory_impairment", "Pumps nutrient-mycelium fluid through grafted seals.", "Flank strikes bypass frontal graft.", ["Contains Hybrid Graft sample"]),
	]
	_save(grf, "res://data/anatomies/anatomy_grafted_sentinel.tres")

	# 8. Containment Brute (Heavy broad frame)
	var brt := AnatomyDefinition.new()
	brt.id = &"anatomy_containment_brute"
	brt.display_name = "Hybrid Hulk Frame"
	brt.tissue_type = &"hybrid"
	brt.formation_label = "Heavy Broad Hulk Frame"
	brt.formation_summary = "Broad plated shoulder shield protecting a hybrid reactor core, crushing forelimbs, and heavy pillar legs."
	brt.footprint_cells = [Vector2i(0, 0)]
	brt.diagram_size = Vector2(460, 360)
	brt.capabilities = [&"charge", &"heavy_grip", &"locomotion"]
	brt.body_regions = [
		_r(&"head", "Armored Helm", &"", false, &"region", "Forward charge sighting", Vector2(170, 14), Vector2(120, 42), 34, 0.7, 0.8, 1.3, [&"vision"], &"sensory_impaired", [2, 1, 0]),
		_r(&"plated_shoulder", "Plated Shoulder", &"", false, &"segment", "Heavy frontal cut shield", Vector2(145, 76), Vector2(170, 52), 45, 2.2, 0.8, 1.7, [&"posture"], &"", [4, 2, 1], [&"heavy_plate"]),
		_r(&"structural_core", "Hybrid Core", &"plated_shoulder", false, &"region", "Charge propulsion reactor", Vector2(155, 152), Vector2(150, 50), 48, 0.8, 1.4, 0.8, [&"breathing"], &"respiratory_impairment", [1, 0, 0], [&"vulnerable"], true),
		_r(&"crushing_arms", "Crushing Forelimbs", &"plated_shoulder", false, &"limb", "Heavy slam & impact", Vector2(16, 86), Vector2(114, 52), 40, 1.2, 1.5, 1.0, [&"grip"], &"arm_impaired", [2, 1, 0]),
		_r(&"heavy_legs", "Heavy Pillars", &"structural_core", false, &"limb", "Charge momentum & stability", Vector2(155, 228), Vector2(150, 48), 42, 0.7, 1.8, 0.4, [&"locomotion"], &"leg_impaired", [1, 1, 0]),
	]
	brt.organ_definitions = [
		_o(&"brute_core", "Reinforced Bio-Reactor", &"structural_core", Vector2(328, 158), "Powers heavy charges", 44, &"circulatory_impairment", "Fused biological-mechanical power core driving heavy charges.", "Flanking or blunt impact bypasses the plated shoulder.", ["High blunt sensitivity"]),
	]
	_save(brt, "res://data/anatomies/anatomy_containment_brute.tres")

	# 9. Rooted Custodian (Large anchored branching boss)
	var bos := AnatomyDefinition.new()
	bos.id = &"anatomy_rooted_custodian"
	bos.display_name = "Custodian Arboreal Chassis"
	bos.tissue_type = &"hybrid"
	bos.formation_label = "Anchored Branching Boss Core"
	bos.formation_summary = "Massive rooted chassis anchored into the floor with branching canopy sensors, bark shell, and conductive conduits."
	bos.footprint_cells = [Vector2i(0, 0)]
	bos.diagram_size = Vector2(460, 360)
	bos.capabilities = [&"vision", &"posture", &"locomotion"]
	bos.body_regions = [
		_r(&"canopy_crown", "Rooted Canopy Crown", &"", false, &"appendage", "Spore discharge & sensor array", Vector2(140, 18), Vector2(180, 52), 55, 1.2, 1.1, 1.8, [&"vision"], &"sensory_impaired", [2, 1, 0]),
		_r(&"bark_shell", "Sclerotic Bark Shell", &"", false, &"segment", "Armoured core & sweep actuators", Vector2(130, 102), Vector2(200, 62), 75, 2.2, 1.2, 1.3, [&"posture"], &"", [3, 2, 1]),
		_r(&"root_tendrils", "Rooted Tendrils", &"bark_shell", false, &"limb", "Floor anchors & electrical conduits", Vector2(120, 198), Vector2(220, 56), 58, 0.9, 1.7, 0.6, [&"locomotion"], &"leg_impaired", [1, 1, 0], [&"vulnerable"], true),
	]
	bos.organ_definitions = [
		_o(&"custodian_core", "Archive Central Core", &"bark_shell", Vector2(348, 106), "Houses Archive Tablet & conduits", 65, &"neural_impairment", "Fused root-reactor controlling electrical sweeps and spore discharges.", "Heavy blunt and flank strikes crack the bark shell.", ["Houses Archive Tablet"]),
		_o(&"custodian_conduits", "Organic Conduit Bundle", &"root_tendrils", Vector2(348, 202), "Draws annex grid power", 45, &"circulatory_impairment", "Channels floor current into electrical sweep lanes.", "Rooted immovable structure.", ["Conductive hybrid roots"]),
	]
	_save(bos, "res://data/anatomies/anatomy_rooted_custodian.tres")


func footprint_cells_helper(ad: AnatomyDefinition, cells: Array[Vector2i]) -> void:
	ad.footprint_cells = cells


func _tune_enemy_speeds() -> void:
	var speeds := {
		"spore_stalker": {"delay": 70, "spd": 8},
		"security_drone": {"delay": 86, "spd": 6},
		"spore_crawler": {"delay": 100, "spd": 5},
		"grafted_sentinel": {"delay": 105, "spd": 5},
		"rooted_custodian": {"delay": 110, "spd": 5},
		"security_sentry": {"delay": 120, "spd": 4},
		"spore_lobber": {"delay": 125, "spd": 4},
		"containment_brute": {"delay": 140, "spd": 3},
	}
	for aid in speeds.keys():
		var path := "res://data/actors/%s.tres" % aid
		var ac := load(path) as ActorData
		if ac == null:
			continue
		ac.base_action_delay = int(speeds[aid]["delay"])
		ac.base_speed = int(speeds[aid]["spd"])
		_save(ac, path)
