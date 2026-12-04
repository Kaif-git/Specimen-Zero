class_name HeadquartersProjectData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var facility_id: StringName = &"armory" # gym, armory, library
@export var prerequisite_project_ids: Array[StringName] = []
@export var prerequisite_research_ids: Array[StringName] = []
@export var prerequisite_min_expeditions: int = 0
@export var prerequisite_tablet_deciphered: bool = false
@export var prerequisite_requires_shotgun_or_2_modules: bool = false
@export var prerequisite_requires_mechanical_study: bool = false
@export var prerequisite_requires_medkit_known: bool = false
@export var credit_cost: int = 0
@export var material_costs: Dictionary = {} # item_id -> qty
@export var result_effect_ids: Array[StringName] = []
@export var unlock_ids: Array[StringName] = []
@export var result_summary: String = ""
@export var visual_badge: String = ""
@export var display_order: int = 10
@export var one_time: bool = true
