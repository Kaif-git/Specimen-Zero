class_name LaboratoryEquipmentData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var starting_unlocked: bool = false
@export var unlocked_by_specimen_id: StringName = &""
@export var unlocked_by_stage: StringName = &"" # "", "surveyed", "characterized"
@export var unlocked_by_secondary_specimen_id: StringName = &""
@export var supported_protocol_ids: Array[StringName] = []
