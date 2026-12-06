class_name OrganDefinition
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var region_id: StringName = &""
@export var function_tags: Array[StringName] = []
@export var functional_role: String = ""
@export var known_traits: Array[String] = []
@export var diagram_pos: Vector2 = Vector2(-1, -1)
@export var base_integrity: int = 30
@export var impairment_effect_id: StringName = &"" # neural_impairment | respiratory_impairment | circulatory_impairment | sensory_impairment | inert
@export var is_vital: bool = false
@export var recovery_class: StringName = &"hq_medical"
@export var inspection_description: String = ""
@export var clue_text: String = ""
@export var discovery_tier: StringName = &"characterized" # observed | characterized | studied
