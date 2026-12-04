extends SceneTree

func _init() -> void:
	for dir_p in [
		"res://data/config",
		"res://data/weapon_arts",
		"res://data/protection",
		"res://data/anatomies",
		"res://data/variations",
		"res://data/variation_profiles",
	]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_p))

	_gen_attributes()
	_gen_weapon_arts()
	_gen_weapons()
	_gen_protection()
	_gen_anatomies()
	_gen_variations()
	_gen_actors()
	_gen_projects_and_recipes()
	print("V0.8 CONTENT GENERATION COMPLETE!")
	quit(0)


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Failed saving %s (err=%d)" % [path, err])


func _gen_attributes() -> void:
	var ac := AttributeCurveData.new()
	ac.id = &"default_attributes"
	_save(ac, "res://data/config/default_attributes.tres")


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
	a.animation_id = StringName(opts.get("anim", &"slash"))
	a.sound_id = StringName(opts.get("sfx", &"melee"))
	return a


func _gen_weapon_arts() -> void:
	var arts: Array[WeaponArtData] = [
		# SWORD
		_make_art(&"sword_quick_cut", "Quick Cut", "Fast, dependable cut against an adjacent enemy.", &"sword", 6, 85, 1, 1, &"single", &"cut", 0, 1.0, 12, {"basic": true, "starter": true, "tags": [&"fast", &"edge"]}),
		_make_art(&"sword_lunge", "Lunge", "Advance 1 cell and thrust up to 2 tiles away.", &"sword", 11, 120, 1, 2, &"single", &"pierce", 2, 1.1, 16, {"starter": true, "move": &"advance_to_target", "tags": [&"advance", &"gap_closer"]}),
		_make_art(&"sword_draw_cut", "Draw Cut", "Strike an adjacent foe while stepping back 1 cell if clear.", &"sword", 10, 100, 1, 1, &"single", &"cut", 0, 1.0, 12, {"starter": true, "move": &"retreat_step", "tags": [&"retreat", &"reposition"]}),
		_make_art(&"sword_feint", "Feint", "Light probing cut that creates an Exposed Opening (2t).", &"sword", 7, 75, 1, 1, &"single", &"pierce", -4, 0.7, 10, {"starter": false, "unlock_order": 1, "unlock_uses": 3, "opening": 2, "tags": [&"fast", &"opening"]}),
		_make_art(&"sword_riposte", "Riposte", "Punish an enemy mid-telegraph for bonus damage and interrupt.", &"sword", 10, 85, 1, 1, &"single", &"pierce", 6, 1.35, 22, {"starter": false, "unlock_order": 2, "unlock_uses": 6, "req_tele": true, "interrupt": 25, "tags": [&"counter", &"interrupt"]}),
		_make_art(&"sword_passing_cut", "Passing Cut", "Cut an adjacent foe and slip to the opposite cell if unobstructed.", &"sword", 12, 120, 1, 1, &"single", &"cut", 2, 1.05, 14, {"starter": false, "unlock_order": 3, "unlock_uses": 9, "move": &"pass_through", "tags": [&"reposition", &"flank"]}),

		# AXE
		_make_art(&"axe_chop", "Chop", "Heavy edge strike against an adjacent target.", &"axe", 8, 105, 1, 1, &"single", &"cut", 0, 1.0, 18, {"basic": true, "starter": true, "tags": [&"edge", &"heavy"]}),
		_make_art(&"axe_wide_swing", "Wide Swing", "Sweep across target and orthogonal side cells around you.", &"axe", 16, 135, 1, 1, &"arc", &"cut", 2, 1.0, 20, {"starter": true, "target_limit": 3, "sec_mult": 0.75, "tags": [&"multi_target", &"sweep"]}),
		_make_art(&"axe_hook", "Hook", "Pulls a lighter foe inward and disrupts its balance.", &"axe", 15, 125, 1, 2, &"single", &"blunt", -2, 0.85, 22, {"starter": true, "pull": 1, "interrupt": 20, "tags": [&"pull", &"interrupt"]}),
		_make_art(&"axe_cleaving_step", "Cleaving Step", "Step toward an opponent and cleave adjacent foes.", &"axe", 17, 150, 1, 2, &"arc", &"cut", 3, 1.1, 22, {"starter": false, "unlock_order": 1, "unlock_uses": 3, "move": &"advance_to_target", "target_limit": 3, "tags": [&"advance", &"multi_target"]}),
		_make_art(&"axe_falling_axe", "Falling Axe", "High-commitment overhead cut; crushes posture and upper regions.", &"axe", 22, 165, 1, 1, &"single", &"cut", 8, 1.5, 34, {"starter": false, "unlock_order": 2, "unlock_uses": 6, "interrupt": 28, "tags": [&"overhead", &"heavy"]}),
		_make_art(&"axe_hurl", "Hurl Axe", "Throw the axe down a straight lane (max range 4). Must retrieve axe afterward.", &"axe", 21, 155, 1, 4, &"line", &"cut", 5, 1.25, 24, {"starter": false, "unlock_order": 3, "unlock_uses": 9, "disarm": true, "interrupt": 18, "tags": [&"ranged_throw", &"disarm"]}),

		# SPEAR
		_make_art(&"spear_thrust", "Thrust", "Standard spear jab (stronger at 2-cell reach than crowded).", &"spear", 7, 95, 1, 2, &"line", &"pierce", 0, 1.0, 14, {"basic": true, "starter": true, "crowded_mult": 0.65, "tags": [&"reach", &"point"]}),
		_make_art(&"spear_long_thrust", "Long Thrust", "Extended straight-lane thrust up to 3 cells; stopped by blockers.", &"spear", 11, 105, 1, 3, &"line", &"pierce", 2, 1.15, 16, {"starter": true, "crowded_mult": 0.6, "ap": 2, "tags": [&"reach", &"lane"]}),
		_make_art(&"spear_retreating_thrust", "Retreating Thrust", "Pierce adjacent foe and step back 1 clear tile.", &"spear", 11, 100, 1, 1, &"single", &"pierce", 0, 0.95, 14, {"starter": true, "move": &"retreat_step", "tags": [&"retreat", &"spacing"]}),
		_make_art(&"spear_advancing_thrust", "Advancing Thrust", "Step forward and drive the spear point home up to range 2.", &"spear", 12, 120, 1, 2, &"line", &"pierce", 3, 1.2, 18, {"starter": false, "unlock_order": 1, "unlock_uses": 3, "move": &"advance_to_target", "tags": [&"advance", &"reach"]}),
		_make_art(&"spear_brace", "Lance Brace", "Prepare forward lane overwatch (2t): interrupts enemies stepping in.", &"spear", 12, 115, 1, 2, &"self_lane", &"pierce", 4, 1.15, 25, {"starter": false, "unlock_order": 2, "unlock_uses": 6, "move": &"lance_brace", "brace": 2, "interrupt": 30, "tags": [&"overwatch", &"lane"]}),

		# HAMMER
		_make_art(&"hammer_smash", "Heavy Smash", "Slow blunt blow that dents armour and shakes posture.", &"hammer", 9, 115, 1, 1, &"single", &"blunt", 0, 1.0, 26, {"basic": true, "starter": true, "tags": [&"blunt", &"posture"]}),
		_make_art(&"hammer_stunning_blow", "Stunning Blow", "High-impact strike that interrupts telegraphs and staggers.", &"hammer", 17, 150, 1, 1, &"single", &"blunt", 3, 1.2, 36, {"starter": true, "interrupt": 35, "stagger": 1, "tags": [&"interrupt", &"stagger"]}),
		_make_art(&"hammer_knockback", "Knockback", "Hurls lighter targets 1-2 tiles backward into space or obstacles.", &"hammer", 13, 115, 1, 1, &"single", &"blunt", 1, 1.0, 24, {"starter": true, "kb": 2, "tags": [&"push", &"displacement"]}),
		_make_art(&"hammer_bonebreaker", "Bonebreaker", "Focused structural blow targeting a selected region for heavy local damage.", &"hammer", 18, 160, 1, 1, &"single", &"blunt", 6, 1.35, 34, {"starter": false, "unlock_order": 1, "unlock_uses": 3, "precision": true, "tags": [&"precision", &"region_damage"]}),
		_make_art(&"hammer_crushing_leap", "Crushing Leap", "Leap onto a free tile adjacent to target (2-3 tiles) and slam the ground.", &"hammer", 22, 185, 2, 3, &"single", &"blunt", 7, 1.35, 38, {"starter": false, "unlock_order": 2, "unlock_uses": 6, "move": &"crushing_leap", "kb": 1, "tags": [&"gap_closer", &"heavy"]}),

		# SHORT BLADE
		_make_art(&"dagger_quick_cut", "Quick Cut", "Very fast knife slash with tiny stamina and time cost.", &"short_blade", 4, 70, 1, 1, &"single", &"cut", 0, 1.0, 8, {"basic": true, "starter": true, "tags": [&"fast", &"low_cost"]}),
		_make_art(&"dagger_slip_inside", "Slip Inside", "Quickly step to an open side/flank tile next to an opponent.", &"short_blade", 6, 75, 1, 2, &"single", &"pierce", -2, 0.75, 8, {"starter": true, "move": &"side_step", "opening": 1, "tags": [&"flank", &"fast"]}),
		_make_art(&"dagger_backstep_cut", "Backstep Cut", "Slice an adjacent enemy and immediately retreat 1 cell.", &"short_blade", 8, 80, 1, 1, &"single", &"cut", 0, 0.95, 10, {"starter": true, "move": &"retreat_step", "tags": [&"retreat", &"fast"]}),
		_make_art(&"dagger_gap_strike", "Gap Strike", "Targeted thrust exploiting weak points, openings, and unarmoured regions.", &"short_blade", 10, 95, 1, 1, &"single", &"pierce", 2, 1.15, 12, {"starter": false, "unlock_order": 1, "unlock_uses": 3, "precision": true, "ap": 4, "exposed_bonus": 7, "tags": [&"precision", &"ap"]}),
		_make_art(&"dagger_rush_of_cuts", "Rush of Cuts", "Three rapid light slashes in a single committed burst.", &"short_blade", 15, 120, 1, 1, &"single", &"cut", -2, 0.55, 18, {"starter": false, "unlock_order": 2, "unlock_uses": 6, "multi": 3, "tags": [&"multi_hit", &"tempo"]}),

		# TWO-HANDED
		_make_art(&"th_heavy_cleave", "Great Cleave", "Sweeping two-handed cleave with high weight and reach.", &"two_handed", 11, 130, 1, 1, &"single", &"cut", 0, 1.0, 26, {"basic": true, "starter": true, "tags": [&"two_handed", &"heavy"]}),
		_make_art(&"th_weapon_guard", "Weapon Guard", "Active blade redirection (1t) toward chosen direction; creates Opening on block.", &"two_handed", 12, 115, 1, 1, &"self_guard", &"blunt", 0, 0.5, 18, {"starter": true, "move": &"active_guard", "guard": 1, "opening": 2, "tags": [&"active_defence", &"directional"]}),
		_make_art(&"th_hard_parry", "Hard Parry", "Timed counter against a telegraphed frontal enemy attack; interrupts & staggers.", &"two_handed", 16, 120, 1, 1, &"single", &"blunt", 4, 1.25, 36, {"starter": true, "move": &"hard_parry", "req_tele": true, "interrupt": 40, "stagger": 1, "tags": [&"counter", &"interrupt"]}),
		_make_art(&"th_overwhelming_blow", "Overwhelming Blow", "Massive two-handed strike that shatters posture.", &"two_handed", 24, 195, 1, 1, &"single", &"blunt", 12, 1.55, 45, {"starter": false, "unlock_order": 1, "unlock_uses": 4, "kb": 1, "tags": [&"heavy", &"posture"]}),
		_make_art(&"th_driving_blow", "Driving Blow", "Drive forward into the target, pushing them back 1 cell and claiming their tile.", &"two_handed", 18, 155, 1, 1, &"single", &"blunt", 4, 1.2, 30, {"starter": false, "unlock_order": 2, "unlock_uses": 7, "kb": 1, "move": &"advance_to_target", "tags": [&"advance", &"push"]}),

		# SMALL SHIELD
		_make_art(&"shield_deflect", "Deflect", "Directional active parry (1t) with buckler; grants Opening against frontal hits.", &"small_shield", 8, 85, 1, 1, &"self_guard", &"blunt", 0, 0.0, 12, {"starter": true, "move": &"deflect", "guard": 1, "opening": 2, "tags": [&"active_defence", &"fast"]}),
		_make_art(&"shield_tap", "Shield Tap", "Quick rim strike that interrupts light wind-ups.", &"small_shield", 7, 80, 1, 1, &"single", &"blunt", -5, 0.65, 22, {"starter": true, "interrupt": 22, "tags": [&"interrupt", &"fast"]}),
		_make_art(&"shield_check", "Shield Check", "Step into target and shove light foes 1 cell away.", &"small_shield", 11, 100, 1, 1, &"single", &"blunt", -3, 0.75, 24, {"starter": true, "kb": 1, "tags": [&"push", &"spacing"]}),

		# LARGE SHIELD
		_make_art(&"shield_bash", "Shield Bash", "Heavy frontal smash with strong interrupt and stagger.", &"large_shield", 14, 125, 1, 1, &"single", &"blunt", -2, 0.85, 34, {"starter": true, "interrupt": 34, "stagger": 1, "tags": [&"interrupt", &"stagger"]}),
		_make_art(&"shield_advance", "Shield Advance", "Step 1 cell toward target direction while holding active frontal guard.", &"large_shield", 12, 115, 1, 1, &"self_guard", &"blunt", 0, 0.0, 18, {"starter": true, "move": &"active_guard", "guard": 2, "tags": [&"active_defence", &"lane"]}),
		_make_art(&"shield_wall_press", "Wall Press", "Crush enemy 1-2 tiles back toward walls/obstacles for collision impact.", &"large_shield", 18, 150, 1, 1, &"single", &"blunt", 1, 1.0, 36, {"starter": true, "kb": 2, "tags": [&"push", &"wall_slam"]}),

		# UNARMED
		_make_art(&"unarmed_quick_jab", "Quick Jab", "Low-cost rapid punch always usable even at near-zero stamina.", &"unarmed", 3, 75, 1, 1, &"single", &"blunt", 0, 1.0, 10, {"basic": true, "starter": true, "tags": [&"fast", &"fallback"]}),
		_make_art(&"unarmed_palm_strike", "Palm Strike", "Open-palm jolt that can push or interrupt light foes.", &"unarmed", 7, 90, 1, 1, &"single", &"blunt", 1, 1.0, 18, {"starter": true, "kb": 1, "interrupt": 15, "tags": [&"interrupt", &"push"]}),
		_make_art(&"unarmed_clinch", "Clinch", "Close grip that turns/unbalances an adjacent foe (Opening 1t).", &"unarmed", 8, 95, 1, 1, &"single", &"blunt", -2, 0.75, 20, {"starter": true, "move": &"clinch_turn", "opening": 2, "tags": [&"control", &"opening"]}),
		_make_art(&"unarmed_disengage_step", "Disengage Step", "Light shove and immediate retreat 1 cell.", &"unarmed", 6, 80, 1, 1, &"single", &"blunt", -3, 0.65, 12, {"starter": true, "move": &"retreat_step", "tags": [&"retreat", &"fallback"]}),
	]
	for a in arts:
		_save(a, "res://data/weapon_arts/%s.tres" % String(a.id))


