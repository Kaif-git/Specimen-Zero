class_name MaterialData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var tags: Array[StringName] = []
@export_range(0.0, 1.0) var conductivity: float = 0.0
@export_range(0.0, 1.0) var flammability: float = 0.0
@export_range(0.0, 1.0) var absorbency: float = 0.0
@export_range(0.0, 1.0) var heat_retention: float = 0.0
@export var thermal_resistance: int = 0
@export var impact_resistance: int = 0
@export var supports_ice: bool = false
@export var blocks_liquid: bool = false
@export var blocks_gas: bool = false
