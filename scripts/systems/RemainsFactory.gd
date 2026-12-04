class_name RemainsFactory
extends RefCounted


static func build_remains_metadata(defeated: Actor, overkill: int = 0) -> Dictionary:
	if defeated == null or defeated.data == null:
		return {}
	var anat := defeated.anatomy_state
	var cond := "intact"
	if overkill >= 8:
		cond = "severely_damaged"
	elif overkill >= 3 or (anat != null and anat.active_conditions.size() >= 2):
		cond = "damaged"

	var preserved_organs: Array[String] = []
	var damaged_regions: Array[String] = []
	var trait_notes: Array[String] = []

	if anat != null:
		for oid in anat.organ_states.keys():
			var org: Dictionary = anat.organ_states[oid]
			if String(org.get("state", "normal")) == "normal":
				preserved_organs.append(String(org.get("display_name", oid)))
		for rid in anat.region_states.keys():
			var rs: Dictionary = anat.region_states[rid]
			if String(rs.get("state", "normal")) in ["impaired", "disabled"]:
				damaged_regions.append(String(rs.get("display_name", rid)))
		for tid in anat.applied_traits:
			var tr := ContentRegistry.get_variation_trait(StringName(tid))
			if tr != null:
				trait_notes.append(tr.display_name)

	var mass := String(defeated.data.mass_class)
	var haul_slots := 1 if mass == "light" else (2 if mass == "medium" else 3)

	return {
		"species_id": String(defeated.data.id),
		"species_name": defeated.data.display_name,
		"individual_seed": defeated.individual_seed,
		"condition": cond,
		"mass_class": mass,
		"haul_capacity_units": haul_slots,
		"preserved_organs": preserved_organs,
		"damaged_regions": damaged_regions,
		"trait_ids": anat.applied_traits.duplicate() if anat != null else [],
		"trait_names": trait_notes,
		"anatomy_snapshot": anat.to_dict() if anat != null else {},
		"behavior_trait": defeated.behavior_trait,
	}
