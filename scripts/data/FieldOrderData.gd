class_name FieldOrderData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var objective_summary: String = ""
@export var route_requirement_text: String = ""
@export var risk_label: String = "Moderate"
@export var objective_type: StringName = &"collect_items" # collect_items, collect_pair, activate_devices, disable_sources, search_room_container, search_terminals
@export var target_items: Dictionary = {} # item_id or "__bio_any__" -> required qty
@export var target_count: int = 1
@export var target_room_role: StringName = &""
@export var required_device_id: StringName = &""
@export var modifier_entity_id: StringName = &""
@export var modifier_room_roles: Array[StringName] = []
@export var reward_credits: int = 20
@export var incompatible_incident_ids: Array[StringName] = []
@export var display_order: int = 10
