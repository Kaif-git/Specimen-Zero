class_name ProtectionResolver
extends RefCounted

const ARMOR_SLOTS := ["head", "body", "hands", "feet"]


static func get_player_armor_slots() -> Dictionary:
	ContentRegistry.ensure_loaded()
	var eq: Dictionary = CampaignState.run_equipped_protection if CampaignState.run_active else CampaignState.equipped_protection
	var durs: Dictionary = CampaignState.run_armor_durability if CampaignState.run_active else CampaignState.equipped_armor_durability
	var out: Dictionary = {}
	for slot in ARMOR_SLOTS:
		var pid := String(eq.get(slot, ""))
		if pid == "":
			continue
		var pd := ContentRegistry.get_protection(StringName(pid))
		if pd == null:
			continue
		var mx := maxi(1, pd.max_durability)
		var cur := int(durs.get(slot, mx)) if durs.has(slot) else mx
		cur = clampi(cur, 0, mx)
		out[slot] = {
			"slot": slot,
			"armor_id": pid,
			"data": pd,
			"durability": cur,
			"max_durability": mx,
			"ratio": float(cur) / float(mx),
			"broken": cur <= 0,
		}
	return out


static func get_player_protection_items() -> Array[ProtectionData]:
	var list: Array[ProtectionData] = []
	var slots := get_player_armor_slots()
	for slot in ARMOR_SLOTS:
		if slots.has(slot):
			var pd: ProtectionData = slots[slot]["data"]
			if pd != null:
				list.append(pd)
	return list


static func has_protection_tag(tag: StringName) -> bool:
	var slots := get_player_armor_slots()
	for slot in ARMOR_SLOTS:
		if not slots.has(slot):
			continue
		var entry: Dictionary = slots[slot]
		if bool(entry.get("broken", false)):
			continue
		var pd: ProtectionData = entry["data"]
		if pd != null and pd.protection_tags.has(tag):
			return true
	return false


static func _region_matches_armor(pd: ProtectionData, region_id: String, actor: Actor = null) -> bool:
	if pd == null or region_id == "":
		return false
	var reg_sn := StringName(region_id)
	if pd.coverage_regions.has(reg_sn):
		return true
	if actor != null and actor.anatomy_state != null and actor.anatomy_state.region_states.has(region_id):
		var parent_id := String(actor.anatomy_state.region_states[region_id].get("parent_region_id", ""))
		if parent_id != "" and pd.coverage_regions.has(StringName(parent_id)):
			return true
	# Map standard humanoid anatomical subregions cleanly to their parent armor coverage region
	if region_id in ["skull", "face"] and pd.coverage_regions.has(&"head"):
		return true
	if region_id in ["chest", "abdomen", "ribs", "spine"] and pd.coverage_regions.has(&"torso"):
		return true
	if region_id.begins_with("left_") and ("arm" in region_id or "shoulder" in region_id or "elbow" in region_id or "forearm" in region_id or "wrist" in region_id or "hand" in region_id or "finger" in region_id):
		if pd.coverage_regions.has(&"left_arm"):
			return true
	if region_id.begins_with("right_") and ("arm" in region_id or "shoulder" in region_id or "elbow" in region_id or "forearm" in region_id or "wrist" in region_id or "hand" in region_id or "finger" in region_id):
		if pd.coverage_regions.has(&"right_arm"):
			return true
	if region_id.begins_with("left_") and ("leg" in region_id or "thigh" in region_id or "knee" in region_id or "shin" in region_id or "ankle" in region_id or "foot" in region_id):
		if pd.coverage_regions.has(&"left_leg"):
			return true
	if region_id.begins_with("right_") and ("leg" in region_id or "thigh" in region_id or "knee" in region_id or "shin" in region_id or "ankle" in region_id or "foot" in region_id):
		if pd.coverage_regions.has(&"right_leg"):
			return true
	return false


static func get_player_armor_for_region(region_id: String, actor: Actor = null) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var slots := get_player_armor_slots()
	for slot in ARMOR_SLOTS:
		if not slots.has(slot):
			continue
		var entry: Dictionary = slots[slot]
		var pd: ProtectionData = entry["data"]
		if _region_matches_armor(pd, region_id, actor):
			hits.append(entry)
	return hits


