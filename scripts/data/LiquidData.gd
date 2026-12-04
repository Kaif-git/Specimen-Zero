class_name LiquidData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var tags: Array[StringName] = []
@export_range(0.0, 1.0) var conductivity: float = 0.0
@export var wets_actors: bool = true
@export var extinguishes_fire_depth: int = 1
@export var thermal_target: int = 0
@export var thermal_radius: int = 0
@export var can_freeze: bool = false
@export var max_depth: int = 3
@export var flow_mode: StringName = &"bounded_spread" # static, source_directional, bounded_spread
@export var max_spread_radius: int = 2
@export var max_cells: int = 12
@export var color_tint: Color = Color(0.25, 0.58, 0.92, 0.45)