func _make_weapon(
	id: StringName, dname: String, desc: String, fam: StringName,
	hands: int, offhand_ok: bool, slot: StringName, mass: StringName,
	req_str: int, reach: int, min_r: int, dmg: int, chan: StringName,
	posture: int, price: int, art_ids: Array[StringName], starter_ids: Array[StringName],
	unlock_cond: StringName = &""
) -> WeaponData:
	var w := WeaponData.new()
	w.id = id
	w.display_name = dname
	w.description = desc
	w.icon_id = String(id)
	w.weapon_kind = &"shield" if slot == &"offhand_shield" else &"melee"
	w.weapon_family = fam
	w.hand_requirement = hands
	w.offhand_compatible = offhand_ok
	w.item_slot = slot
	w.mass_class = mass
	w.handling_requirement = req_str
	w.base_reach = reach
	w.min_reach = min_r
	w.damage = dmg
	w.damage_channel = chan
	w.range = reach
	w.posture_damage = posture
	w.credit_price = price
	w.available_art_ids = art_ids
	w.starter_art_ids = starter_ids
	w.unlock_condition_id = unlock_cond
	return w


func _gen_weapons() -> void:
	var list: Array[WeaponData] = [
		_make_weapon(
			&"arming_sword", "Arming Sword",
			"Adaptable one-handed Annex issue blade. Strong timing, repositioning, and riposte counters.",
			&"sword", 1, true, &"primary", &"medium", 4, 1, 1, 12, &"cut", 14, 0,
			[&"sword_quick_cut", &"sword_lunge", &"sword_draw_cut", &"sword_feint", &"sword_riposte", &"sword_passing_cut"],
			[&"sword_quick_cut", &"sword_lunge", &"sword_draw_cut"]
		),
		_make_weapon(
			&"field_axe", "Field Hatchet-Axe",
			"Heavy cutting tool built for wide arcs, pulling hooks, and brutal overhead chops.",
			&"axe", 1, true, &"primary", &"heavy", 5, 1, 1, 15, &"cut", 20, 24,
			[&"axe_chop", &"axe_wide_swing", &"axe_hook", &"axe_cleaving_step", &"axe_falling_axe", &"axe_hurl"],
			[&"axe_chop", &"axe_wide_swing", &"axe_hook"]
		),
		_make_weapon(
			&"breach_spear", "Breach Spear",
			"Long corridor lance offering 2-3 tile lane reach and anti-approach bracing.",
			&"spear", 1, true, &"primary", &"medium", 4, 3, 2, 13, &"pierce", 16, 28,
			[&"spear_thrust", &"spear_long_thrust", &"spear_retreating_thrust", &"spear_advancing_thrust", &"spear_brace"],
			[&"spear_thrust", &"spear_long_thrust", &"spear_retreating_thrust"]
		),
		_make_weapon(
			&"heavy_maul", "Heavy Breaching Maul",
			"Blunt demolition hammer specializing in stagger, interruption, and targeted structural damage.",
			&"hammer", 1, true, &"primary", &"heavy", 6, 1, 1, 17, &"blunt", 30, 32,
			[&"hammer_smash", &"hammer_stunning_blow", &"hammer_knockback", &"hammer_bonebreaker", &"hammer_crushing_leap"],
			[&"hammer_smash", &"hammer_stunning_blow", &"hammer_knockback"]
		),
		_make_weapon(
			&"utility_dagger", "Specimen Knife",
			"Fast, surgical short blade ideal for slipping inside guards and exploiting weak openings.",
			&"short_blade", 1, true, &"primary", &"light", 3, 1, 1, 9, &"cut", 9, 20,
			[&"dagger_quick_cut", &"dagger_slip_inside", &"dagger_backstep_cut", &"dagger_gap_strike", &"dagger_rush_of_cuts"],
			[&"dagger_quick_cut", &"dagger_slip_inside", &"dagger_backstep_cut"]
		),
		_make_weapon(
			&"greatsword", "Longblade Greatsword",
			"Two-handed heavy sword capable of timed active deflections, parries, and overwhelming force. Occupies both hands.",
			&"two_handed", 2, false, &"primary", &"heavy", 6, 1, 1, 20, &"cut", 28, 45,
			[&"th_heavy_cleave", &"th_weapon_guard", &"th_hard_parry", &"th_overwhelming_blow", &"th_driving_blow"],
			[&"th_heavy_cleave", &"th_weapon_guard", &"th_hard_parry"],
			&"blueprint_greatsword"
		),
		_make_weapon(
			&"buckler_shield", "Compact Buckler",
			"Light offhand buckler for fast directional deflections, interruptions, and short checks.",
			&"small_shield", 1, true, &"offhand_shield", &"light", 4, 1, 1, 6, &"blunt", 20, 22,
			[&"shield_deflect", &"shield_tap", &"shield_check"],
			[&"shield_deflect", &"shield_tap", &"shield_check"]
		),
		_make_weapon(
			&"riot_shield", "Containment Riot Shield",
			"Large directional barrier offering frontal lane protection, heavy bashes, and wall-press shoves.",
			&"large_shield", 1, true, &"offhand_shield", &"heavy", 6, 1, 1, 8, &"blunt", 30, 34,
			[&"shield_bash", &"shield_advance", &"shield_wall_press"],
			[&"shield_bash", &"shield_advance", &"shield_wall_press"]
		),
		_make_weapon(
			&"unarmed", "Unarmed",
			"Direct hand-to-hand strikes, clinches, and quick disengages available whenever disarmed.",
			&"unarmed", 1, true, &"primary", &"light", 1, 1, 1, 7, &"blunt", 12, 0,
			[&"unarmed_quick_jab", &"unarmed_palm_strike", &"unarmed_clinch", &"unarmed_disengage_step"],
			[&"unarmed_quick_jab", &"unarmed_palm_strike", &"unarmed_clinch", &"unarmed_disengage_step"]
		),
	]
	for w in list:
		_save(w, "res://data/weapons/%s.tres" % String(w.id))