static func get_region_mitigation(region_id: String, channel: StringName = &"blunt", actor: Actor = null) -> Dictionary:
	var entries := get_player_armor_for_region(region_id, actor)
	if entries.is_empty():
		return {
			"is_armored": false,
			"flat": 0,
			"penetration_resistance": 0,
			"integrity_mult": 1.0,
			"armor_names": [],
		}
	var flat := 0
	var pen_res := 0
	var integ_mult := 1.0
	var names: Array[String] = []
	for e in entries:
		var pd: ProtectionData = e["data"]
		names.append(pd.display_name)
		var cur := int(e.get("durability", 0))
		var mx := maxi(1, int(e.get("max_durability", 1)))
		if cur <= 0:
			continue
		var dur_ratio := float(cur) / float(mx)
		var eff_scale := 1.0 if dur_ratio >= 0.5 else (0.65 if dur_ratio >= 0.2 else 0.35)
		flat += maxi(1, roundi(float(pd.get_channel_protection(channel)) * eff_scale))
		pen_res = maxi(pen_res, roundi(float(pd.penetration_resistance) * eff_scale))
		integ_mult *= maxf(0.20, 1.0 - pd.region_integrity_protection * eff_scale)
	return {
		"is_armored": true,
		"flat": flat,
		"penetration_resistance": pen_res,
		"integrity_mult": integ_mult,
		"armor_names": names,
	}


static func resolve_armor_hit(target: Actor, region_id: String, profile: AttackProfile, raw_damage: int) -> Dictionary:
	if target == null:
		return {
			"is_armored": false, "outcome": "unarmored", "armor_name": "Unarmored", "slot": "",
			"raw_damage": raw_damage, "absorbed_damage": 0, "residual_damage": raw_damage,
			"durability_before": 0, "durability_after": 0, "max_durability": 0, "durability_loss": 0,
			"penetrated": false, "injury_prevented": false,
		}

	if target.is_player:
		var entries := get_player_armor_for_region(region_id, target)
		if entries.is_empty():
			return {
				"is_armored": false, "outcome": "unarmored", "armor_name": "Unarmored", "slot": "",
				"raw_damage": raw_damage, "absorbed_damage": 0, "residual_damage": raw_damage,
				"durability_before": 0, "durability_after": 0, "max_durability": 0, "durability_loss": 0,
				"penetrated": false, "injury_prevented": false,
			}

		var total_prot := 0
		var max_pen_res := 0
		var integ_mult := 1.0
		var primary_entry: Dictionary = entries[0]
		var intact_entries: Array[Dictionary] = []
		for e in entries:
			var cur_d := int(e.get("durability", 0))
			var mx_d := maxi(1, int(e.get("max_durability", 1)))
			if cur_d > 0:
				intact_entries.append(e)
				var pd: ProtectionData = e["data"]
				var dr := float(cur_d) / float(mx_d)
				var scale := 1.0 if dr >= 0.5 else (0.70 if dr >= 0.2 else 0.40)
				total_prot += maxi(1, roundi(float(pd.get_channel_protection(profile.damage_type)) * scale))
				max_pen_res = maxi(max_pen_res, pd.penetration_resistance)
				integ_mult *= maxf(0.20, 1.0 - pd.region_integrity_protection * scale)
		var lead_pd: ProtectionData = primary_entry["data"]
		var lead_slot := String(primary_entry.get("slot", lead_pd.get_normalized_slot()))
		var dur_before := int(primary_entry.get("durability", 0))
		var dur_max := int(primary_entry.get("max_durability", lead_pd.max_durability))

		if intact_entries.is_empty():
			return {
				"is_armored": true, "outcome": "broken", "armor_name": lead_pd.display_name + " (Broken)", "slot": lead_slot,
				"raw_damage": raw_damage, "absorbed_damage": 0, "residual_damage": raw_damage,
				"durability_before": 0, "durability_after": 0, "max_durability": dur_max, "durability_loss": 0,
				"penetrated": true, "injury_prevented": false,
			}

		var penetrated := profile.penetration > max_pen_res
		var absorbed := 0
		var residual := raw_damage
		var outcome := "absorbed"
		if penetrated:
			var partial_block := maxi(0, floori(float(total_prot) * 0.40))
			absorbed = mini(raw_damage - 1, partial_block) if raw_damage > 1 else 0
			residual = maxi(1, raw_damage - absorbed)
			outcome = "penetrated"
		else:
			absorbed = mini(raw_damage, total_prot)
			var unblocked := maxi(0, raw_damage - absorbed)
			var blunt_shock := 0
			if unblocked == 0 and raw_damage >= 5 and profile.blunt_trauma_ratio >= 0.25 and total_prot < raw_damage + 3:
				blunt_shock = 1
			residual = roundi(float(unblocked) * integ_mult) + blunt_shock
			if unblocked > 0 and residual <= 0:
				residual = 1
			outcome = "deflected" if residual <= 0 else "absorbed"

		# Armor durability wear (always wears when struck cleanly!)
		var wear_base := maxi(1, roundi(float(maxi(2, raw_damage)) * 0.45 * profile.armor_wear_mult))
		if penetrated:
			wear_base += 2
		var durs: Dictionary = CampaignState.run_armor_durability if CampaignState.run_active else CampaignState.equipped_armor_durability
		var lead_after := dur_before
		var lead_loss := 0
		for ie in intact_entries:
			var sl := String(ie.get("slot", ""))
			var cur_d := int(ie.get("durability", 0))
			var loss := mini(cur_d, maxi(1, wear_base))
			var after := cur_d - loss
			durs[sl] = after
			if sl == lead_slot:
				lead_after = after
				lead_loss = loss
		if not CampaignState.run_active:
			CampaignState.equipped_armor_durability = durs
		if lead_after <= 0 and dur_before > 0:
			outcome = "broken"

		return {
			"is_armored": true,
			"outcome": outcome,
			"armor_name": lead_pd.display_name,
			"slot": lead_slot,
			"raw_damage": raw_damage,
			"absorbed_damage": absorbed,
			"residual_damage": residual,
			"durability_before": dur_before,
			"durability_after": lead_after,
			"max_durability": dur_max,
			"durability_loss": lead_loss,
			"penetrated": penetrated,
			"injury_prevented": (residual <= 0 or (not penetrated and residual <= 2)),
		}

	# Non-player enemy natural armor + structure resistance (shared single source with AnatomicalHitResolver)
	if target.anatomy_state != null and target.anatomy_state.region_states.has(region_id):
		var preview := preview_enemy_region_armor(target, region_id, profile.damage_type, profile.penetration, raw_damage)
		var nat := int(preview["base_armor"])
		var eff_nat := int(preview["effective_armor"])
		var pen := bool(preview["penetrated"])
		var blocked := int(preview["absorbed_damage"])
		var struct_res := int(preview["structure_resistance"])
		var res := maxi(1, raw_damage - blocked - struct_res)
		return {
			"is_armored": nat > 0,
			"outcome": "penetrated" if (nat > 0 and pen) else ("absorbed" if blocked > 0 else "unarmored"),
			"armor_name": String(preview["armor_name"]) if nat > 0 else "Exposed",
			"slot": region_id if nat > 0 else "",
			"raw_damage": raw_damage,
			"absorbed_damage": blocked,
			"structure_resistance": struct_res,
			"residual_damage": res,
			"durability_before": int(preview["integrity"]),
			"durability_after": int(preview["integrity"]),
			"max_durability": int(preview["max_integrity"]),
			"durability_loss": 0,
			"penetrated": pen,
			"injury_prevented": false,
		}

	return {
		"is_armored": false, "outcome": "unarmored", "armor_name": "Unarmored", "slot": "",
		"raw_damage": raw_damage, "absorbed_damage": 0, "residual_damage": raw_damage,
		"durability_before": 0, "durability_after": 0, "max_durability": 0, "durability_loss": 0,
		"penetrated": false, "injury_prevented": false,
	}


