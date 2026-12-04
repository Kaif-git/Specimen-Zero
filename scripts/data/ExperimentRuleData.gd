class_name ExperimentRuleData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var inputs: Dictionary = {} # item_id -> required qty
@export var input_a_tags: Array[StringName] = []
@export var input_b_tags: Array[StringName] = []
@export var forbidden_tags: Array[StringName] = []
@export var required_protocol_id: StringName = &"standard_assay"
@export var required_equipment_id: StringName = &"standard_mixing_station"
@export var prerequisite_research_ids: Array[StringName] = []
@export var prerequisite_tablet: bool = false
@export var prerequisite_characterized_ids: Array[StringName] = []
@export var result_type: StringName = &"blueprint" # mutation, blueprint, module, protocol
@export var result_unlock_id: StringName = &""
@export var unlock_notification: String = ""
@export var consume_inputs_on_success: bool = true
@export_multiline var discovery_message: String = ""
@export var priority: int = 100
@export var order_sensitive: bool = false