func _gen_protection() -> void:
	var specs := [
		{
			"id": &"basic_respirator", "name": "Basic Respirator", "slot": &"head", "price": 18, "salv": 0,
			"desc": "Head mask filtering airborne spores and particulate clouds.",
			"cov": [&"head"], "tags": [&"airborne_filter", &"spore_resistance"], "mit": 1, "int_prot": 0.3,
		},
		{
			"id": &"sealed_field_suit", "name": "Sealed Field Suit", "slot": &"body", "price": 32, "salv": 2,
			"desc": "Layered torso and sleeve barrier reducing contact irritation and cutting blows.",
			"cov": [&"torso", &"skin_barrier", &"left_arm", &"right_arm"], "tags": [&"contact_barrier", &"fluid_barrier"], "mit": 2, "int_prot": 0.35,
		},
		{
			"id": &"insulated_gloves", "name": "Insulated Gloves", "slot": &"hands", "price": 20, "salv": 1,
			"desc": "Dielectric gloves insulating arms and grip against surge conduits.",
			"cov": [&"left_arm", &"right_arm"], "tags": [&"electrical_insulation", &"contact_barrier"], "mit": 1, "int_prot": 0.25,
		},
		{
			"id": &"reinforced_boots", "name": "Reinforced Boots", "slot": &"feet", "price": 22, "salv": 1,
			"desc": "Thick-soled boots protecting lower legs against slick, thorny, and reactive floors.",
			"cov": [&"left_leg", &"right_leg"], "tags": [&"terrain_protection", &"contact_barrier"], "mit": 1, "int_prot": 0.3,
		},
	]
	for s in specs:
		var p := ProtectionData.new()
		p.id = s["id"]
		p.display_name = s["name"]
		p.description = s["desc"]
		p.icon_id = String(s["id"])
		p.equip_slot = s["slot"]
		for c in s["cov"]:
			p.coverage_regions.append(c)
		for t in s["tags"]:
			p.protection_tags.append(t)
		p.flat_mitigation = int(s["mit"])
		p.region_integrity_protection = float(s["int_prot"])
		p.credit_price = int(s["price"])
		p.craft_salvage_cost = int(s["salv"])
		_save(p, "res://data/protection/%s.tres" % String(p.id))


