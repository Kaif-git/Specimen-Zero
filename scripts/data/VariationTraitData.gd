class_name VariationTraitData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var clue_text: String = ""
@export var species_ids: Array[StringName] = []
@export var target_region_id: StringName = &""
@export var behavior_override: StringName = &"" # "" | flanker | cautious | simple_pursuit | territorial
@export var sight_range_delta: int = 0
@export var speed_delta: int = 0
@export var cut_armor_delta: int = 0
@export var pierce_armor_delta: int = 0
@export var blunt_armor_delta: int = 0
@export var region_integrity_delta: int = 0
@export var posture_threshold_delta: int = 0
@export var mass_class_override: StringName = &""
@export var special_range_delta: int = 0
@export var research_note: String = ""
@export var xp_bonus: int = 8
