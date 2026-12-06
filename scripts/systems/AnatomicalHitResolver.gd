class_name AnatomicalHitResolver
extends RefCounted

## Single authoritative resolver for precision zone targetability, hit chance,
## armour/plate mitigation, and non-mutating forecast math (shared 1:1 with CombatResolver).


static func evaluate_zone_targetability(attacker: Actor, defender: Actor, zone_id: String, art: WeaponArtData = null) -> Dictionary:
	if defender == null or defender.anatomy_state == null:
		return {"targetable": false, "reason": "Target has no anatomical data."}
	if zone_id == "":
		return {"targetable": true, "reason": "", "zone_name": "Auto", "size_class": "medium", "precision_difficulty": 0}
	var anat := defender.anatomy_state
	if not anat.region_states.has(zone_id):
		return {"targetable": false, "reason": "Target does not possess region '%s'." % zone_id}

	var rs: Dictionary = anat.region_states[zone_id]
	if bool(rs.get("rolls_up_to_parent", false)):
		var pid := String(rs.get("parent_region_id", ""))
		return {"targetable": false, "reason": "Sub-zone rolls up into parent (%s)." % pid}

	if rs.has("targetable") and not bool(rs.get("targetable", true)):
		return {"targetable": false, "reason": String(rs.get("non_targetable_reason", "Not directly targetable."))}

	var vis_tier := String(rs.get("visibility_tier", "visible"))
	if vis_tier == "analysis_only" and not anat.discovery_tier in ["characterized", "studied"] and not FeatureFlags.show_anatomy_debug_detail():
		return {"targetable": false, "reason": "Deep structure undiscovered (Inspect closer to characterize)."}

	var exp_state := String(rs.get("exposure_state", "exposed"))
	var prot_by := String(rs.get("protected_by_region_id", ""))
	if exp_state in ["covered_by_parent", "internal"] and prot_by != "" and anat.region_states.has(prot_by):
		var prs: Dictionary = anat.region_states[prot_by]
		var p_state := String(prs.get("state", "normal"))
		var is_flank := attacker != null and BodyConditionResolver.is_flanking_hit(attacker.grid_pos, defender.grid_pos, defender.facing)
		var high_ap := (art != null and art.armor_penetration >= 4)
		if p_state in ["normal", "strained"] and not is_flank and not high_ap:
			return {
				"targetable": false,
				"reason": String(rs.get("non_targetable_reason", "Protected behind %s — impair it, flank, or use high-AP pierce." % String(prs.get("display_name", prot_by)))),
			}

	return {
		"targetable": true,
		"reason": "",
		"zone_name": String(rs.get("display_name", zone_id)),
		"size_class": String(rs.get("size_class", "medium")),
		"precision_difficulty": int(rs.get("precision_difficulty", 0)),
		"exposure": exp_state,
	}


