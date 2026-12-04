class_name ProtectionData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon_id: String = ""
@export var equip_slot: StringName = &"body" # head | body | hands | feet
@export var coverage_regions: Array[StringName] = [] # head | torso | left_arm | right_arm | left_leg | right_leg | skin_barrier
@export var protection_tags: Array[StringName] = [] # airborne_filter | spore_resistance | contact_barrier | fluid_barrier | electrical_insulation | terrain_protection
@export var flat_mitigation: int = 1
@export var region_integrity_protection: float = 0.25
@export var delay_penalty_pct: float = 0.0
@export var credit_price: int = 0
@export var craft_salvage_cost: int = 0
@export var unlock_condition_id: StringName = &""