static func preview_enemy_region_armor(target: Actor, region_id: String, channel: StringName, penetration: int, raw_damage: int = 10) -> Dictionary:
	if target == null or target.anatomy_state == null or not target.anatomy_state.region_states.has(region_id):
		return {"base_armor": 0, "effective_armor": 0, "penetrated": false, "absorbed_damage": 0, "structure_resistance": 0, "armor_name": "Exposed", "integrity": 0, "max_integrity": 1}
	var rs: Dictionary = target.anatomy_state.region_states[region_id]
	var nat := 0
	match String(channel):
		"cut": nat = int(rs.get("cut_armor", 0))
		"pierce": nat = int(rs.get("pierce_armor", 0))
		_: nat = int(rs.get("blunt_armor", 0))
	if String(rs.get("state", "normal")) in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"]:
		nat = maxi(0, floori(float(nat) * 0.5))
	var eff_arm := maxi(0, nat - penetration)
	var pen := (nat > 0 and penetration > nat)
	var blocked := mini(raw_damage - 1, eff_arm) if (raw_damage > 1 and eff_arm > 0) else 0
	var mat_id := String(rs.get("material_profile_id", ""))
	var s_res := 0
	if mat_id == "alloy_plating" or String(rs.get("durability_label", "")).contains("Alloy"):
		s_res = 1 if channel in [&"cut", &"pierce"] else 0
	elif mat_id == "chitin":
		s_res = 1 if channel == &"cut" else 0
	return {
		"base_armor": nat,
		"effective_armor": eff_arm,
		"penetrated": pen,
		"absorbed_damage": blocked,
		"structure_resistance": s_res,
		"armor_name": String(rs.get("display_name", region_id)) + " Plating",
		"integrity": int(rs.get("integrity", 1)),
		"max_integrity": int(rs.get("max_integrity", 1)),
	}

	return {
		"is_armored": false, "outcome": "unarmored", "armor_name": "Unarmored", "slot": "",
		"raw_damage": raw_damage, "absorbed_damage": 0, "residual_damage": raw_damage,
		"durability_before": 0, "durability_after": 0, "max_durability": 0, "durability_loss": 0,
		"penetrated": false, "injury_prevented": false,
	}