static func compute_hit_chance(attacker: Actor, defender: Actor, zone_id: String, art: WeaponArtData = null) -> Dictionary:
	var base_acc := 86
	var factors: Array[String] = []
	var unc_sources: Array[String] = []

	if art != null and art.accuracy_bonus != 0:
		base_acc += art.accuracy_bonus
		factors.append("%s (%+d%%)" % [art.display_name, art.accuracy_bonus])
	elif art != null and not art.precision_capable and zone_id != "":
		base_acc -= 5
		factors.append("Broad art aimed zone (-5%%)")

	var att_caps := AnatomyCapabilityService.evaluate_actor_capabilities(attacker)
	var att_acc_mod := int(att_caps.get("accuracy_mod", 0))
	if att_acc_mod != 0:
		base_acc += att_acc_mod
		factors.append("Attacker injuries (%+d%%)" % att_acc_mod)

	if attacker != null and defender != null:
		var dist := GridService.chebyshev(attacker.grid_pos, defender.grid_pos)
		if dist == 1 and zone_id != "":
			base_acc += 8
			factors.append("Adjacent close aim (+8%%)")
		elif dist >= 3:
			base_acc -= 6
			factors.append("Long reach (%d tiles: -6%%)" % dist)
		if BodyConditionResolver.is_flanking_hit(attacker.grid_pos, defender.grid_pos, defender.facing):
			base_acc += 12
			factors.append("Flanking angle (+12%%)")

	if defender != null:
		match defender.combat_state:
			"PARRIED":
				base_acc += 22
				factors.append("Target Parried (+22%%)")
			"STAGGERED":
				base_acc += 18
				factors.append("Target Staggered (+18%%)")
			"RECOVERING":
				base_acc += 12
				factors.append("Target Recovering (+12%%)")
			"DISABLED":
				base_acc += 25
				factors.append("Target Disabled (+25%%)")
		if defender.opening_turns > 0:
			base_acc += 10
			factors.append("Off-Guard Opening (+10%%)")

	if zone_id != "" and defender != null and defender.anatomy_state != null and defender.anatomy_state.region_states.has(zone_id):
		var rs: Dictionary = defender.anatomy_state.region_states[zone_id]
		var p_diff := int(rs.get("precision_difficulty", 0))
		var sz := String(rs.get("size_class", "medium"))
		if p_diff != 0:
			base_acc += p_diff
			factors.append("%s (%s: %+d%%)" % [String(rs.get("display_name", zone_id)), sz.capitalize(), p_diff])
		if defender.anatomy_state.discovery_tier == "uninspected":
			unc_sources.append("Target anatomy uninspected (estimated tolerance)")

	var final_pct := clampi(base_acc, 22, 98)
	var spread := 6 if (defender == null or defender.anatomy_state == null or defender.anatomy_state.discovery_tier == "uninspected") else 4
	var low_p := maxi(15, final_pct - spread)
	var high_p := mini(99, final_pct + spread)
	return {
		"chance_pct": final_pct,
		"low_pct": low_p,
		"high_pct": high_p,
		"confidence_range": "%d–%d%%" % [low_p, high_p] if zone_id != "" else "%d%%" % final_pct,
		"factors": factors,
		"uncertainty_sources": unc_sources,
	}


