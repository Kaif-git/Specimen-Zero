class_name CaptureService
extends Node

var grid: GridService
var prop_root: Node2D
var entities_ref: Array[WorldEntity] = []
var event_bus: PresentationEventBus


func setup(p_grid: GridService, p_prop_root: Node2D, p_entities: Array[WorldEntity], p_bus: PresentationEventBus = null) -> void:
	grid = p_grid
	prop_root = p_prop_root
	entities_ref = p_entities
	event_bus = p_bus


func validate_stasis_target(player: Actor, target_pos: Vector2i, vis_cells: Dictionary) -> Dictionary:
	var charges := int(CampaignState.run_capture_tools.get("field_stasis_net", 0))
	if charges <= 0:
		return {"valid": false, "reason": "No Field Stasis Net charges remaining."}
	var dist := GridService.manhattan(player.grid_pos, target_pos)
	if dist <= 0 or dist > 3:
		return {"valid": false, "reason": "Out of range (%d/3)." % dist}
	if not vis_cells.is_empty() and not vis_cells.has(target_pos):
		return {"valid": false, "reason": "Target not visible."}
	if not grid.has_line_of_sight(player.grid_pos, target_pos, true):
		return {"valid": false, "reason": "Line of sight blocked."}
	var target := grid.get_actor_at(target_pos)
	if target == null or target.is_player or target.is_dead:
		return {"valid": false, "reason": "No creature at target tile."}
	if not target.data.capture_eligible or target.data.is_boss:
		return {"valid": false, "reason": "Target cannot be captured."}
	if target.has_status("disabled"):
		return {"valid": false, "reason": "Target already disabled."}
	return {"valid": true, "reason": "", "target": target}


func apply_stasis_net(player: Actor, target_pos: Vector2i, vis_cells: Dictionary) -> Dictionary:
	var val := validate_stasis_target(player, target_pos, vis_cells)
	if not bool(val.get("valid", false)):
		return {"valid": false, "turn_cost": 0, "reason": String(val.get("reason", "Invalid target."))}
	var target: Actor = val["target"]
	CampaignState.run_capture_tools["field_stasis_net"] = int(CampaignState.run_capture_tools.get("field_stasis_net", 0)) - 1
	target.apply_status("disabled", 3)
	target.pending_telegraph.clear()
	target.ai_state = "disabled"
	target.intent_text = "Stasis Disabled (Containable)"
	target.flash_hit(Color(0.32, 0.92, 1.0))
	CampaignState.campaign_changed.emit()
	return {"valid": true, "turn_cost": 1, "target": target}


func contain_disabled_actor(player: Actor, target: Actor) -> Dictionary:
	if target == null or not is_instance_valid(target) or target.is_dead or target.is_player:
		return {"valid": false, "turn_cost": 0, "reason": "No valid target."}
	if GridService.manhattan(player.grid_pos, target.grid_pos) != 1:
		return {"valid": false, "turn_cost": 0, "reason": "Must stand adjacent to contain."}
	if not target.data.capture_eligible:
		return {"valid": false, "turn_cost": 0, "reason": "Target cannot be captured."}
	if not target.has_status("disabled"):
		return {"valid": false, "turn_cost": 0, "reason": "Target must be disabled first."}
	var caps := int(CampaignState.run_capture_tools.get("containment_capsule", 0))
	if caps <= 0:
		return {"valid": false, "turn_cost": 0, "reason": "No compatible container available."}
	if not CampaignState.run_carried_cargo.is_empty():
		return {"valid": false, "turn_cost": 0, "reason": "Cargo slot occupied. Drop carried cargo first."}

	CampaignState.run_capture_tools["containment_capsule"] = caps - 1
	var pos := target.grid_pos
	var sp_id := target.data.id
	var sp_name := target.data.display_name

	target.is_dead = true
	target.pending_telegraph.clear()
	grid.unregister_actor(target)
	target.queue_free()

	# Spawn visible sealed containment capsule at tile and offer carry or immediate carry
	var cap_data := ContentRegistry.get_entity(&"capture_capsule")
	var st := WorldEntityState.new()
	st.entity_id = "capsule_%s_%d" % [String(sp_id), Time.get_ticks_msec()]
	st.definition_id = &"capture_capsule"
	st.origin_cell = pos
	var rem := RemainsEntity.new()
	rem.z_index = 2
	rem.is_contained_capsule = true
	rem.species_id = sp_id
	rem.species_name = sp_name
	rem.live_capture_data = {"species_id": String(sp_id), "display_name": sp_name}
	rem.setup(cap_data, st)
	if is_instance_valid(prop_root):
		prop_root.add_child(rem)
	grid.register_entity(rem)
	entities_ref.append(rem)

	if event_bus != null:
		event_bus.emit_event(PresentationEvent.make(
			&"specimen_captured", "player", "Field Scientist", st.entity_id, sp_name,
			player.grid_pos, pos, &"containment_capsule", "Containment Capsule", 1
		))
	CampaignState.campaign_changed.emit()
	return {"valid": true, "turn_cost": 1, "capsule": rem}
