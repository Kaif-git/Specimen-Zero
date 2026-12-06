class_name RemainsEntity
extends WorldEntity

var remains_id: String = ""
var species_id: StringName = &""
var species_name: String = ""
var integrity_state: StringName = &"intact" # intact, damaged, severely_damaged, unrecoverable
var cause_of_defeat: String = "combat"
var size_class: StringName = &"small"
var profile: RemainsProfileData
var recovered_option_ids: Array[String] = []
var whole_recovered: bool = false
var inspection_complete: bool = false
var is_contained_capsule: bool = false
var live_capture_data: Dictionary = {}
var remains_metadata: Dictionary = {}
var corpse_id: String = ""
var persistent_corpse_dict: Dictionary = {}


func setup_remains(p_data: WorldEntityData, p_state: WorldEntityState, p_profile: RemainsProfileData, p_species_name: String, p_integrity: StringName, p_cause: String) -> void:
	profile = p_profile
	species_id = p_profile.source_enemy_id if p_profile != null else &"unknown"
	species_name = p_species_name
	integrity_state = p_integrity
	cause_of_defeat = p_cause
	size_class = p_profile.size_class if p_profile != null else &"small"
	remains_id = p_state.entity_id
	setup(p_data, p_state)


func get_display_name() -> String:
	if is_contained_capsule:
		return "Contained %s" % species_name
	return "%s Remains" % species_name


func get_condition_label() -> String:
	match integrity_state:
		&"intact":
			return "Good condition"
		&"damaged":
			return "Damaged"
		&"severely_damaged":
			return "Poor recovery condition"
		&"unrecoverable":
			return "Unrecoverable"
	return "Unknown"


func get_state_summary() -> String:
	if is_contained_capsule:
		return "Sealed Live Containment (%s)" % species_name
	return "%s | Size: %s" % [get_condition_label(), String(size_class).capitalize()]


func get_available_recovery_options() -> Array[RecoveryOptionData]:
	var out: Array[RecoveryOptionData] = []
	if is_contained_capsule or profile == null:
		return out
	for opt: RecoveryOptionData in profile.recovery_options:
		if opt == null:
			continue
		if recovered_option_ids.has(String(opt.id)):
			continue
		if opt.allowed_integrity_states.has(integrity_state):
			out.append(opt)
	return out


func get_available_interactions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_contained_capsule:
		out.append({"verb": &"carry_cargo", "label": "Carry Capsule", "turn_cost": 1})
		return out
	out.append({"verb": &"inspect_remains", "label": "Inspect Remains", "turn_cost": 0})
	for opt in get_available_recovery_options():
		out.append({
			"verb": &"recover_sample",
			"option_id": String(opt.id),
			"label": opt.display_name,
			"turn_cost": opt.turn_cost,
		})
	if profile != null and profile.whole_remains_recoverable and not whole_recovered and integrity_state != &"unrecoverable":
		if size_class == &"large":
			out.append({"verb": &"drag_cargo", "label": "Drag Whole Remains", "turn_cost": 0})
		else:
			out.append({"verb": &"carry_cargo", "label": "Carry Whole Remains", "turn_cost": 1})
	return out


func update_visual() -> void:
	if not is_instance_valid(sprite):
		return
	if is_contained_capsule:
		sprite.texture = AssetRegistry.resolve_texture("capture_capsule_occupied")
	elif profile != null and profile.remains_sprite_id != "":
		sprite.texture = AssetRegistry.resolve_texture(profile.remains_sprite_id)
	else:
		sprite.texture = AssetRegistry.resolve_texture("remains_bio")
	if integrity_state == &"unrecoverable":
		sprite.modulate = Color(0.45, 0.42, 0.42, 0.85)
	else:
		sprite.modulate = Color.WHITE
