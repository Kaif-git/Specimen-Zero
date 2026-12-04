class_name DungeonTopologyData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var mandatory_roles: Array[StringName] = []
@export var branch_a_roles: Array[StringName] = [] # Biological Route
@export var branch_b_roles: Array[StringName] = [] # Mechanical Route
@export var optional_roles: Array[StringName] = []
@export var edges: Array[Dictionary] = [] # {"from_role": StringName, "to_role": StringName, "from_side": StringName, "to_side": StringName, "branch": String, "optional": bool, "has_door": bool}
@export var room_count_min: int = 12
@export var room_count_max: int = 14
@export var compatible_incident_ids: Array[StringName] = []
@export var compatible_order_ids: Array[StringName] = []
@export var display_order: int = 10
