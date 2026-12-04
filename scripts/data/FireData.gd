class_name FireData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var base_damage_by_intensity: Array[int] = [0, 2, 3, 4]
@export var default_lifetime: int = 3
@export_range(0.0, 1.0) var ignition_threshold: float = 0.5
@export var max_new_cells_per_turn: int = 2
@export var emits_gas_id: StringName = &"smoke"
@export var emits_gas_density: int = 1
@export var color_tint: Color = Color(0.98, 0.44, 0.14, 0.8)