func _make_region(id: StringName, dname: String, integ: int, wf: float, wfl: float, woh: float, cap: Array, imp: StringName, arm: Array = [0, 0, 0], tags: Array = []) -> BodyRegionDefinition:
	var r := BodyRegionDefinition.new()
	r.id = id
	r.display_name = dname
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
	return r


func _make_organ(id: StringName, dname: String, reg: StringName, integ: int, eff: StringName, desc: String, clue: String) -> OrganDefinition:
	var o := OrganDefinition.new()
	o.id = id
	o.display_name = dname
	o.region_id = reg
	o.base_integrity = integ
	o.impairment_effect_id = eff
	o.inspection_description = desc
	o.clue_text = clue
	return o


func _gen_anatomies() -> void:
	# 1. Humanoid Player
	var hum := AnatomyDefinition.new()
	hum.id = &"anatomy_humanoid"
	hum.display_name = "Human Physiology"
	hum.tissue_type = &"organic"
	hum.capabilities = [&"grip", &"locomotion", &"vision", &"breathing", &"posture"]
	hum.body_regions = [
		_make_region(&"head", "Head", 36, 0.7, 0.7, 1.8, [&"vision", &"breathing"], &"sensory_impaired"),
		_make_region(&"torso", "Torso", 55, 2.2, 1.5, 1.4, [&"breathing", &"posture"], &"respiratory_impaired"),
		_make_region(&"left_arm", "Left Arm", 38, 1.0, 1.4, 1.0, [&"grip"], &"arm_impaired"),
		_make_region(&"right_arm", "Right Arm", 38, 1.2, 1.4, 1.0, [&"grip"], &"arm_impaired"),
		_make_region(&"left_leg", "Left Leg", 40, 0.8, 1.2, 0.4, [&"locomotion"], &"leg_impaired"),
		_make_region(&"right_leg", "Right Leg", 40, 0.8, 1.2, 0.4, [&"locomotion"], &"leg_impaired"),
		_make_region(&"skin_barrier", "Skin / Outer Tissue", 35, 0.6, 0.6, 0.5, [&"contact_barrier"], &""),
	]
	hum.organ_definitions = [
		_make_organ(&"neural_core", "Neural Core", &"head", 32, &"neural_impairment", "Coordinates reaction timing, perception, and stagger recovery.", "Head trauma disrupts action timing."),
		_make_organ(&"sensory_system", "Sensory System", &"head", 30, &"sensory_impairment", "Maintains sight range and detailed enemy intent cues.", "Visual strain shortens sight and intent reads."),
		_make_organ(&"respiratory_system", "Respiratory System", &"torso", 38, &"respiratory_impairment", "Sustains stamina recovery and filters airborne irritants.", "Airborne irritation slows stamina recovery."),
		_make_organ(&"circulatory_core", "Circulatory Core", &"torso", 42, &"circulatory_impairment", "Supports overall vitality and physical resilience.", "Torso strain reduces vitality recovery."),
		_make_organ(&"digestive_system", "Digestive System", &"torso", 30, &"inert", "Long-term metabolic support (minimal expedition impact).", "Baseline metabolic state."),
	]
	_save(hum, "res://data/anatomies/anatomy_humanoid.tres")

	# 2. Spore Crawler
	var crw := AnatomyDefinition.new()
	crw.id = &"anatomy_spore_crawler"
	crw.display_name = "Mycelium Scavenger Anatomy"
	crw.tissue_type = &"organic"
	crw.capabilities = [&"locomotion", &"sensory_cluster", &"spore_sac"]
	crw.body_regions = [
		_make_region(&"carapace", "Dorsal Carapace", 24, 1.8, 0.6, 1.6, [&"posture"], &"", [2, 1, 0], [&"chitin"]),
		_make_region(&"sensory_cluster", "Sensory Cluster", 16, 0.9, 1.3, 1.0, [&"sensory_cluster"], &"sensory_impaired", [0, 0, 0], [&"vulnerable"]),
		_make_region(&"forelimbs", "Forelimbs", 18, 1.2, 1.5, 0.8, [&"grip"], &"arm_impaired"),
		_make_region(&"hind_legs", "Hind Legs", 18, 0.6, 1.6, 0.4, [&"locomotion"], &"leg_impaired"),
		_make_region(&"mycelium_core", "Mycelium Core", 22, 1.0, 1.2, 0.8, [&"spore_sac"], &"respiratory_impaired"),
	]
	crw.organ_definitions = [
		_make_organ(&"crawler_sensor", "Sensory Cluster", &"sensory_cluster", 16, &"sensory_impairment", "Light-sensitive fungal cluster guiding target detection.", "The exposed sensory cluster is vulnerable."),
		_make_organ(&"crawler_spore_sac", "Mycelium Spore Matrix", &"mycelium_core", 20, &"respiratory_impairment", "Dense fungal reservoir inside lower thorax.", "Intact tissue yields clean fungal samples."),
	]
	_save(crw, "res://data/anatomies/anatomy_spore_crawler.tres")

	# 3. Security Drone
	var drn := AnatomyDefinition.new()
	drn.id = &"anatomy_security_drone"
	drn.display_name = "Autonomous Patrol Chassis"
	drn.tissue_type = &"mechanical"
	drn.capabilities = [&"optic_array", &"propulsion", &"ranged_mount"]
	drn.body_regions = [
		_make_region(&"optic_array", "Optic Array", 18, 1.1, 1.0, 1.1, [&"vision"], &"sensory_impaired", [1, 0, 0], [&"exposed_lens"]),
		_make_region(&"chassis_shell", "Chassis Shell", 28, 2.0, 1.2, 1.6, [&"posture"], &"", [3, 2, 0], [&"metal"]),
		_make_region(&"stabilizers", "Stabilizer Thrusters", 20, 0.7, 1.6, 0.5, [&"locomotion"], &"leg_impaired", [1, 1, 0]),
		_make_region(&"processor_bay", "Processor Core", 20, 0.7, 1.4, 0.7, [&"neural"], &"neural_impairment", [1, 1, 0]),
	]
	drn.organ_definitions = [
		_make_organ(&"drone_processor", "Pathfinding Processor", &"processor_bay", 18, &"neural_impairment", "Tactical logic module; flank or blunt impact shakes mounting.", "Targeting array relies on side-mounted processor bay."),
		_make_organ(&"drone_optics", "Optical Sensor Ring", &"optic_array", 16, &"sensory_impairment", "Tracks targets across patrol corridors.", "Damaging the optic ring shrinks patrol range."),
	]
	_save(drn, "res://data/anatomies/anatomy_security_drone.tres")

	# 4. Containment Brute
	var brt := AnatomyDefinition.new()
	brt.id = &"anatomy_containment_brute"
	brt.display_name = "Hybrid Hulk Frame"
	brt.tissue_type = &"hybrid"
	brt.capabilities = [&"charge", &"heavy_grip", &"locomotion"]
	brt.body_regions = [
		_make_region(&"plated_shoulder", "Plated Shoulder", 45, 2.2, 0.8, 1.7, [&"posture"], &"", [4, 2, 1], [&"heavy_plate"]),
		_make_region(&"head", "Armored Helm", 34, 0.7, 0.8, 1.3, [&"vision"], &"sensory_impaired", [2, 1, 0]),
		_make_region(&"crushing_arms", "Crushing Forelimbs", 40, 1.2, 1.5, 1.0, [&"grip"], &"arm_impaired", [2, 1, 0]),
		_make_region(&"heavy_legs", "Heavy Pillars", 42, 0.7, 1.8, 0.4, [&"locomotion"], &"leg_impaired", [1, 1, 0]),
		_make_region(&"structural_core", "Hybrid Core", 48, 0.8, 1.4, 0.8, [&"breathing"], &"respiratory_impairment", [1, 0, 0]),
	]
	brt.organ_definitions = [
		_make_organ(&"brute_core", "Reinforced Bio-Reactor", &"structural_core", 44, &"circulatory_impairment", "Fused biological-mechanical power core driving heavy charges.", "Flanking or blunt impact bypasses the plated shoulder."),
	]
	_save(brt, "res://data/anatomies/anatomy_containment_brute.tres")

	# 5-9 Remaining Roster (same shared schema!)
	var extra_specs := [
		["anatomy_spore_stalker", "Stalker Mycelial Frame", &"organic", [
			["head", "Stalker Crest", 18, 0.9, 1.0, 1.3, [&"vision"], &"sensory_impaired", [0, 0, 0]],
			["torso", "Sinew Thorax", 20, 1.8, 1.4, 1.2, [&"posture"], &"", [0, 0, 0]],
			["hind_limbs", "Overdeveloped Hind Limbs", 18, 0.7, 1.8, 0.5, [&"locomotion"], &"leg_impaired", [0, 0, 0]],
		]],
		["anatomy_spore_lobber", "Lobber Sac Anatomy", &"organic", [
			["spore_sac", "Expanded Spore Sac", 20, 1.8, 1.6, 1.3, [&"spore_sac"], &"respiratory_impaired", [0, 0, 0]],
			["carapace", "Bloat Thorax", 22, 1.3, 1.0, 1.2, [&"posture"], &"", [1, 0, 0]],
			["legs", "Stubby Stalks", 16, 0.6, 1.2, 0.4, [&"locomotion"], &"leg_impaired", [0, 0, 0]],
		]],
		["anatomy_security_sentry", "Fixed Turret Assembly", &"mechanical", [
			["turret_head", "Sensor Turret", 24, 1.4, 1.4, 1.5, [&"vision"], &"sensory_impaired", [2, 1, 0]],
			["pedestal", "Anchored Pedestal", 42, 1.8, 1.5, 1.0, [&"posture"], &"", [3, 2, 1]],
		]],
		["anatomy_grafted_sentinel", "Grafted Sentinel Anatomy", &"hybrid", [
			["outer_graft", "Reinforced Outer Graft", 34, 2.0, 1.0, 1.6, [&"posture"], &"", [3, 2, 0]],
			["sensor_eye", "Grafted Optic Node", 22, 0.8, 1.1, 1.2, [&"vision"], &"sensory_impaired", [1, 0, 0]],
			["limb_rig", "Grafted Limbs", 28, 0.9, 1.7, 0.6, [&"locomotion"], &"leg_impaired", [1, 1, 0]],
		]],
		["anatomy_rooted_custodian", "Custodian Arboreal Chassis", &"hybrid", [
			["canopy_crown", "Rooted Canopy Crown", 55, 1.2, 1.1, 1.8, [&"vision"], &"sensory_impaired", [2, 1, 0]],
			["bark_shell", "Sclerotic Bark Shell", 75, 2.2, 1.2, 1.3, [&"posture"], &"", [3, 2, 1]],
			["root_tendrils", "Rooted Tendrils", 58, 0.9, 1.7, 0.6, [&"locomotion"], &"leg_impaired", [1, 1, 0]],
		]],
	]
	for es in extra_specs:
		var ad := AnatomyDefinition.new()
		ad.id = StringName(es[0])
		ad.display_name = String(es[1])
		ad.tissue_type = es[2]
		for rs in es[3]:
			ad.body_regions.append(_make_region(StringName(rs[0]), String(rs[1]), int(rs[2]), float(rs[3]), float(rs[4]), float(rs[5]), rs[6], rs[7], rs[8]))
		_save(ad, "res://data/anatomies/%s.tres" % String(ad.id))


