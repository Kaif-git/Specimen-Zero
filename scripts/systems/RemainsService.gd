class_name RemainsService
extends Node

var grid: GridService
var prop_root: Node2D
var entities_ref: Array[WorldEntity] = []
var event_bus: PresentationEventBus
var _seq: int = 0


func setup(p_grid: GridService, p_prop_root: Node2D, p_entities: Array[WorldEntity], p_bus: PresentationEventBus = null) -> void:
	grid = p_grid
	prop_root = p_prop_root
	entities_ref = p_entities
	event_bus = p_bus


func resolve_integrity(target: Actor, cause_label: String, overkill: int) -> StringName:
	if target != null and target.data.is_boss:
		return &"intact"
	var lower_c := cause_label.to_lower()
	var is_fire := lower_c.contains("fire") or lower_c.contains("thermal") or lower_c.contains("flash")
	var is_heavy := lower_c.contains("heavy") or lower_c.contains("crush") or lower_c.contains("break") or lower_c.contains("stunning")
	if is_fire and overkill >= 18:
		return &"unrecoverable"
	if is_fire or overkill >= 14:
		return &"severely_damaged"
	if is_heavy or overkill >= 6 or (target != null and target.anatomy_state != null and target.anatomy_state.active_conditions.size() >= 2):
		return &"damaged"
	return &"intact"


func create_remains_for_actor(target: Actor, cause_label: String, overkill: int) -> RemainsEntity:
	if target == null or target.data == null or grid == null:
		return null
	var prof_id := target.data.remains_profile_id
	if prof_id == &"":
		prof_id = StringName("remains_" + String(target.data.id))
	var profile := ContentRegistry.get_remains_profile(prof_id)
	if profile == null:
		return null

	_seq += 1
	var rem_data := ContentRegistry.get_entity(&"remains")
	var st := WorldEntityState.new()
	st.entity_id = "remains_%s_%03d" % [String(target.data.id), _seq]
	st.definition_id = &"remains"
	st.origin_cell = target.grid_pos
	st.spawn_order = 900 + _seq

	var integrity := resolve_integrity(target, cause_label, overkill)
	var rem := RemainsEntity.new()
	rem.z_index = 2
	rem.remains_metadata = RemainsFactory.build_remains_metadata(target, overkill)
	rem.setup_remains(rem_data, st, profile, target.data.display_name, integrity, cause_label)
	var room_id := target.assigned_room_id
	if room_id == "" and grid != null:
		var rm := grid.get_room_at(target.grid_pos)
		if rm != null:
			room_id = String(rm.id)
	if CampaignState.persistent_world_enabled and (target.individual_id != "" or WorldPersistenceService.PERSISTENT_ANNEX_ROOM_ORDER.has(room_id)):
		var cp := WorldPersistenceService.convert_actor_death_to_corpse(target, room_id, cause_label, target.grid_pos)
		rem.corpse_id = String(cp.get("corpse_id", ""))
		rem.persistent_corpse_dict = cp
	if is_instance_valid(prop_root):
		prop_root.add_child(rem)
	grid.register_entity(rem)
	entities_ref.append(rem)

	if event_bus != null:
		event_bus.emit_event(PresentationEvent.make(
			&"remains_created", "", "", rem.remains_id, target.data.display_name,
			target.grid_pos, target.grid_pos, &"defeat", cause_label, 0, integrity
		))
	return rem


func inspect_remains(rem: RemainsEntity) -> Dictionary:
	if rem == null:
		return {}
	rem.inspection_complete = true
	var opts := rem.get_available_recovery_options()
	var opt_names: Array[String] = []
	for o in opts:
		opt_names.append(o.display_name)
	var obs := rem.profile.observation_text if rem.profile != null else ""
	if rem.integrity_state == &"unrecoverable":
		obs = "Destroyed beyond usable field sampling."
	elif opts.is_empty():
		obs = "No remaining samples can be recovered from these remains."
	if event_bus != null:
		event_bus.emit_event(PresentationEvent.make(
			&"remains_inspected", "player", "Field Scientist", rem.remains_id, rem.species_name,
			rem.state.origin_cell, rem.state.origin_cell, &"inspect", "Inspect", 0, rem.integrity_state, &"",
			{"condition": rem.get_condition_label(), "options": opt_names}
		))
	return {
		"title": rem.get_display_name(),
		"condition": rem.get_condition_label(),
		"observation": (CorpseLifecycleService.format_inspection_text(rem.persistent_corpse_dict) if rem.corpse_id != "" and not rem.persistent_corpse_dict.is_empty() else obs),
		"options": opts,
		"whole_recoverable": rem.profile != null and rem.profile.whole_remains_recoverable and not rem.whole_recovered and rem.integrity_state != &"unrecoverable",
		"size_class": rem.size_class,
		"metadata": rem.remains_metadata,
	}


func spawn_persisted_corpse(cp: Dictionary, cell: Vector2i) -> RemainsEntity:
	if cp.is_empty() or grid == null:
		return null
	var sp_id := String(cp.get("species_id", "spore_crawler"))
	var prof_id := StringName("remains_" + sp_id)
	var profile := ContentRegistry.get_remains_profile(prof_id)
	if profile == null:
		profile = ContentRegistry.get_remains_profile(&"remains_spore_crawler")
	var actor_data := ContentRegistry.get_actor(StringName(sp_id))
	var sp_name := actor_data.display_name if actor_data != null else String(cp.get("species_name", sp_id.capitalize()))
	_seq += 1
	var rem_data := ContentRegistry.get_entity(&"remains")
	var st := WorldEntityState.new()
	st.entity_id = String(cp.get("corpse_id", "corpse_%03d" % _seq))
	st.definition_id = &"remains"
	st.origin_cell = cell
	st.spawn_order = 900 + _seq

	var c_stage := String(cp.get("corpse_stage", "fresh"))
	var integ: StringName = &"intact"
	if c_stage == "decomposing":
		integ = &"damaged"
	elif c_stage in ["partially_consumed", "hardened"]:
		integ = &"severely_damaged"
	elif c_stage == "decayed":
		integ = &"unrecoverable"

	var rem := RemainsEntity.new()
	rem.z_index = 2
	rem.corpse_id = String(cp.get("corpse_id", ""))
	rem.persistent_corpse_dict = cp
	if bool(cp.get("harvested_material", false)):
		for o in profile.recovery_options:
			if o != null:
				rem.recovered_option_ids.append(String(o.id))
	rem.setup_remains(rem_data, st, profile, sp_name, integ, String(cp.get("death_cause", "unknown")))
	if is_instance_valid(prop_root):
		prop_root.add_child(rem)
	grid.register_entity(rem)
	entities_ref.append(rem)
	return rem
