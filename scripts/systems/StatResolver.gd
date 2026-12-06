class_name StatResolver
extends RefCounted


static func _mod(source_id: String, display_name: String, target_stat: StringName, op: StringName, value: float, condition: String, stacking_rule: StringName, explanation: String) -> Dictionary:
	return {
		"source_id": source_id,
		"display_name": display_name,
		"target_stat": String(target_stat),
		"op": String(op),
		"value": value,
		"condition": condition,
		"stacking_rule": String(stacking_rule),
		"explanation": explanation,
	}


static func resolve_max_stamina(actor: Actor = null) -> Dictionary:
	var curves := ContentRegistry.get_attribute_curves()
	var base := float(curves.base_max_stamina if curves != null else 100)
	var stm_attr := actor.attributes.stamina_attr if (actor != null and actor.attributes != null) else CampaignState.player_stamina_attr
	var mods: Array[Dictionary] = []

	var start_stm := curves.starting_stamina_attr if curves != null else 5
	var bonus := curves.get_max_stamina(stm_attr) - int(base) if curves != null else maxi(0, stm_attr - start_stm) * 8
	if bonus != 0:
		mods.append(_mod(
			"attr_stamina_max",
			"Stamina Attribute (%d)" % stm_attr,
			&"max_stamina",
			&"add",
			float(bonus),
			"Stamina > %d" % start_stm,
			&"additive",
			"+%d (%d above baseline x %d)" % [bonus, stm_attr - start_stm, curves.stamina_per_point if curves != null else 8]
		))

	var final_v := int(base) + bonus
	if actor == null or actor.is_player:
		for m in CampaignState.get_active_modules():
			if m.id == &"core_resonator":
				mods.append(_mod("mod_core_resonator", m.display_name, &"max_stamina", &"add", -5.0, "Equipped", &"additive", "-5 max stamina"))
				final_v = maxi(40, final_v - 5)

	return {
		"stat_id": "max_stamina",
		"display_name": "Maximum Stamina",
		"base_value": base,
		"modifiers": mods,
		"final_value": float(final_v),
		"unit": "Stm",
		"cap_info": "No hard cap; +8 Stm per Stamina point above 5.",
	}


static func resolve_body_status(actor: Actor = null) -> Dictionary:
	var anat := actor.anatomy_state if actor != null else _get_player_anatomy()
	var def := ContentRegistry.get_anatomy(anat.definition_id) if anat != null else ContentRegistry.get_anatomy(&"anatomy_humanoid")
	var st := anat.get_overall_body_status(def) if anat != null else {"tier": "operational", "label": "Operational", "color_hex": "#48d888", "critical_vitals": 0, "cause": "Nominal"}
	var bleed_rate := anat.get_total_bleed_rate() if anat != null else 0
	var inj_cnt := anat.injuries.size() if anat != null else 0
	var mods: Array[Dictionary] = []
	if anat != null:
		for v in anat.get_vital_summaries():
			mods.append(_mod("vital_" + String(v["id"]), String(v["display_name"]), &"body_status", &"status", float(v["integrity"]), "Vital System", &"status", "%d/%d (%s)" % [int(v["integrity"]), int(v["max_integrity"]), String(v["state"]).capitalize()]))
		if bleed_rate > 0:
			mods.append(_mod("active_bleed", "Active Bleeding (Sev %d)" % bleed_rate, &"body_status", &"burden", float(bleed_rate), "Open wound", &"burden", "-%d Stm Rec / Circulatory Drain" % anat.get_circulatory_stamina_penalty()))
	return {
		"stat_id": "body_status",
		"display_name": "Body Condition & Vitals",
		"base_value": 100.0,
		"modifiers": mods,
		"final_value": float(inj_cnt),
		"unit": "Inj",
		"tier": String(st.get("tier", "operational")),
		"label": String(st.get("label", "Operational")),
		"color_hex": String(st.get("color_hex", "#48d888")),
		"cap_info": "Survival depends on Neural Core, Circulatory Core & Respiratory System.",
	}


