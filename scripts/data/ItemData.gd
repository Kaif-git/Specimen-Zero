class_name ItemData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon_id: String = ""
@export var icon: Texture2D
@export var category: StringName = &"sample"
@export var sample_family: StringName = &""
@export var stack_limit: int = 99
@export var credit_value: int = 0
@export var is_persistent_when_collected: bool = false
@export var recipe_tags: Array[StringName] = []
@export var known_properties: Array[String] = []
@export var source_tags: Array[StringName] = []
@export var simulation_tags: Array[StringName] = []
@export var material_tags: Array[StringName] = []
@export var known_after_survey: Array[StringName] = []
@export var known_after_characterization: Array[StringName] = []
@export_multiline var analysis_text: String = ""
@export_multiline var characterization_text: String = ""
@export var can_be_used_as_experiment_input: bool = true
@export var equipment_slot: StringName = &""
@export var base_damage: int = 0
@export var ranged_range: int = 0
@export var starting_charges: int = 0
