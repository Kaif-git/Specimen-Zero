class_name FieldRecoveryService
extends Node

var event_bus: PresentationEventBus


func setup(p_bus: PresentationEventBus = null) -> void:
	event_bus = p_bus


func get_remaining_container_capacity() -> int:
	return maxi(0, CampaignState.run_specimen_container_capacity - CampaignState.run_specimen_container_used)


func recover_sample(rem: RemainsEntity, option_id: StringName) -> Dictionary:
	if rem == null or not is_instance_valid(rem):
		return {"valid": false, "turn_cost": 0, "reason": "No remains present."}
	if rem.is_contained_capsule:
		return {"valid": false, "turn_cost": 0, "reason": "Specimen is sealed alive inside containment."}

	var chosen: RecoveryOptionData = null
	for opt in rem.get_available_recovery_options():
		if opt.id == option_id or option_id == &"":
			chosen = opt
			break
	if chosen == null:
		return {"valid": false, "turn_cost": 0, "reason": "No compatible sample recoverable in current condition."}

	if chosen.capacity_cost > get_remaining_container_capacity():
		return {"valid": false, "turn_cost": 0, "reason": "Field Specimen Case full (%d/%d)." % [CampaignState.run_specimen_container_used, CampaignState.run_specimen_container_capacity]}

	# Mark option completed and seal outputs into CampaignState
	if rem.corpse_id != "":
		var world := WorldPersistenceService.get_world_state()
		var corpses: Dictionary = world.get("corpses", {})
		if corpses.has(rem.corpse_id):
			var cp: Dictionary = corpses[rem.corpse_id]
			var hres := CorpseLifecycleService.harvest_material(cp, false)
			if not bool(hres.get("ok", false)):
				return {"valid": false, "turn_cost": 0, "reason": String(hres.get("reason", "Corpse resources depleted."))}
			rem.persistent_corpse_dict = cp
			WorldPersistenceService.record_room_disturbance(String(cp.get("room_id", "")), 0.12, "Corpse harvested")
	rem.recovered_option_ids.append(String(chosen.id))
	if chosen.capacity_cost > 0:
		CampaignState.run_specimen_container_used += chosen.capacity_cost

	var gained_names: Array[String] = []
	for entry in chosen.output_items:
		var iid := String(entry.get("item_id", ""))
		var qty := int(entry.get("qty", 1))
		if iid == "archive_tablet" and CampaignState.archive_tablets.has("archive_tablet"):
			continue
		if iid != "" and qty > 0:
			CampaignState.secure_item(iid, qty)
			var it := ContentRegistry.get_item(StringName(iid))
			var iname := it.display_name if it != null else iid.replace("_", " ").capitalize()
			gained_names.append("%d %s" % [qty, iname])
			if event_bus != null:
				event_bus.emit_event(PresentationEvent.make(
					&"sample_recovered", "player", "Field Scientist", iid, iname,
					rem.state.origin_cell, rem.state.origin_cell, &"field_recovery_kit", chosen.display_name, qty
				))
				if chosen.grants_secured_sample:
					event_bus.emit_event(PresentationEvent.make(
						&"specimen_container_sealed", "player", "Field Scientist", iid, iname,
						rem.state.origin_cell, rem.state.origin_cell, &"specimen_container", "Specimen Container", qty
					))

	CampaignState.campaign_changed.emit()
	return {
		"valid": true,
		"turn_cost": chosen.turn_cost,
		"recovered": gained_names,
		"reason": "",
	}