static func repair_armor_in_field(amount: int) -> Array[String]:
	var repaired: Array[String] = []
	var eq: Dictionary = CampaignState.run_equipped_protection if CampaignState.run_active else CampaignState.equipped_protection
	var durs: Dictionary = CampaignState.run_armor_durability if CampaignState.run_active else CampaignState.equipped_armor_durability
	for slot in ARMOR_SLOTS:
		var pid := String(eq.get(slot, ""))
		if pid == "":
			continue
		var pd := ContentRegistry.get_protection(StringName(pid))
		if pd == null:
			continue
		var mx := maxi(1, pd.max_durability)
		var cur := int(durs.get(slot, mx)) if durs.has(slot) else mx
		if cur < mx:
			var nval := mini(mx, cur + amount)
			durs[slot] = nval
			repaired.append("%s (%d->%d/%d)" % [pd.display_name, cur, nval, mx])
	return repaired


static func get_total_armor_weight() -> float:
	var w := 0.0
	for pd in get_player_protection_items():
		w += pd.armor_weight
	return w


static func get_total_armor_delay_pct() -> float:
	var pct := 0.0
	for pd in get_player_protection_items():
		pct += pd.delay_penalty_pct
	return pct


static func get_total_armor_flexibility_penalty() -> int:
	var pen := 0
	for pd in get_player_protection_items():
		pen += pd.flexibility_penalty
	return pen


static func get_hazard_mitigation(hazard_channel: StringName) -> Dictionary:
	match hazard_channel:
		&"spore", &"spored", &"toxin":
			if has_protection_tag(&"spore_resistance") or has_protection_tag(&"airborne_filter"):
				return {"blocked": false, "reduction_ratio": 0.6, "tag": "Respirator Filter"}
		&"electrical", &"electric":
			if has_protection_tag(&"electrical_insulation"):
				return {"blocked": false, "reduction_ratio": 0.55, "tag": "Insulated Gloves"}
		&"acid", &"corrosive", &"contact", &"thorns":
			if has_protection_tag(&"contact_barrier") or has_protection_tag(&"terrain_protection"):
				return {"blocked": false, "reduction_ratio": 0.5, "tag": "Protective Suit/Boots"}
	return {"blocked": false, "reduction_ratio": 0.0, "tag": ""}


static func get_covered_regions_summary(actor: Actor = null) -> Dictionary:
	var summary := {}
	var slots := get_player_armor_slots()
	for slot in ARMOR_SLOTS:
		if not slots.has(slot):
			continue
		var entry: Dictionary = slots[slot]
		var pd: ProtectionData = entry["data"]
		var cur := int(entry.get("durability", 0))
		var mx := int(entry.get("max_durability", 1))
		var status_str := "%s (%d/%d)" % [pd.display_name, cur, mx]
		for reg in pd.coverage_regions:
			var rkey := String(reg)
			var arr: Array = summary.get(rkey, [])
			if not arr.has(status_str):
				arr.append(status_str)
			summary[rkey] = arr
	if actor != null and actor.anatomy_state != null:
		for rid in actor.anatomy_state.region_states.keys():
			if not summary.has(rid):
				var hits := get_player_armor_for_region(rid, actor)
				if not hits.is_empty():
					var arr: Array = []
					for h in hits:
						var pd: ProtectionData = h["data"]
						arr.append("%s (%d/%d)" % [pd.display_name, int(h["durability"]), int(h["max_durability"])])
					summary[rid] = arr
	return summary
