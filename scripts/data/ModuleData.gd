class_name ModuleData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var slot: StringName = &"head"
@export var firearm_range_bonus: int = 0
@export var melee_damage_bonus: int = 0
@export var max_hp_bonus: int = 0
@export var physical_melee_damage_taken_mod: int = 0
@export var electrical_damage_taken_mod: int = 0
@export var ability_range_bonus: Dictionary = {}
@export var status_duration_reduction: Dictionary = {}
@export var granted_tags: Array[StringName] = []
@export var hq_price: int = 0
@export var craft_salvage_cost: int = 0
@export var craft_credit_cost: int = 0
@export var unlock_condition_id: StringName = &""
