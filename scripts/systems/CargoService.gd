class_name CargoService
extends Node

var grid: GridService
var prop_root: Node2D
var entities_ref: Array[WorldEntity] = []
var active_dragged_entity: RemainsEntity = null


func setup(p_grid: GridService, p_prop_root: Node2D, p_entities: Array[WorldEntity]) -> void:
	grid = p_grid
	prop_root = p_prop_root
	entities_ref = p_entities
	active_dragged_entity = null


func is_carrying() -> bool:
	return not CampaignState.run_carried_cargo.is_empty()


func is_dragging() -> bool:
	return is_instance_valid(active_dragged_entity) and not CampaignState.run_dragged_remains.is_empty()


func can_use_two_handed_firearm(weapon: WeaponData) -> bool:
	if weapon == null:
		return true
	if weapon.id == &"breach_shotgun" and (is_carrying() or is_dragging()):
		return false
	return true


func carry_remains(rem: RemainsEntity) -> Dictionary:
	if rem == null or not is_instance_valid(rem):
		return {"valid": false, "turn_cost": 0, "reason": "Nothing to carry."}
	if is_carrying():
		return {"valid": false, "turn_cost": 0, "reason": "Carry slot full. Drop current cargo first."}
	if not rem.is_contained_capsule and rem.size_class == &"large":
		return {"valid": false, "turn_cost": 0, "reason": "Too heavy to carry; drag instead."}

	var cargo_dict := {
		"cargo_kind": "live_capture" if rem.is_contained_capsule else "whole_remains",
		"species_id": String(rem.species_id),
		"display_name": rem.get_display_name(),
		"integrity": String(rem.integrity_state),
		"whole_outputs": rem.profile.whole_remains_outputs.duplicate(true) if rem.profile != null else [],
		"live_capture_data": rem.live_capture_data.duplicate(true),
	}
	CampaignState.run_carried_cargo = cargo_dict
	rem.whole_recovered = true
	grid.unregister_entity(rem)
	entities_ref.erase(rem)
	rem.queue_free()
	CampaignState.cargo_changed.emit()
	CampaignState.campaign_changed.emit()
	return {"valid": true, "turn_cost": 1, "cargo": cargo_dict}


func start_drag_remains(rem: RemainsEntity) -> Dictionary:
	if rem == null or not is_instance_valid(rem):
		return {"valid": false, "turn_cost": 0, "reason": "Nothing to drag."}
	if is_dragging():
		release_dragged_remains()
		return {"valid": true, "turn_cost": 0, "released": true}
	active_dragged_entity = rem
	CampaignState.run_dragged_remains = {
		"cargo_kind": "whole_remains",
		"species_id": String(rem.species_id),
		"display_name": rem.get_display_name(),
		"integrity": String(rem.integrity_state),
		"whole_outputs": rem.profile.whole_remains_outputs.duplicate(true) if rem.profile != null else [],
	}
	CampaignState.cargo_changed.emit()
	return {"valid": true, "turn_cost": 0, "released": false}


func release_dragged_remains() -> void:
	active_dragged_entity = null
	CampaignState.run_dragged_remains = {}
	CampaignState.cargo_changed.emit()


func on_player_moved(old_player_pos: Vector2i) -> void:
	if not is_instance_valid(active_dragged_entity) or grid == null:
		return
	if grid.is_terrain_and_props_walkable(old_player_pos):
		grid.move_entity(active_dragged_entity, old_player_pos)
		active_dragged_entity.sync_visual_position()


func drop_carried_cargo(drop_cell: Vector2i) -> Dictionary:
	if not is_carrying():
		return {"valid": false, "reason": "Not carrying cargo."}
	var cargo := CampaignState.run_carried_cargo.duplicate(true)
	var sp_id := StringName(cargo.get("species_id", "spore_crawler"))
	var kind := String(cargo.get("cargo_kind", "whole_remains"))
	var st := WorldEntityState.new()
	st.entity_id = "dropped_cargo_%d" % Time.get_ticks_msec()
	st.origin_cell = grid.nearest_free_cell(drop_cell)
	var rem := RemainsEntity.new()
	rem.z_index = 2
	if kind == "live_capture":
		st.definition_id = &"capture_capsule"
		rem.is_contained_capsule = true
		rem.species_id = sp_id
		rem.species_name = String(cargo.get("display_name", "Specimen")).replace("Contained ", "")
		rem.live_capture_data = cargo.get("live_capture_data", {}).duplicate(true)
		rem.setup(ContentRegistry.get_entity(&"capture_capsule"), st)
	else:
		st.definition_id = &"remains"
		var prof := ContentRegistry.get_remains_profile(StringName("remains_" + String(sp_id)))
		rem.setup_remains(ContentRegistry.get_entity(&"remains"), st, prof, String(cargo.get("display_name", "Remains")).replace(" Remains", ""), StringName(cargo.get("integrity", "intact")), "carried")
	if is_instance_valid(prop_root):
		prop_root.add_child(rem)
	grid.register_entity(rem)
	entities_ref.append(rem)
	CampaignState.run_carried_cargo = {}
	CampaignState.cargo_changed.emit()
	CampaignState.campaign_changed.emit()
	return {"valid": true, "turn_cost": 0}
