class_name AbilityData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon_id: String = ""
@export var target_mode: StringName = &"visible_hostile" # self_adjacent, adjacent_hostile, visible_hostile, visible_tile
@export var range: int = 4
@export var max_range: int = 6
@export var area_shape: StringName = &"single" # single, cardinal_adjacent, square_3x3
@export var requires_los: bool = true
@export var cooldown_turns: int = 3
@export var unlock_condition_id: StringName = &""
@export var effects: Array[EffectData] = []
