class_name GasData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var tags: Array[StringName] = []
@export var affected_actor_tags: Array[StringName] = []
@export var max_density: int = 3
@export var spread_radius: int = 2
@export var max_active_cells: int = 12
@export var dissipation_turns: int = 2
@export var blocks_sight_at_density: int = 99
@export var blocks_projectiles: bool = false
@export var applies_status_id: StringName = &""
@export var status_density_threshold: int = 2
@export var status_duration: int = 2
@export var flammable: bool = false
@export var ignition_damage: int = 0
@export var priority: int = 10
@export var color_tint: Color = Color(0.6, 0.7, 0.72, 0.55)