func _make_trait(id: StringName, dname: String, clue: String, sp: Array[StringName], reg: StringName, opts: Dictionary = {}) -> VariationTraitData:
	var t := VariationTraitData.new()
	t.id = id
	t.display_name = dname
	t.clue_text = clue
	t.species_ids = sp
	t.target_region_id = reg
	t.behavior_override = StringName(opts.get("beh", &""))
	t.sight_range_delta = int(opts.get("sight", 0))
	t.speed_delta = int(opts.get("speed", 0))
	t.cut_armor_delta = int(opts.get("cut_arm", 0))
	t.pierce_armor_delta = int(opts.get("prc_arm", 0))
	t.blunt_armor_delta = int(opts.get("blunt_arm", 0))
	t.region_integrity_delta = int(opts.get("integ", 0))
	t.posture_threshold_delta = int(opts.get("posture", 0))
	t.mass_class_override = StringName(opts.get("mass", &""))
	t.special_range_delta = int(opts.get("spec_rng", 0))
	t.research_note = String(opts.get("note", clue))
	t.xp_bonus = int(opts.get("xp", 8))
	return t


func _gen_variations() -> void:
	var traits: Array[VariationTraitData] = [
		_make_trait(&"trait_thickened_dorsal_plates", "Thickened Dorsal Plates", "Thick dorsal plating resists front cuts; flank or use blunt impact.", [&"spore_crawler"], &"carapace", {"cut_arm": 3, "blunt_arm": -1, "integ": 6}),
		_make_trait(&"trait_enlarged_sensory_cluster", "Enlarged Sensory Cluster", "Oversized sensory cluster expands alert sight range (+2).", [&"spore_crawler"], &"sensory_cluster", {"sight": 2, "note": "Hypertrophied mycelial sensory organ yielded heightened spatial tracking."}),
		_make_trait(&"trait_overdeveloped_hind_limbs", "Overdeveloped Hind Limbs", "Powerful hind limbs grant swift flanking steps, though weaker to stagger.", [&"spore_stalker"], &"hind_limbs", {"speed": 2, "posture": -8, "beh": &"flanker"}),
		_make_trait(&"trait_reduced_sensory_range", "Reduced Sensory Range", "Clouded crest optics reduce detection range (-2).", [&"spore_stalker"], &"head", {"sight": -2}),
		_make_trait(&"trait_expanded_sac", "Expanded Spore Sac", "Swollen spore sac increases lob range (+1) with slower recovery (-1 Speed).", [&"spore_lobber"], &"spore_sac", {"spec_rng": 1, "speed": -1}),
		_make_trait(&"trait_advanced_pathfinding_core", "Advanced Pathfinding Core", "Tactical logic module avoids hazards and seeks clean flanking angles.", [&"security_drone"], &"processor_bay", {"beh": &"cautious", "speed": 1, "xp": 14, "note": "Unusually smart patrol unit running predictive hazard avoidance."}),
		_make_trait(&"trait_damaged_optic_array", "Damaged Optic Array", "Cracked lens housing reduces detection range (-2).", [&"security_drone"], &"optic_array", {"sight": -2}),
		_make_trait(&"trait_reinforced_outer_tissue", "Reinforced Outer Tissue", "Dense grafted sheath resists cuts (+2 Cut armor) at lower speed (-1).", [&"grafted_sentinel"], &"outer_graft", {"cut_arm": 2, "speed": -1}),
		_make_trait(&"trait_dense_structural_frame", "Dense Structural Frame", "High-mass frame resists displacement (+15 Posture) at slower action speed.", [&"containment_brute"], &"plated_shoulder", {"posture": 15, "speed": -1, "mass": &"immovable"}),
	]
	for t in traits:
		_save(t, "res://data/variations/%s.tres" % String(t.id))

	var profiles := [
		["profile_spore_crawler", &"spore_crawler", 0, 2, [&"trait_thickened_dorsal_plates", &"trait_enlarged_sensory_cluster"]],
		["profile_spore_stalker", &"spore_stalker", 0, 2, [&"trait_overdeveloped_hind_limbs", &"trait_reduced_sensory_range"]],
		["profile_spore_lobber", &"spore_lobber", 0, 1, [&"trait_expanded_sac"]],
		["profile_security_drone", &"security_drone", 0, 2, [&"trait_advanced_pathfinding_core", &"trait_damaged_optic_array"]],
		["profile_grafted_sentinel", &"grafted_sentinel", 0, 1, [&"trait_reinforced_outer_tissue"]],
		["profile_containment_brute", &"containment_brute", 0, 1, [&"trait_dense_structural_frame"]],
	]
	for pr in profiles:
		var sp := SpeciesVariationProfileData.new()
		sp.id = StringName(pr[0])
		sp.species_id = pr[1]
		sp.min_traits = int(pr[2])
		sp.max_traits = int(pr[3])
		for tid in pr[4]:
			sp.trait_pool.append(tid)
		_save(sp, "res://data/variation_profiles/%s.tres" % String(sp.id))


