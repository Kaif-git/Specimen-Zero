class_name HabitatProfileData
extends Resource

@export var room_id: StringName = &""
@export var display_name: String = ""
@export var role: StringName = &""
@export var description: String = ""

# Normalized 0..1 authored habitat descriptors
@export var fungal_cover: float = 0.3
@export var organic_resource_capacity: float = 20.0
@export var fungal_resource_capacity: float = 20.0
@export var shelter: float = 0.5
@export var moisture_suitability: float = 0.5
@export var temperature_suitability: float = 0.6
@export var base_disturbance: float = 0.1
@export var connectivity_weight: float = 0.6

# Bounded daily resource dynamics
@export var fungal_regen_per_day: float = 1.0
@export var initial_fungal_food: float = 10.0
@export var initial_organic_matter: float = 4.0
@export var connected_room_ids: Array[StringName] = []
