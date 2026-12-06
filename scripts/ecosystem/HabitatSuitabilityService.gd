class_name HabitatSuitabilityService
extends RefCounted


static func compute_suitability(
	species_def: SpeciesEcologyData,
	room_state: Dictionary,
	hab_def: HabitatProfileData,
	ind: Dictionary = {}
) -> float:
	if species_def == null or hab_def == null:
		return 0.5
	if species_def.category == &"mechanical":
		return 1.0 # Mechanical units do not depend on biological habitat suitability

	var fungal_diff := absf(hab_def.fungal_cover - species_def.ideal_fungal_cover)
	var moist_diff := absf(hab_def.moisture_suitability - species_def.ideal_moisture)
	var shelter_diff := absf(hab_def.shelter - species_def.ideal_shelter)

	var score := 1.0 - (fungal_diff * 0.42 + moist_diff * 0.34 + shelter_diff * 0.24)

	# v1.5 Shared environmental channels feed habitat suitability directly
	var env_ch: Dictionary = room_state.get("environment_channels", {})
	if not env_ch.is_empty():
		var water_lvl := float(env_ch.get("water", 0.0))
		var elec_lvl := float(env_ch.get("electrical", 0.0))
		if species_def.category == &"fungal" and float(env_ch.get("spores", 0.0)) >= 0.60:
			score += 0.08
		if species_def.id == &"gloam_leech" and water_lvl >= 0.50:
			score += 0.12
		elif water_lvl >= 0.70 and species_def.ideal_moisture < 0.45:
			score -= 0.15
		if elec_lvl >= 0.50:
			score -= 0.12

	# Local disturbance sensitivity
	var dist := clampf(float(room_state.get("disturbance", hab_def.base_disturbance)), 0.0, 1.0)
	var dist_pen := maxf(0.0, dist - species_def.disturbance_tolerance) * 0.65
	score -= dist_pen

	# Scavengers appreciate accessible carrion/organic density
	if species_def.ecological_role == &"scavenger":
		var org_lvl := float(room_state.get("organic_matter", 0.0))
		if org_lvl >= 5.0:
			score += 0.14

	# Apply mutation ecological modifiers cleanly (data-driven!)
	for mut_id_v in (ind.get("mutation_ids", []) as Array):
		var mut := ContentRegistry.get_eco_mutation(StringName(String(mut_id_v)))
		if mut != null:
			score += mut.habitat_tolerance_bonus
			if species_def.ecological_role == &"predator" and mut.prey_attraction_bonus > 0.0:
				score += mut.prey_attraction_bonus * 0.2

	return clampf(score, 0.0, 1.0)


static func get_effective_food_need(species_def: SpeciesEcologyData, ind: Dictionary) -> float:
	if species_def == null:
		return 1.0
	var need := species_def.daily_food_need
	if String(ind.get("life_stage", "adult")) == "juvenile":
		need *= 0.65
	for mut_id_v in (ind.get("mutation_ids", []) as Array):
		var mut := ContentRegistry.get_eco_mutation(StringName(String(mut_id_v)))
		if mut != null:
			need *= mut.consumption_mult
	return maxf(0.2, need)


static func get_scavenge_mult(ind: Dictionary) -> float:
	var mult := 1.0
	for mut_id_v in (ind.get("mutation_ids", []) as Array):
		var mut := ContentRegistry.get_eco_mutation(StringName(String(mut_id_v)))
		if mut != null:
			mult *= mut.scavenge_efficiency_mult
	return mult


static func get_material_yield_mult(ind: Dictionary) -> float:
	var mult := 1.0
	for mut_id_v in (ind.get("mutation_ids", []) as Array):
		var mut := ContentRegistry.get_eco_mutation(StringName(String(mut_id_v)))
		if mut != null:
			mult *= mut.material_yield_mult
	return mult