static func resolve_armor_burden(actor: Actor = null) -> Dictionary:
	var is_p := (actor == null or actor.is_player)
	var wt := ProtectionResolver.get_total_armor_weight() if is_p else 0.0
	var del_pct := ProtectionResolver.get_total_armor_delay_pct() if is_p else 0.0
	var flex_pen := ProtectionResolver.get_total_armor_flexibility_penalty() if is_p else 0
	var mods: Array[Dictionary] = []
	if is_p:
		var slots := ProtectionResolver.get_player_armor_slots()
		for sl in ["head", "body", "hands", "feet"]:
			if slots.has(sl):
				var entry: Dictionary = slots[sl]
				var pd: ProtectionData = entry["data"]
				mods.append(_mod("armor_" + sl, pd.display_name, &"armor_burden", &"add", pd.armor_weight, "%.1f kg | %d/%d Dur" % [pd.armor_weight, int(entry["durability"]), int(entry["max_durability"])], &"additive", "%+.0f%% delay" % (pd.delay_penalty_pct * 100.0)))
	return {
		"stat_id": "armor_burden",
		"display_name": "Armor Weight & Mobility",
		"base_value": 0.0,
		"modifiers": mods,
		"final_value": wt,
		"delay_pct": del_pct,
		"flexibility_penalty": flex_pen,
		"unit": "kg",
		"cap_info": "Weight %.1f kg adds +%d%% action delay and %d flexibility penalty." % [wt, roundi(del_pct * 100.0), flex_pen],
	}


static func resolve_stamina_recovery(actor: Actor = null) -> Dictionary:
	var curves := ContentRegistry.get_attribute_curves()
	var base := float(curves.base_stamina_recovery if curves != null else 20)
	var stm_attr := actor.attributes.stamina_attr if (actor != null and actor.attributes != null) else CampaignState.player_stamina_attr
	var anat := actor.anatomy_state if actor != null else _get_player_anatomy()
	var mods: Array[Dictionary] = []

	var bonus := curves.get_stamina_recovery_bonus(stm_attr) if curves != null else maxi(0, (stm_attr - 5) / 2) * 2
	if bonus != 0:
		mods.append(_mod("attr_stamina_rec", "Stamina Attribute (%d)" % stm_attr, &"stamina_recovery", &"add", float(bonus), "+2 per 2 Stamina", &"additive", "+%d Stm on Catch Breath" % bonus))

	var rec_mult := BodyConditionResolver.get_recovery_multiplier(anat)
	if rec_mult < 1.0:
		mods.append(_mod("cond_respiratory_impaired", "Respiratory Impairment", &"stamina_recovery", &"mul", rec_mult, "Torso / Respiratory impaired", &"multiplicative", "x%.2f (-30%% stamina recovery)" % rec_mult))

	var bleed_pen := anat.get_circulatory_stamina_penalty() if anat != null else 0
	if bleed_pen > 0:
		mods.append(_mod("bleed_circulatory_burden", "Bleeding Circulatory Strain", &"stamina_recovery", &"add", float(-bleed_pen), "Active bleeding", &"additive", "-%d Stamina recovery" % bleed_pen))

	var final_v := maxi(2, roundi((base + float(bonus)) * rec_mult) - bleed_pen)
	return {
		"stat_id": "stamina_recovery",
		"display_name": "Catch Breath Recovery",
		"base_value": base,
		"modifiers": mods,
		"final_value": float(final_v),
		"unit": "Stm",
		"cap_info": "+2 Stamina recovery every 2 points of Stamina above 5.",
	}