func _gen_actors() -> void:
	var patches := {
		"player": {"hp": 100, "melee": 12, "anat": &"anatomy_humanoid", "prof": &"", "mass": &"medium", "post": 50, "str": 5, "spd": 5, "stm": 5, "delay": 100, "desc": "Field investigator equipped for close-quarters melee combat, stamina pacing, and anatomical recovery."},
		"spore_crawler": {"hp": 26, "melee": 10, "anat": &"anatomy_spore_crawler", "prof": &"profile_spore_crawler", "mass": &"light", "post": 26, "str": 4, "spd": 5, "stm": 4, "delay": 100},
		"spore_stalker": {"hp": 22, "melee": 9, "anat": &"anatomy_spore_stalker", "prof": &"profile_spore_stalker", "mass": &"light", "post": 22, "str": 4, "spd": 7, "stm": 5, "delay": 85},
		"spore_lobber": {"hp": 28, "melee": 7, "spec": 9, "anat": &"anatomy_spore_lobber", "prof": &"profile_spore_lobber", "mass": &"medium", "post": 25, "str": 3, "spd": 4, "stm": 4, "delay": 115},
		"security_drone": {"hp": 34, "melee": 6, "ranged": 11, "anat": &"anatomy_security_drone", "prof": &"profile_security_drone", "mass": &"light", "post": 28, "str": 4, "spd": 6, "stm": 5, "delay": 95},
		"security_sentry": {"hp": 46, "melee": 0, "ranged": 14, "anat": &"anatomy_security_sentry", "prof": &"", "mass": &"immovable", "post": 60, "str": 6, "spd": 4, "stm": 5, "delay": 110},
		"grafted_sentinel": {"hp": 60, "melee": 14, "spec": 11, "anat": &"anatomy_grafted_sentinel", "prof": &"profile_grafted_sentinel", "mass": &"medium", "post": 44, "str": 6, "spd": 5, "stm": 6, "delay": 105},
		"containment_brute": {"hp": 86, "melee": 18, "anat": &"anatomy_containment_brute", "prof": &"profile_containment_brute", "mass": &"heavy", "post": 64, "str": 8, "spd": 4, "stm": 7, "delay": 120},
		"rooted_custodian": {"hp": 150, "melee": 18, "spec": 14, "anat": &"anatomy_rooted_custodian", "prof": &"", "mass": &"immovable", "post": 90, "str": 9, "spd": 5, "stm": 8, "delay": 105},
	}
	for aid in patches.keys():
		var path := "res://data/actors/%s.tres" % aid
		var ac := load(path) as ActorData
		if ac == null:
			continue
		var p: Dictionary = patches[aid]
		ac.max_hp = int(p["hp"])
		ac.base_melee_damage = int(p["melee"])
		if p.has("ranged"): ac.ranged_damage = int(p["ranged"])
		if p.has("spec"): ac.special_damage = int(p["spec"])
		if p.has("desc"): ac.description = String(p["desc"])
		ac.anatomy_id = p["anat"]
		ac.variation_profile_id = p["prof"]
		ac.mass_class = p["mass"]
		ac.base_posture = int(p["post"])
		ac.base_strength = int(p["str"])
		ac.base_speed = int(p["spd"])
		ac.base_stamina_attr = int(p["stm"])
		ac.base_action_delay = int(p["delay"])
		_save(ac, path)