static func compute_damage_profile(
	attacker: Actor,
	defender: Actor,
	zone_id: String,
	art: WeaponArtData,
	weapon: WeaponData,
	idx_target: int = 0
) -> Dictionary:
	var base_w_dmg := weapon.damage if weapon != null else (attacker.data.base_melee_damage if attacker != null and attacker.data != null else 8)
	var str_score := attacker.attributes.strength if (attacker != null and attacker.attributes != null) else 5
	var handling_req := (weapon.handling_requirement if weapon != null else 4) + (art.handling_requirement_bonus if art != null else 0)
	var handling_mult := 1.0 if str_score >= handling_req else 0.75
	var att_caps := AnatomyCapabilityService.evaluate_actor_capabilities(attacker)
	var inj_force_mult := float(att_caps.get("melee_force_mult", 1.0))

	var heavy_bonus := attacker.attributes.get_heavy_impact_bonus() if (attacker != null and attacker.attributes != null and weapon != null and weapon.mass_class in [&"medium", &"heavy"]) else 0
	var dist := GridService.manhattan(attacker.grid_pos, defender.grid_pos) if (attacker != null and defender != null) else 1
	var art_mul := art.damage_multiplier if art != null else 1.0
	var art_bon := art.base_damage_bonus if art != null else 0
	var crowd_mult := art.crowded_penalty_mult if (art != null and dist == 1) else 1.0
	var target_mult := 1.0 if (idx_target == 0 or art == null) else art.secondary_target_mult

	var defender_telegraphing := (defender != null and (not defender.pending_telegraph.is_empty() or defender.combat_state in ["WINDING_UP", "COMMITTED"]))
	var counter_bonus := 5 if (art != null and art.requires_enemy_telegraph and defender_telegraphing) else 0
	var defender_open := (defender != null and (defender.opening_turns > 0 or defender.combat_state in ["PARRIED", "STAGGERED"]))
	var open_bonus := (art.exposed_bonus_damage if (art != null and art.exposed_bonus_damage > 0) else 3) if defender_open else 0
	if art != null and art.id in [&"spear_twist", &"dagger_twist"] and defender != null and not defender.bleed_state.is_empty():
		open_bonus = maxi(open_bonus, art.exposed_bonus_damage if art.exposed_bonus_damage > 0 else 8)

	var channel := art.damage_channel if art != null else (attacker.data.damage_channel if attacker != null and attacker.data != null else &"cut")
	var ap := art.armor_penetration if art != null else 0
	var raw_mid := float(base_w_dmg + art_bon + heavy_bonus + counter_bonus + open_bonus) * art_mul * handling_mult * inj_force_mult * crowd_mult * target_mult
	var hits := maxi(1, art.multi_hit_count if art != null else 1)
	var arm_prev := ProtectionResolver.preview_enemy_region_armor(defender, zone_id, channel, ap, maxi(1, roundi(raw_mid)))
	var base_arm := int(arm_prev["base_armor"])
	var eff_arm := int(arm_prev["effective_armor"])
	var struct_res := int(arm_prev["structure_resistance"])
	var per_hit_mid := maxi(1, roundi(raw_mid) - eff_arm - struct_res)
	var spread := art.variance_ratio if art != null else 0.14
	var per_hit_min := maxi(1, floori(float(per_hit_mid) * (1.0 - spread)))
	var per_hit_max := maxi(per_hit_mid, ceili(float(per_hit_mid) * (1.0 + spread)))

	var armor_note := "Unarmoured zone"
	if base_arm > 0 and ap > 0:
		armor_note = "Armor %d bypassed to %d (AP %d)" % [base_arm, eff_arm, ap]
	elif base_arm > 0:
		armor_note = "Mitigated by %d %s armour" % [eff_arm, String(channel)]

	var region_share := 0.55 if art == null else (1.0 if zone_id != "" else 0.55)
	if art != null and art.id == &"hammer_bonebreaker":
		region_share = 1.50
	elif art != null and art.precision_capable:
		region_share = 1.25 if zone_id != "" else 0.72

	var integ_min := maxi(1, roundi(float(per_hit_min * hits) * region_share))
	var integ_max := maxi(integ_min, roundi(float(per_hit_max * hits) * region_share))
	var pred := _predict_injury_outcome(defender, zone_id, integ_min, integ_max, art, channel)
	var likely_inj := String(pred.get("text", ""))

	return {
		"base_damage": per_hit_mid * hits,
		"per_hit_damage": per_hit_mid,
		"raw_pre_armor_per_hit": maxi(1, roundi(raw_mid)),
		"min_damage": per_hit_min * hits,
		"max_damage": per_hit_max * hits,
		"hits": hits,
		"channel": channel,
		"effective_armor": eff_arm,
		"base_armor": base_arm,
		"armor_note": armor_note,
		"handling_strain": handling_mult < 1.0,
		"handling_req": handling_req,
		"region_share": region_share,
		"integ_loss_min": integ_min,
		"integ_loss_max": integ_max,
		"likely_injury_text": likely_inj,
		"injury_prediction": pred,
	}