static func resolve_action_delay_factor(actor: Actor = null) -> Dictionary:
	var curves := ContentRegistry.get_attribute_curves()
	var spd := actor.attributes.speed if (actor != null and actor.attributes != null) else CampaignState.player_speed
	var anat := actor.anatomy_state if actor != null else _get_player_anatomy()
	var mods: Array[Dictionary] = []

	var attr_fac := curves.get_action_delay_factor(spd) if curves != null else clampf(1.0 - float(spd - 5) * 0.04, 0.65, 1.35)
	var start_spd := curves.starting_speed if curves != null else 5
	if not is_equal_approx(attr_fac, 1.0):
		var pct := roundi((attr_fac - 1.0) * 100.0)
		mods.append(_mod("attr_speed", "Speed Attribute (%d)" % spd, &"action_delay_factor", &"mul", attr_fac, "Speed vs baseline %d" % start_spd, &"multiplicative", "%+d%% action time (min cap 65%%)" % pct))

	var neural_fac := BodyConditionResolver.get_global_delay_factor(anat)
	if neural_fac > 1.0:
		mods.append(_mod("cond_neural_impairment", "Neural Strain", &"action_delay_factor", &"mul", neural_fac, "Head / Neural impaired", &"multiplicative", "+15% all action delays"))

	var armor_fac := 1.0
	if actor == null or actor.is_player:
		var adel := ProtectionResolver.get_total_armor_delay_pct()
		if adel > 0.0:
			armor_fac += adel
			mods.append(_mod("armor_weight_delay", "Armor Weight Burden", &"action_delay_factor", &"mul", armor_fac, "%.1f kg equipped" % ProtectionResolver.get_total_armor_weight(), &"multiplicative", "+%d%% action delay" % roundi(adel * 100.0)))

	return {
		"stat_id": "action_delay_factor",
		"display_name": "Action Time Multiplier",
		"base_value": 1.0,
		"modifiers": mods,
		"final_value": attr_fac * neural_fac * armor_fac,
		"unit": "x",
		"cap_info": "Speed reduces delay by 4%/pt down to hard floor 0.65x (Speed 14).",
	}


static func resolve_handling_score(actor: Actor = null, weapon: WeaponData = null) -> Dictionary:
	var str_val := actor.attributes.strength if (actor != null and actor.attributes != null) else CampaignState.player_strength
	var mods: Array[Dictionary] = []
	mods.append(_mod("attr_strength_handling", "Strength (%d)" % str_val, &"handling_score", &"add", float(str_val), "Base attribute", &"additive", "Handling = Strength (%d)" % str_val))
	var req := weapon.handling_requirement if weapon != null else 1
	var flex_pen := ProtectionResolver.get_total_armor_flexibility_penalty() if (actor == null or actor.is_player) else 0
	var eff_handling := maxi(1, str_val - flex_pen)
	if flex_pen > 0:
		mods.append(_mod("armor_flexibility", "Armor Flexibility Penalty", &"handling_score", &"add", float(-flex_pen), "Heavy/Rigid armor", &"additive", "-%d effective Handling" % flex_pen))
	var strain := eff_handling < req
	if strain:
		mods.append(_mod("weapon_handling_strain", "Handling Deficit (%s req Str %d)" % [weapon.display_name, req], &"handling_score", &"mul", 0.75, "Handling < %d" % req, &"multiplicative", "-25% impact while under requirement"))
	return {
		"stat_id": "handling_score",
		"display_name": "Weapon Handling",
		"base_value": float(str_val),
		"modifiers": mods,
		"final_value": float(eff_handling),
		"unit": "Hdl",
		"cap_info": "Requires %d for %s (%s)." % [req, weapon.display_name if weapon != null else "Unarmed", "MET" if not strain else "STRAIN -25%"],
	}


static func resolve_impact_force(actor: Actor = null, weapon: WeaponData = null) -> Dictionary:
	var curves := ContentRegistry.get_attribute_curves()
	var str_val := actor.attributes.strength if (actor != null and actor.attributes != null) else CampaignState.player_strength
	var base := float(weapon.damage if weapon != null else 7)
	var mods: Array[Dictionary] = []
	var heavy_bonus := curves.get_heavy_impact_bonus(str_val) if curves != null else maxi(0, (str_val - 4) / 2)
	if weapon != null and weapon.mass_class in [&"medium", &"heavy"] and heavy_bonus > 0:
		mods.append(_mod("attr_strength_impact", "Strength Impact Bonus (Str %d)" % str_val, &"impact_force", &"add", float(heavy_bonus), "Medium/Heavy weapon", &"additive", "+%d impact damage" % heavy_bonus))
	var disp_force := curves.get_displacement_force(str_val) if curves != null else maxi(0, str_val / 2)
	return {
		"stat_id": "impact_force",
		"display_name": "Base Impact & Force",
		"base_value": base,
		"modifiers": mods,
		"final_value": base + (float(heavy_bonus) if (weapon != null and weapon.mass_class in [&"medium", &"heavy"]) else 0.0),
		"displacement_force": disp_force,
		"unit": "DMG",
		"cap_info": "Displacement Force: %d (1 per 2 Strength)." % disp_force,
	}