func _gen_projects_and_recipes() -> void:
	# HQ Projects (clean v0.8)
	var med := HeadquartersProjectData.new()
	med.id = &"hq_medical_recovery"
	med.display_name = "Medical Stabilizer Bay"
	med.description = "Equips the Headquarters Recovery Bay to clear persistent limb and organ impairments between expeditions."
	med.facility_id = &"laboratory"
	med.credit_cost = 25
	med.material_costs = {"fungal_tissue": 2}
	med.result_summary = "Free post-run repair of persistent anatomical impairments at HQ."
	_save(med, "res://data/hq_projects/hq_medical_recovery.tres")

	var spr := HeadquartersProjectData.new()
	spr.id = &"armory_sparring_rack"
	spr.display_name = "Armory Technique Rack"
	spr.description = "Installs tactical weapon drills allowing early mastery unlock of advanced weapon arts."
	spr.facility_id = &"armory"
	spr.credit_cost = 35
	spr.material_costs = {"mechanical_salvage": 2}
	spr.result_summary = "Halves weapon art mastery requirement at the Armory."
	_save(spr, "res://data/hq_projects/armory_sparring_rack.tres")

	# Greatsword Invention Rule & Craft Recipe
	var er := ExperimentRuleData.new()
	er.id = &"recipe_greatsword"
	er.display_name = "Two-Handed Alloy Forging"
	er.description = "Combines dense structural fibres and mechanical salvage via Hybrid Integration to blueprint a heavy Longblade Greatsword."
	er.inputs = {"dense_tissue": 1, "mechanical_salvage": 2}
	er.required_protocol_id = &"hybrid_integration"
	er.required_equipment_id = &"hybrid_integration_bench"
	er.result_type = &"blueprint"
	er.result_unlock_id = &"blueprint_greatsword"
	er.unlock_notification = "Blueprint unlocked: Longblade Greatsword"
	er.discovery_message = "Cross-laminated alloy and dense fiber form a rigid two-handed greatsword frame."
	er.priority = 125
	_save(er, "res://data/experiment_rules/recipe_greatsword.tres")

	var cr := CraftingRecipeData.new()
	cr.id = &"craft_greatsword"
	cr.display_name = "Longblade Greatsword"
	cr.description = "Two-handed sword with active deflection guard, hard parry counters, and high posture impact."
	cr.output_kind = &"weapon"
	cr.output_id = &"greatsword"
	cr.inputs = {"dense_tissue": 1, "mechanical_salvage": 3}
	cr.credit_cost = 30
	cr.required_blueprint_id = &"blueprint_greatsword"
	cr.required_equipment_id = &"hybrid_integration_bench"
	cr.max_owned = 1
	cr.source_hint = "Requires Two-Handed Alloy Forging blueprint, Dense Tissue, and Mechanical Salvage."
	_save(cr, "res://data/crafting_recipes/craft_greatsword.tres")
