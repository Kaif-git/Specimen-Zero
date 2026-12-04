class_name FacilityIncidentData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var briefing_description: String = ""
@export var room_event_notice: String = ""
@export var countermeasure_hint: String = ""
@export var allowed_room_roles: Array[StringName] = []
@export var required_marker_tag: StringName = &"" # "spore_vent", "electric", "coolant", "volatile", "security", ""
@export var effect_kind: StringName = &"none" # "spore_bloom", "power_fluctuation", "coolant_leak", "volatile_vapour", "security_lockdown", "none"
@export var affected_room_min: int = 1
@export var affected_room_max: int = 2
@export var incompatible_order_ids: Array[StringName] = []
@export var highlight_key: String = ""