static func resolve_art_stamina_cost(actor: Actor, art: WeaponArtData) -> Dictionary:
	if art == null:
		return {"stat_id": "art_stamina_cost", "display_name": "Stamina Cost", "base_value": 0.0, "modifiers": [], "final_value": 0.0, "unit": "Stm", "cap_info": ""}
	var base := float(art.stamina_cost)
	var anat := actor.anatomy_state if actor != null else _get_player_anatomy()
	var mods: Array[Dictionary] = []
	var body_mod := BodyConditionResolver.get_stamina_cost_modifier(anat)
	if body_mod != 0:
		mods.append(_mod("cond_arm_impaired", "Arm Impairment", &"art_stamina_cost", &"add", float(body_mod), "Arm impaired", &"additive", "+%d Stm cost on weapon arts" % body_mod))
	var final_v := maxi(1, int(base) + body_mod)
	return {
		"stat_id": "art_stamina_cost",
		"display_name": "%s Stamina Cost" % art.display_name,
		"base_value": base,
		"modifiers": mods,
		"final_value": float(final_v),
		"unit": "Stm",
		"cap_info": "Minimum cost: 1 Stamina.",
	}


static func resolve_art_time_cost(actor: Actor, art: WeaponArtData) -> Dictionary:
	if art == null:
		return {"stat_id": "art_time_cost", "display_name": "Action Delay", "base_value": 100.0, "modifiers": [], "final_value": 100.0, "unit": "ticks", "cap_info": ""}
	var base := float(art.time_cost)
	var spd := actor.attributes.speed if (actor != null and actor.attributes != null) else CampaignState.player_speed
	var curves := ContentRegistry.get_attribute_curves()
	var attr_fac := curves.get_action_delay_factor(spd) if curves != null else clampf(1.0 - float(spd - 5) * 0.04, 0.65, 1.35)
	var anat := actor.anatomy_state if actor != null else _get_player_anatomy()
	var mods: Array[Dictionary] = []

	var spd_delta := roundi(base * (attr_fac - 1.0))
	if spd_delta != 0:
		mods.append(_mod("attr_speed", "Speed Contribution (%d)" % spd, &"art_time_cost", &"mul", attr_fac, "Speed factor x%.2f" % attr_fac, &"multiplicative", "%+d ticks (x%.2f)" % [spd_delta, attr_fac]))

	var move_fac := 1.0
	if anat != null:
		if art.movement_pattern in [&"advance_to_target", &"retreat_step", &"pass_through", &"side_step", &"crushing_leap", &"disengage"]:
			var leg_fac := BodyConditionResolver.get_movement_delay_factor(anat)
			if leg_fac > 1.0:
				# Leg impairment adds +0.25; neural is added separately below
				var pure_leg := 1.25 if anat.has_condition("leg_impaired") else 1.0
				if pure_leg > 1.0:
					move_fac *= pure_leg
					mods.append(_mod("cond_leg_impaired", "Leg Impairment (Movement Art)", &"art_time_cost", &"mul", pure_leg, "Leg impaired", &"multiplicative", "+25% movement time"))
		var global_fac := BodyConditionResolver.get_global_delay_factor(anat)
		if global_fac > 1.0:
			move_fac *= global_fac
			mods.append(_mod("cond_neural_impairment", "Neural Strain", &"art_time_cost", &"mul", global_fac, "Head / Neural impaired", &"multiplicative", "+15% action delay"))

	var armor_fac := 1.0
	if actor == null or actor.is_player:
		var adel := ProtectionResolver.get_total_armor_delay_pct()
		if adel > 0.0:
			armor_fac += adel
			mods.append(_mod("armor_weight_delay", "Armor Weight Burden", &"art_time_cost", &"mul", armor_fac, "Equipped armor", &"multiplicative", "+%d%% action delay" % roundi(adel * 100.0)))

	var final_v := clampi(roundi(base * attr_fac * move_fac * armor_fac * float(resolve_exertion_state(actor).get("action_delay_mult", 1.0))), 45, 310)
	var ex_info := resolve_exertion_state(actor)
	if float(ex_info.get("action_delay_mult", 1.0)) > 1.0:
		mods.append(_mod("exertion_exhausted", "Exertion: Exhausted (<=20% Stm)", &"art_time_cost", &"mul", float(ex_info["action_delay_mult"]), "Current stamina <=20%", &"multiplicative", "+15% art delay cap (base Speed unaffected)"))
	return {
		"stat_id": "art_time_cost",
		"display_name": "%s Action Delay" % art.display_name,
		"base_value": base,
		"modifiers": mods,
		"final_value": float(final_v),
		"unit": "ticks",
		"cap_info": "Clamped to [45..280] ticks.",
	}


