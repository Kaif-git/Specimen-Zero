class_name MovementActionData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var max_cells: int = 2
@export var stamina_cost: int = 18
@export var min_stamina: int = 18
@export var time_cost: int = 145
@export var cardinal_only: bool = true
@export var attack_during_move: bool = false
@export var stops_on_blockers: bool = true
@export var allows_hazard_crossing_with_protection: bool = true
