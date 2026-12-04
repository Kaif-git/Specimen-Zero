class_name RecipeData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var inputs: Dictionary = {}
@export var result_unlock_id: StringName = &""
@export var result_type: StringName = &"mutation" # mutation, blueprint, module_blueprint, module
@export var consume_inputs_on_success: bool = true
@export_multiline var discovery_message: String = ""
@export var is_repeatable: bool = false