static func resolve_exertion_state(actor: Actor = null) -> Dictionary:
	# Base Strength and Speed NEVER drop from stamina pool; only Exhausted adds a bounded +15% art overhead.
	if actor == null or actor.stamina == null:
		return {"tier": "Fresh", "action_delay_mult": 1.0, "summary": "Fresh (>50% Stamina): 0% exertion penalty."}
	var cur := actor.stamina.current_stamina
	var max_s := maxi(1, actor.stamina.max_stamina)
	var ratio := float(cur) / float(max_s)
	if ratio <= 0.20:
		return {"tier": "Exhausted", "action_delay_mult": 1.15, "summary": "Exhausted (<=20% Stm): Capped +15% weapon art delay; Base Strength/Speed unchanged. Catch Breath [F] restores stamina."}
	if ratio <= 0.50:
		return {"tier": "Strained", "action_delay_mult": 1.0, "summary": "Strained (21–50% Stm): 0% penalty; next heavy cost may cross Exhausted."}
	return {"tier": "Fresh", "action_delay_mult": 1.0, "summary": "Fresh (>50% Stamina): 0% exertion penalty."}


static func resolve_recover_stamina_timing(actor: Actor = null) -> Dictionary:
	var base := 90.0
	var spd := actor.attributes.speed if (actor != null and actor.attributes != null) else CampaignState.player_speed
	var curves := ContentRegistry.get_attribute_curves()
	var attr_fac := curves.get_action_delay_factor(spd) if curves != null else clampf(1.0 - float(spd - 5) * 0.04, 0.65, 1.35)
	var final_v := clampi(roundi(base * attr_fac), 55, 125)
	return {
		"stat_id": "recover_stamina_time",
		"display_name": "Catch Breath Timing",
		"base_value": base,
		"modifiers": [],
		"final_value": float(final_v),
		"unit": "ticks",
		"cap_info": "Always available regardless of current stamina pool; clears Exhausted tier.",
	}


static func resolve_dash_timing(actor: Actor = null) -> Dictionary:
	var cfg := MovementResolver.get_dash_config()
	var base := float(cfg.time_cost)
	var spd := actor.attributes.speed if (actor != null and actor.attributes != null) else CampaignState.player_speed
	var curves := ContentRegistry.get_attribute_curves()
	var attr_fac := curves.get_action_delay_factor(spd) if curves != null else clampf(1.0 - float(spd - 5) * 0.04, 0.65, 1.35)
	var anat := actor.anatomy_state if actor != null else _get_player_anatomy()
	var mods: Array[Dictionary] = []
	if not is_equal_approx(attr_fac, 1.0):
		mods.append(_mod("attr_speed", "Speed Attribute (%d)" % spd, &"dash_time_cost", &"mul", attr_fac, "Speed factor", &"multiplicative", "x%.2f action delay" % attr_fac))
	var leg_fac := BodyConditionResolver.get_movement_delay_factor(anat)
	if leg_fac > 1.0:
		mods.append(_mod("cond_body_move", "Leg / Neural Condition", &"dash_time_cost", &"mul", leg_fac, "Impaired movement", &"multiplicative", "x%.2f movement delay" % leg_fac))
	var armor_fac := 1.0 + (ProtectionResolver.get_total_armor_delay_pct() if (actor == null or actor.is_player) else 0.0)
	if armor_fac > 1.0:
		mods.append(_mod("armor_weight_dash", "Armor Weight", &"dash_time_cost", &"mul", armor_fac, "Equipped armor", &"multiplicative", "+%d%% dash delay" % roundi((armor_fac - 1.0) * 100.0)))
	var final_v := maxi(1, roundi(base * attr_fac * leg_fac * armor_fac))
	return {
		"stat_id": "dash_time_cost",
		"display_name": "Dash Timing",
		"base_value": base,
		"modifiers": mods,
		"final_value": float(final_v),
		"unit": "ticks",
		"cap_info": "Costs %d Stamina, moves up to %d cardinal cells." % [cfg.stamina_cost, cfg.max_cells],
	}


