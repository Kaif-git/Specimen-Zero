class_name MutationResolver
extends RefCounted

## Phase 1 & 3: Data-driven mutation resolver.
## Applies EcosystemMutationData / VariationTraitData onto entity AnatomyState,
## tolerances, and capabilities without species-specific branches, and formats
## transparent inspection data (observed effects + uncertainty).


static func apply_mutation_to_actor(actor: Actor, mutation_id: StringName) -> void:
	if actor == null or actor.anatomy_state == null or mutation_id == &"":
		return
	ContentRegistry.ensure_loaded()
	var mid := String(mutation_id)
	if not actor.ecosystem_mutation_ids.has(mid):
		actor.ecosystem_mutation_ids.append(mid)
	if not actor.anatomy_state.installed_modifications.has(mid):
		actor.anatomy_state.installed_modifications.append(mid)

	var mut := ContentRegistry.get_eco_mutation(mutation_id)
	if mut == null:
		return
	# Apply structural bonuses purely from mutation definition fields
	var targets := mut.affected_structures
	for rid in actor.anatomy_state.region_states.keys():
		var rs: Dictionary = actor.anatomy_state.region_states[rid]
		var applies := targets.is_empty() or targets.has(StringName(rid)) or targets.has(StringName(String(rs.get("structural_group", ""))))
		if not applies:
			continue
		if mut.integrity_bonus != 0:
			var mx := int(rs.get("max_integrity", 20))
			var cur := int(rs.get("integrity", mx))
			rs["max_integrity"] = maxi(1, mx + mut.integrity_bonus)
			rs["integrity"] = maxi(1, cur + mut.integrity_bonus)
		if mut.armor_bonus != 0:
			rs["cut_armor"] = int(rs.get("cut_armor", 0)) + mut.armor_bonus
			rs["pierce_armor"] = int(rs.get("pierce_armor", 0)) + mut.armor_bonus
			rs["blunt_armor"] = int(rs.get("blunt_armor", 0)) + mut.armor_bonus
	if mut.variation_trait_id != &"":
		var vt := ContentRegistry.get_variation_trait(mut.variation_trait_id)
		if vt != null and not actor.anatomy_state.applied_traits.has(String(vt.id)):
			actor.anatomy_state.applied_traits.append(String(vt.id))


static func get_capability_modifiers(actor: Actor) -> Dictionary:
	var out := {"sight_range_delta": 0, "melee_force_delta": 0.0, "movement_delay_delta": 0.0}
	if actor == null:
		return out
	ContentRegistry.ensure_loaded()
	for mid in actor.ecosystem_mutation_ids:
		var mut := ContentRegistry.get_eco_mutation(StringName(mid))
		if mut == null:
			continue
		out["sight_range_delta"] = int(out["sight_range_delta"]) + int(mut.capability_mods.get("sight_range_delta", 0))
		out["melee_force_delta"] = float(out["melee_force_delta"]) + float(mut.capability_mods.get("melee_force_mult", 0.0))
		out["movement_delay_delta"] = float(out["movement_delay_delta"]) + float(mut.capability_mods.get("movement_delay_mult", 0.0))
		if mut.id == &"mut_expanded_sensory" and out["sight_range_delta"] == 0:
			out["sight_range_delta"] = int(out["sight_range_delta"]) + 1
	return out


static func get_exposure_resistance_bonus(actor: Actor, channel: StringName) -> float:
	if actor == null:
		return 0.0
	ContentRegistry.ensure_loaded()
	var total := 0.0
	var ch := String(channel)
	for mid in actor.ecosystem_mutation_ids:
		var mut := ContentRegistry.get_eco_mutation(StringName(mid))
		if mut == null:
			continue
		total += float(mut.exposure_resistance_mods.get(ch, 0.0))
		if mut.resilience_bonus > 0.0 and mut.exposure_resistance_mods.is_empty():
			total += mut.resilience_bonus * 0.5
	return clampf(total, -0.5, 0.75)


static func describe_actor_mutations(actor: Actor) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if actor == null:
		return entries
	ContentRegistry.ensure_loaded()
	var disc_tier := actor.anatomy_state.discovery_tier if actor.anatomy_state != null else "uninspected"
	var state_label := "Researched" if disc_tier == "studied" else ("Observed" if disc_tier in ["observed", "characterized"] else "Suspected")

	for mid in actor.ecosystem_mutation_ids:
		var mut := ContentRegistry.get_eco_mutation(StringName(mid))
		if mut == null:
			entries.append({
				"id": mid, "display_name": mid.capitalize(), "discovery_state": state_label,
				"observed": ["Anatomical anomaly detected."], "unknown": ["Full biochemical scope unknown."],
			})
			continue
		var obs: Array[String] = []
		if not mut.affected_structures.is_empty():
			obs.append("Alters structure(s): %s." % ", ".join(mut.affected_structures))
		if mut.integrity_bonus != 0:
			obs.append("Structure integrity %+d." % mut.integrity_bonus)
		if mut.armor_bonus != 0:
			obs.append("Natural plating armor %+d against direct strikes." % mut.armor_bonus)
		for ck in mut.capability_mods.keys():
			obs.append("%s modified by %s." % [String(ck).replace("_", " ").capitalize(), str(mut.capability_mods[ck])])
		for rk in mut.exposure_resistance_mods.keys():
			obs.append("%s resistance %+d%%." % [String(rk).capitalize(), roundi(float(mut.exposure_resistance_mods[rk]) * 100.0)])
		if mut.resilience_bonus > 0.0 and mut.armor_bonus == 0:
			obs.append("Environmental resilience +%d%%." % roundi(mut.resilience_bonus * 100.0))
		if mut.consumption_mult != 1.0:
			obs.append("Metabolic consumption %.2fx." % mut.consumption_mult)
		if mut.survival_or_behavior_note != "":
			obs.append(mut.survival_or_behavior_note)
		if obs.is_empty() and mut.description != "":
			obs.append(mut.description)
		var unk: Array[String] = mut.unknown_aspects.duplicate() if disc_tier != "studied" else []
		entries.append({
			"id": String(mut.id),
			"display_name": mut.display_name,
			"discovery_state": state_label,
			"observed": obs,
			"unknown": unk,
		})
	return entries
