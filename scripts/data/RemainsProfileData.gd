class_name RemainsProfileData
extends Resource

@export var id: StringName = &""
@export var source_enemy_id: StringName = &""
@export var remains_sprite_id: String = "remains_bio"
@export var size_class: StringName = &"small" # small, medium, large
@export var whole_remains_recoverable: bool = true
@export var transport_slots: int = 1
@export var whole_remains_outputs: Array[Dictionary] = []
@export var recovery_options: Array[RecoveryOptionData] = []
@export_multiline var observation_text: String = ""