static func _predict_injury_outcome(defender: Actor, zone_id: String, integ_min: int, integ_max: int, art: WeaponArtData, channel: StringName) -> Dictionary:
	var pred := {
		"zone_name": "",
		"zone_state": "normal",
		"next_state": "",
		"likely": false,
		"bleeding": 0,
		"staggered": false,
		"interrupt": "",
	}
	var parts: Array[String] = []
	if defender != null and defender.anatomy_state != null and zone_id != "" and defender.anatomy_state.region_states.has(zone_id):
		var rs: Dictionary = defender.anatomy_state.region_states[zone_id]
		var zname := String(rs.get("display_name", zone_id))
		var cur_state := String(rs.get("state", "normal"))
		var cur_i := int(rs.get("integrity", 20))
		var max_i := maxi(1, int(rs.get("max_integrity", 20)))
		var next_state_worst := AnatomyState.classify_state(float(maxi(0, cur_i - integ_max)) / float(max_i))
		var next_state_best := AnatomyState.classify_state(float(maxi(0, cur_i - integ_min)) / float(max_i))
		pred["zone_name"] = zname
		pred["zone_state"] = cur_state
		pred["next_state"] = next_state_worst
		pred["likely"] = next_state_best == next_state_worst and next_state_best != cur_state
		if next_state_best == next_state_worst and next_state_best != cur_state:
			parts.append("Likely: %s %s" % [zname, next_state_best.replace("_", " ").capitalize()])
		elif next_state_worst != cur_state:
			parts.append("Possible: %s %s" % [zname, next_state_worst.replace("_", " ").capitalize()])
		var role_hint := AnatomyCapabilityService.get_region_role_preview(rs)
		if parts.is_empty():
			parts.append(role_hint)
	if art != null and art.bleed_chance >= 0.4 and InjuryStatusService.is_bleed_compatible(defender, zone_id, channel).get("compatible", false):
		pred["bleeding"] = maxi(1, art.bleed_severity)
		parts.append("Likely: Bleeding (Sev %d)" % maxi(1, art.bleed_severity))
	if art != null and art.stagger_turns > 0:
		pred["staggered"] = true
		parts.append("Likely: Staggered")
	elif art != null and art.interrupt_power > 0 and defender != null and not defender.pending_telegraph.is_empty():
		var can_interrupt := bool(defender.current_intent.get("interruptible", false))
		pred["interrupt"] = "Can Interrupt Telegraph" if can_interrupt else "Telegraph resists light interrupt"
		parts.append(String(pred["interrupt"]))
	pred["text"] = " | ".join(parts) if not parts.is_empty() else "Standard anatomical wear"
	return pred


static func resolve_precision_roll(attacker: Actor, defender: Actor, zone_id: String, art: WeaponArtData, global_tick: int) -> Dictionary:
	# Explicit Auto zone always picks weighted hit zone cleanly with base accuracy
	if zone_id == "":
		var picked := BodyConditionResolver.pick_struck_region(defender.anatomy_state, attacker.grid_pos, defender.grid_pos, defender.facing, art, "")
		var hc_auto := compute_hit_chance(attacker, defender, "", art)
		return {"outcome": "hit", "selected_zone": "", "actual_zone": picked, "chance_pct": int(hc_auto["chance_pct"]), "reason": ""}

	var targ := evaluate_zone_targetability(attacker, defender, zone_id, art)
	if not bool(targ.get("targetable", false)):
		return {"outcome": "blocked_zone", "selected_zone": zone_id, "actual_zone": "", "chance_pct": 0, "reason": String(targ.get("reason", "Zone not targetable."))}

	var hc := compute_hit_chance(attacker, defender, zone_id, art)
	var pct := int(hc["chance_pct"])
	# Deterministic hash roll so attacks are fair, reproducible, and non-chaotic
	var roll := absi((attacker.grid_pos.x * 92821) ^ (defender.grid_pos.y * 54127) ^ (global_tick * 131) ^ zone_id.hash() ^ (String(art.id).hash() if art != null else 7)) % 100
	if roll < pct:
		return {"outcome": "hit", "selected_zone": zone_id, "actual_zone": zone_id, "chance_pct": pct, "roll": roll, "reason": "Struck %s (%d%% chance)" % [String(targ.get("zone_name", zone_id)), pct]}

	# Missed explicit zone: NEVER silently substitute an unrelated random zone!
	# If protected by an outer plate (e.g. Dorsal Carapace), may graze that outer plate explicitly; otherwise clean miss.
	if defender != null and defender.anatomy_state != null:
		var zrs := defender.anatomy_state.get_region(zone_id)
		var prot_id := String(zrs.get("protected_by_region_id", ""))
		if prot_id != "" and defender.anatomy_state.region_states.has(prot_id) and roll < mini(96, pct + 18):
			var p_name := String(defender.anatomy_state.region_states[prot_id].get("display_name", prot_id))
			return {
				"outcome": "graze_plate",
				"selected_zone": zone_id,
				"actual_zone": prot_id,
				"chance_pct": pct,
				"roll": roll,
				"reason": "Missed %s (%d%%), deflected onto protecting %s" % [String(targ.get("zone_name", zone_id)), pct, p_name],
			}
	return {
		"outcome": "miss",
		"selected_zone": zone_id,
		"actual_zone": "",
		"chance_pct": pct,
		"roll": roll,
		"reason": "Missed %s (%d%% accuracy)" % [String(targ.get("zone_name", zone_id)), pct],
	}


