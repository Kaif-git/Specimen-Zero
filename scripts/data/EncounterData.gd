class_name EncounterData
extends Resource

@export var id: StringName = &""
@export var room_role: StringName = &""
@export var allowed_room_roles: Array[StringName] = []
@export var enemy_ids: Array[StringName] = []
@export var danger_tier: int = 1
@export var threat_cost: int = 3
@export var formation_id: StringName = &"front_pressure"
@export var dominant_role: StringName = &"melee"
@export var encounter_role: StringName = &"mixed"
@export var required_room_tags: Array[StringName] = []
@export var forbidden_room_tags: Array[StringName] = []
@export var tutorial_suitable: bool = false
