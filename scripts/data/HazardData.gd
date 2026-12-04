class_name HazardData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var damage: int = 0
@export var damage_type: StringName = &"electrical"
@export var affected_tags: Array[StringName] = []
@export var excluded_tags: Array[StringName] = []
@export var bonus_damage_if_tagged: Dictionary = {}
@export var organic_only_reduction: int = 0
@export var blocks_sight: bool = false
@export var default_duration: int = -1
@export var sprite_id: String = ""
