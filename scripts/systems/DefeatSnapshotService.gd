class_name DefeatSnapshotService
extends RefCounted

## Captures complete, serializable post-defeat anatomical & mutation snapshots
## so defeated enemies can be inspected safely after actor cleanup and save/load.


static func capture_defeat_snapshot(target: Actor, killer_id: String, cause_label: String, global_tick: int) -> Dictionary:
	if target == null or target.data == null:
		return {}

	var anat_dict := target.anatomy_state.to_dict() if target.anatomy_state != null else {}
	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(target)
	var traits_detail: Array[Dictionary] = []
	if target.anatomy_state != null:
		for tid in target.anatomy_state.applied_traits:
			var tr := ContentRegistry.get_variation_trait(StringName(tid))
			traits_detail.append({
				"id": tid,
				"display_name": tr.display_name if tr != null else tid,
				"clue_text": tr.clue_text if tr != null else "",
				"target_region": String(tr.target_region_id) if tr != null else "",
				"kind": "individual_variation",
			})

	var injured_zones: Array[Dictionary] = []
	if target.anatomy_state != null:
		for rid in target.anatomy_state.region_states.keys():
			var rs: Dictionary = target.anatomy_state.region_states[rid]
			var st := String(rs.get("state", "normal"))
			if st != "normal" or int(rs.get("integrity", 0)) < int(rs.get("max_integrity", 0)):
				injured_zones.append({
					"id": rid,
					"name": String(rs.get("display_name", rid)),
					"state": st,
					"integrity": int(rs.get("integrity", 0)),
					"max_integrity": int(rs.get("max_integrity", 1)),
				})

	var anat_def := ContentRegistry.get_anatomy(target.anatomy_state.definition_id) if target.anatomy_state != null else null
	var status_insts := InjuryStatusService.get_all_active_status_instances(target, global_tick)
	var snap := {
		"entity_id": target.entity_id,
		"species_id": String(target.data.id),
		"display_name": target.data.display_name,
		"anatomy_id": String(target.anatomy_state.definition_id) if target.anatomy_state != null else String(target.data.anatomy_id),
		"survival_mode": String(anat_def.survival_mode) if anat_def != null else "vital_organ_or_pool",
		"integrity_unit_label": anat_def.integrity_unit_label if (anat_def != null and anat_def.integrity_unit_label != "") else "Integrity",
		"defeat_cause": target.anatomy_state.defeat_cause if (target.anatomy_state != null and target.anatomy_state.defeat_cause != "") else cause_label,
		"causal_defeat_nodes": target.anatomy_state.causal_defeat_nodes.duplicate() if target.anatomy_state != null else [],
		"individual_seed": target.individual_seed,
		"behavior_trait": target.behavior_trait,
		"killed_by": killer_id,
		"cause_label": cause_label,
		"defeated_tick": global_tick,
		"max_hp": target.max_hp,
		"anatomy_dict": anat_dict,
		"traits": traits_detail,
		"injured_zones": injured_zones,
		"bleed_state": target.bleed_state.duplicate(),
		"status_effects": target.status_effects.duplicate(true),
		"status_instances": status_insts,
		"final_capabilities": caps,
		"action_history": target.action_history.duplicate(true),
	}
	CampaignState.run_defeat_snapshots[target.entity_id] = snap
	return snap


static func get_snapshot(entity_id: String) -> Dictionary:
	return CampaignState.run_defeat_snapshots.get(entity_id, {})


static func get_snapshot_for_species_fallback(species_name: String) -> Dictionary:
	for k in CampaignState.run_defeat_snapshots.keys():
		var s: Dictionary = CampaignState.run_defeat_snapshots[k]
		if String(s.get("display_name", "")) == species_name:
			return s
	return {}
