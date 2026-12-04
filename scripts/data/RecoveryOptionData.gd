class_name RecoveryOptionData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var output_items: Array[Dictionary] = [] # [{"item_id": "fungal_tissue", "qty": 1}]
@export var required_tool_id: StringName = &"field_recovery_kit"
@export var allowed_integrity_states: Array[StringName] = [&"intact", &"damaged"]
@export var turn_cost: int = 1
@export var capacity_cost: int = 1
@export var grants_secured_sample: bool = true
@export var observation_key: String = ""