static func get_recommended_zone_for_intent(attacker: Actor, defender: Actor, art: WeaponArtData = null) -> Dictionary:
	if defender == null or defender.anatomy_state == null or defender.is_dead:
		return {}
	var intent_name := String(defender.current_intent.get("action_name", "")).to_lower()
	var intent_desc := String(defender.current_intent.get("description", "")).to_lower()
	var intent_type := String(defender.current_intent.get("type", "")).to_lower()
	var intent_txt := intent_name + " " + intent_desc

	var want_spore_head := intent_txt.contains("spore") or intent_txt.contains("spit") or intent_txt.contains("spray") or intent_txt.contains("beam") or intent_txt.contains("scan") or intent_txt.contains("gaze")
	var want_mobility := intent_txt.contains("charge") or intent_txt.contains("lunge") or intent_txt.contains("pounce") or intent_txt.contains("leap") or intent_txt.contains("advance") or intent_type == "reposition"
	var want_strikers := intent_txt.contains("slam") or intent_txt.contains("strike") or intent_txt.contains("claw") or intent_txt.contains("cleave") or intent_txt.contains("swipe") or (not defender.pending_telegraph.is_empty())

	var best_id := ""
	var best_name := ""
	var best_reason := ""
	var best_score := -9999.0

	for rid in defender.anatomy_state.region_states.keys():
		var rs: Dictionary = defender.anatomy_state.region_states[rid]
		var teval := evaluate_zone_targetability(attacker, defender, rid, art)
		if not bool(teval.get("targetable", false)):
			continue
		var st := String(rs.get("state", "normal"))
		if st == "disabled":
			continue

		var cw: Dictionary = rs.get("capability_weights", {})
		var score := float(rs.get("precision_difficulty", 0)) * 0.25
		var reason := ""

		if want_spore_head and (float(cw.get("spore_sac", 0.0)) > 0.0 or float(cw.get("vision", 0.0)) > 0.0 or float(cw.get("sensory_cluster", 0.0)) > 0.0 or float(cw.get("breathing", 0.0)) > 0.0):
			score += 36.0
			reason = "Disrupts %s" % (String(defender.current_intent.get("action_name", "ranged/spore action")))
		elif want_strikers and (float(cw.get("arm_force", 0.0)) > 0.0 or float(cw.get("grip", 0.0)) > 0.0 or float(cw.get("weapon_stability", 0.0)) > 0.0):
			score += 30.0
			reason = "Weakens telegraphed strike"
		elif want_mobility and float(cw.get("locomotion", 0.0)) > 0.0:
			score += 28.0
			reason = "Slows incoming advance/charge"

		if float(cw.get("neural", 0.0)) > 0.0:
			score += 18.0
		if st in ["strained", "impaired", "severely_impaired"]:
			score += 14.0
			if reason == "":
				reason = "Already weakened (%s)" % st.replace("_", " ").capitalize()
		if int(rs.get("cut_armor", 0)) == 0 and int(rs.get("pierce_armor", 0)) == 0:
			score += 8.0
			if reason == "":
				reason = "Unarmored high-impact zone"
		if reason == "":
			reason = AnatomyCapabilityService.get_region_role_preview(rs)

		if score > best_score:
			best_score = score
			best_id = rid
			best_name = String(rs.get("display_name", rid))
			best_reason = reason

	if best_id == "":
		return {}
	return {"zone_id": best_id, "zone_name": best_name, "reason": best_reason}
