class_name ProtectionResolver
extends RefCounted


static func get_player_protection_items() -> Array[ProtectionData]:
	ContentRegistry.ensure_loaded()
	var list: Array[ProtectionData] = []
	var eq: Dictionary = CampaignState.run_equipped_protection if CampaignState.run_active else CampaignState.equipped_protection
	for slot in ["head", "body", "hands", "feet"]:
		var pid := String(eq.get(slot, ""))
		if pid != "":
			var pd := ContentRegistry.get_protection(StringName(pid))
			if pd != null:
				list.append(pd)
	return list


static func has_protection_tag(tag: StringName) -> bool:
	for pd in get_player_protection_items():
		if pd.protection_tags.has(tag):
			return true
	return false


static func get_region_mitigation(region_id: String) -> Dictionary:
	var flat := 0
	var integ_mult := 1.0
	var reg_sn := StringName(region_id)
	for pd in get_player_protection_items():
		if pd.coverage_regions.has(reg_sn):
			flat += pd.flat_mitigation
			integ_mult *= maxf(0.25, 1.0 - pd.region_integrity_protection)
	return {"flat": flat, "integrity_mult": integ_mult}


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


static func get_covered_regions_summary() -> Dictionary:
	var summary := {}
	for pd in get_player_protection_items():
		for reg in pd.coverage_regions:
			var rkey := String(reg)
			var arr: Array = summary.get(rkey, [])
			arr.append(pd.display_name)
			summary[rkey] = arr
	return summary
