class_name ReactionRuleData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var priority: int = 10
@export var condition_type: StringName = &"" # water_fire, coolant_fire, freeze_water, heat_water, thaw_ice, flash_vapour, spread_fire, hot_ignite, conduct_electric, smoke_los, spore_apply
@export var required_liquid: StringName = &""
@export var min_liquid_depth: int = 0
@export var required_gas: StringName = &""
@export var min_gas_density: int = 0
@export var required_fire: bool = false
@export var required_surface: StringName = &""
@export var min_temp: int = -99
@export var max_temp: int = 99
@export var outcome_type: StringName = &""
@export var outcome_value: int = 0
@export var outcome_id: StringName = &""
@export var log_message: String = ""
