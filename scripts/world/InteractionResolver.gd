class_name InteractionResolver
extends Node

signal entity_state_changed(entity_id: String, state: WorldEntityState)
signal log_message(msg: String)
signal readable_opened(title: String, body: String)
signal vendor_opened(vendor_entity: WorldEntity)
signal interaction_resolved(target: WorldEntity, verb: StringName)
signal remains_inspected_ui(rem: RemainsEntity, summary: Dictionary)

var grid: GridService
var hazard_system: HazardSystem
var remains_service: RemainsService
var field_recovery_service: FieldRecoveryService
var cargo_service: CargoService


func setup(p_grid: GridService, p_hazards: HazardSystem, p_remains: RemainsService = null, p_recovery: FieldRecoveryService = null, p_cargo: CargoService = null) -> void:
	grid = p_grid
	hazard_system = p_hazards
	remains_service = p_remains
	field_recovery_service = p_recovery
	cargo_service = p_cargo


func resolve_interaction(player: Actor, target: WorldEntity, verb: StringName) -> Dictionary:
	if target == null or not is_instance_valid(target):
		return {"valid": false, "turn_cost": 0, "reason": "No valid target."}

	CampaignState.record_entity_discovered(String(target.data.id))

	match verb:
		&"inspect":
			if target is RemainsEntity and remains_service != null:
				var info := remains_service.inspect_remains(target as RemainsEntity)
				remains_inspected_ui.emit(target as RemainsEntity, info)
			return {"valid": true, "turn_cost": 0, "reason": ""}

		&"inspect_remains":
			if target is RemainsEntity and remains_service != null:
				var info := remains_service.inspect_remains(target as RemainsEntity)
				remains_inspected_ui.emit(target as RemainsEntity, info)
				return {"valid": true, "turn_cost": 0, "reason": ""}
			return {"valid": false, "turn_cost": 0, "reason": "No remains to inspect."}

		&"recover_sample":
			if target is RemainsEntity and field_recovery_service != null:
				var opt_id := StringName(target.state.custom_meta.get("pending_option_id", ""))
				var rec := field_recovery_service.recover_sample(target as RemainsEntity, opt_id)
				if bool(rec.get("valid", false)):
					entity_state_changed.emit(target.state.entity_id, target.state)
				return rec
			return {"valid": false, "turn_cost": 0, "reason": "Cannot recover sample."}

		&"carry_cargo":
			if target is RemainsEntity and cargo_service != null:
				var cres := cargo_service.carry_remains(target as RemainsEntity)
				if bool(cres.get("valid", false)):
					log_message.emit("Picked up %s into carry slot (unsecured cargo)." % target.get_display_name())
				return cres
			return {"valid": false, "turn_cost": 0, "reason": "Cannot carry."}

		&"drag_cargo":
			if target is RemainsEntity and cargo_service != null:
				var dres := cargo_service.start_drag_remains(target as RemainsEntity)
				if bool(dres.get("valid", false)):
					if bool(dres.get("released", false)):
						log_message.emit("Released %s." % target.get_display_name())
					else:
						log_message.emit("Attached %s for dragging (moves behind you each step)." % target.get_display_name())
				return dres
			return {"valid": false, "turn_cost": 0, "reason": "Cannot drag."}

		&"read":
			if target.data.knowledge_note_id != "":
				CampaignState.record_knowledge_note(target.data.knowledge_note_id)
			readable_opened.emit(target.data.readable_title, target.data.readable_text)
			log_message.emit("Read %s." % target.get_display_name())
			interaction_resolved.emit(target, &"read")
			return {"valid": true, "turn_cost": 0, "reason": ""}

		&"purchase":
			# Check room safety: no active hostile in same room or adjacent
			var room := grid.get_room_at(player.grid_pos)
			if room != null and not room.is_safe_room:
				return {"valid": false, "turn_cost": 0, "reason": "Requisition locked while area is unsecured."}
			vendor_opened.emit(target)
			return {"valid": true, "turn_cost": 0, "reason": ""}

		&"open":
			if not target.data.interaction_ids.has(&"open") or target.state.is_open:
				return {"valid": false, "turn_cost": 0, "reason": "Cannot open."}
			target.state.is_open = true
			if target.data.on_destroy_gas_id != &"" and hazard_system != null and hazard_system.env != null:
				hazard_system.env.spawn_gas_burst(target.state.origin_cell, target.data.on_destroy_gas_id, maxi(1, target.data.max_radius), 2, target.state.entity_id)
				hazard_system.env.sync_visuals()
				log_message.emit("Opened %s valve, venting %s." % [target.get_display_name(), String(target.data.on_destroy_gas_id).replace("_", " ")])
			else:
				log_message.emit("Opened %s." % target.get_display_name())
			target.update_visual()
			entity_state_changed.emit(target.state.entity_id, target.state)
			return {"valid": true, "turn_cost": 1, "reason": ""}

		&"close":
			if not target.data.interaction_ids.has(&"close") or not target.state.is_open:
				return {"valid": false, "turn_cost": 0, "reason": "Cannot close."}
			for c in target.get_occupied_cells():
				if grid.get_actor_at(c) != null:
					return {"valid": false, "turn_cost": 0, "reason": "Doorway occupied."}
			target.state.is_open = false
			target.update_visual()
			entity_state_changed.emit(target.state.entity_id, target.state)
			log_message.emit("Closed %s." % target.get_display_name())
			return {"valid": true, "turn_cost": 1, "reason": ""}

		&"search":
			if not target.data.interaction_ids.has(&"search") or target.state.is_searched:
				return {"valid": false, "turn_cost": 0, "reason": "Already searched."}
			target.state.is_searched = true
			var gained_parts: Array[String] = []
			for item_entry in target.state.contained_items:
				var iid := String(item_entry.get("item_id", ""))
				var qty := int(item_entry.get("qty", 1))
				CampaignState.secure_item(iid, qty)
				gained_parts.append("%d %s" % [qty, _resolve_display_name(iid)])
			target.state.contained_items.clear()
			var extra_note := String(target.state.custom_meta.get("note_id", ""))
			if extra_note != "":
				CampaignState.record_knowledge_note(extra_note)
				gained_parts.append("Research Note")

			# Data-driven state transition: any container marked makes_pushable_on_empty becomes pushable
			if target.data.makes_pushable_on_empty:
				target.state.is_pushable_runtime = true
				log_message.emit("Searched %s: emptied and light enough to push." % target.get_display_name())
			elif gained_parts.is_empty():
				log_message.emit("Searched %s: nothing useful inside." % target.get_display_name())
			else:
				log_message.emit("Searched %s: found %s." % [target.get_display_name(), ", ".join(gained_parts)])

			target.update_visual()
			entity_state_changed.emit(target.state.entity_id, target.state)
			interaction_resolved.emit(target, &"search")
			return {"valid": true, "turn_cost": 1, "reason": ""}

		&"disable":
			if not target.data.interaction_ids.has(&"disable") or not target.state.is_active:
				return {"valid": false, "turn_cost": 0, "reason": "Already disabled."}
			target.state.is_active = false
			if not target.state.linked_hazard_cells.is_empty():
				hazard_system.disable_cells(target.state.linked_hazard_cells)
				log_message.emit("Disabled %s. Electrical floor hazards offline." % target.get_display_name())
			else:
				log_message.emit("Closed/disabled %s." % target.get_display_name())
			target.update_visual()
			entity_state_changed.emit(target.state.entity_id, target.state)
			interaction_resolved.emit(target, &"disable")
			return {"valid": true, "turn_cost": 1, "reason": ""}

		&"enable":
			if target.state.is_active:
				return {"valid": false, "turn_cost": 0, "reason": "Already active."}
			target.state.is_active = true
			if not target.state.linked_hazard_cells.is_empty() and hazard_system.has_method("enable_cells"):
				hazard_system.enable_cells(target.state.linked_hazard_cells)
			target.update_visual()
			entity_state_changed.emit(target.state.entity_id, target.state)
			interaction_resolved.emit(target, &"enable")
			log_message.emit("Enabled %s." % target.get_display_name())
			return {"valid": true, "turn_cost": 1, "reason": ""}

		&"push":
			if not target.is_pushable():
				return {"valid": false, "turn_cost": 0, "reason": "That object cannot be pushed."}
			# Find cardinal push direction away from player relative to closest occupied cell
			var push_dir := _compute_push_dir(player.grid_pos, target)
			if absi(push_dir.x) + absi(push_dir.y) != 1:
				return {"valid": false, "turn_cost": 0, "reason": "Must stand cardinally adjacent to push."}
			var new_origin := target.state.origin_cell + push_dir
			# Validate full footprint of multi-cell entities (WP7)
			for dest_cell in target.get_cells_at_origin(new_origin):
				if not grid.is_walkable(dest_cell, null, target):
					return {"valid": false, "turn_cost": 0, "reason": "Destination blocked."}
			grid.move_entity(target, new_origin)
			# Slippery Ice: slide 1 extra cell if all landed cells include ice and extra cell is walkable
			if hazard_system != null and hazard_system.env != null:
				var on_ice := false
				for dc in target.get_occupied_cells():
					var cf := hazard_system.env.get_cell(dc)
					if cf != null and cf.surface_state == &"ice":
						on_ice = true
						break
				if on_ice:
					var slide_origin := new_origin + push_dir
					var can_slide := true
					for sc in target.get_cells_at_origin(slide_origin):
						if not grid.is_walkable(sc, null, target):
							can_slide = false
							break
					if can_slide:
						grid.move_entity(target, slide_origin)
			target.sync_visual_position()
			entity_state_changed.emit(target.state.entity_id, target.state)
			log_message.emit("Pushed %s." % target.get_display_name())
			return {"valid": true, "turn_cost": 1, "reason": ""}

		&"collect":
			if not target.data.interaction_ids.has(&"collect") or target.state.is_collected:
				return {"valid": false, "turn_cost": 0, "reason": "Nothing to collect."}
			target.state.is_collected = true
			var parts: Array[String] = []
			for entry in target.state.contained_items:
				var iid := String(entry.get("item_id", ""))
				var qty := int(entry.get("qty", 1))
				CampaignState.secure_item(iid, qty)
				parts.append("%d %s" % [qty, _resolve_display_name(iid)])
			grid.unregister_entity(target)
			entity_state_changed.emit(target.state.entity_id, target.state)
			target.queue_free()
			log_message.emit("Collected %s." % ", ".join(parts))
			return {"valid": true, "turn_cost": 1, "reason": ""}

		&"use":
			if target.data.entity_type == &"exit":
				if not target.state.is_open:
					return {"valid": false, "turn_cost": 0, "reason": "Extraction Lift locked until Rooted Custodian is defeated."}
				log_message.emit("Activated Extraction Lift. Returning to Headquarters.")
				return {"valid": true, "turn_cost": 1, "extracted": true, "reason": ""}
			return {"valid": false, "turn_cost": 0, "reason": "Cannot use."}

	return {"valid": false, "turn_cost": 0, "reason": "Unsupported action."}


func _compute_push_dir(player_pos: Vector2i, target: WorldEntity) -> Vector2i:
	var best_cell := target.state.origin_cell
	var best_d := 9999
	for c in target.get_occupied_cells():
		var d := GridService.manhattan(player_pos, c)
		if d < best_d:
			best_d = d
			best_cell = c
	if best_d != 1:
		return Vector2i.ZERO
	return best_cell - player_pos


func _resolve_display_name(iid: String) -> String:
	if iid == "credits":
		return "Credits"
	if iid == "light_round":
		return "Light Rounds"
	if iid == "shotgun_shell":
		return "Shotgun Shells"
	var item := ContentRegistry.get_item(StringName(iid))
	if item != null:
		return item.display_name
	var w := ContentRegistry.get_weapon(StringName(iid))
	if w != null:
		return w.display_name
	var m := ContentRegistry.get_medical_item(StringName(iid))
	if m != null:
		return m.display_name
	return iid