static func get_next_attribute_point_preview(attr_name: String, current_val: int) -> String:
	var curves := ContentRegistry.get_attribute_curves()
	match attr_name:
		"strength":
			var cur_imp := curves.get_heavy_impact_bonus(current_val) if curves != null else maxi(0, (current_val - 4) / 2)
			var nxt_imp := curves.get_heavy_impact_bonus(current_val + 1) if curves != null else maxi(0, (current_val - 3) / 2)
			var cur_disp := curves.get_displacement_force(current_val) if curves != null else maxi(0, current_val / 2)
			var nxt_disp := curves.get_displacement_force(current_val + 1) if curves != null else maxi(0, (current_val + 1) / 2)
			return "Next Str (%d): Handling %d -> %d | Heavy Impact %+d | Disp Force %+d" % [current_val + 1, current_val, current_val + 1, nxt_imp - cur_imp, nxt_disp - cur_disp]
		"speed":
			var cur_f := curves.get_action_delay_factor(current_val) if curves != null else clampf(1.0 - float(current_val - 5) * 0.04, 0.65, 1.35)
			var nxt_f := curves.get_action_delay_factor(current_val + 1) if curves != null else clampf(1.0 - float(current_val - 4) * 0.04, 0.65, 1.35)
			if is_equal_approx(cur_f, nxt_f):
				return "Next Spd (%d): At 65%% minimum delay cap (0%% further delay reduction)." % [current_val + 1]
			return "Next Spd (%d): Action Time %d%% -> %d%% (min cap 65%%)" % [current_val + 1, roundi(cur_f * 100.0), roundi(nxt_f * 100.0)]
		"stamina":
			var cur_stm := curves.get_max_stamina(current_val) if curves != null else (100 + maxi(0, current_val - 5) * 8)
			var nxt_stm := curves.get_max_stamina(current_val + 1) if curves != null else (100 + maxi(0, current_val - 4) * 8)
			var cur_rec := curves.get_stamina_recovery_bonus(current_val) if curves != null else maxi(0, (current_val - 5) / 2) * 2
			var nxt_rec := curves.get_stamina_recovery_bonus(current_val + 1) if curves != null else maxi(0, (current_val - 4) / 2) * 2
			return "Next Stm (%d): Max Stm %d -> %d | Recovery %+d" % [current_val + 1, cur_stm, nxt_stm, nxt_rec - cur_rec]
	return ""


static func format_breakdown_bbcode(breakdown: Dictionary) -> String:
	var lines: Array[String] = []
	var unit := String(breakdown.get("unit", ""))
	var base := float(breakdown.get("base_value", 0.0))
	var final_v := float(breakdown.get("final_value", 0.0))
	lines.append("[b]%s[/b]" % String(breakdown.get("display_name", "Stat")))
	if unit == "x":
		lines.append("  Base: %.2fx" % base)
	else:
		lines.append("  Base: %d %s" % [roundi(base), unit])
	for m in (breakdown.get("modifiers", []) as Array):
		var md: Dictionary = m
		lines.append("  • %s: [color=#62d8e8]%s[/color] [color=#8b93a2](%s)[/color]" % [
			String(md.get("display_name", "")),
			String(md.get("explanation", "")),
			String(md.get("source_id", "")),
		])
	lines.append("  [color=#e8bc52]Final: %s[/color]" % (("%.2fx" % final_v) if unit == "x" else ("%d %s" % [roundi(final_v), unit])))
	var cap := String(breakdown.get("cap_info", ""))
	if cap != "":
		lines.append("  [color=#8b93a2]%s[/color]" % cap)
	return "\n".join(lines)


static func _get_player_anatomy() -> AnatomyState:
	if not CampaignState.player_anatomy_dict.is_empty():
		return AnatomyState.from_dict(CampaignState.player_anatomy_dict, ContentRegistry.get_anatomy(&"anatomy_humanoid"))
	return AnatomyState.create_from_definition(ContentRegistry.get_anatomy(&"anatomy_humanoid"))
