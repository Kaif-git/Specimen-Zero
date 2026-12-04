class_name CaptureProfileData
extends Resource

@export var id: StringName = &""
@export var source_enemy_id: StringName = &""
@export var capture_eligible: bool = true
@export var compatible_container_id: StringName = &"containment_capsule"
@export var cargo_slots: int = 1
@export var capture_turn_cost: int = 1
@export var live_observation_id: String = ""
@export var live_specimen_title: String = ""
@export_multiline var live_observation_text: String = ""
