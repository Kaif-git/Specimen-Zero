class_name ResearchObservationData
extends Resource

@export var id: StringName = &""
@export var required_protocol_id: StringName = &""
@export var excluded_protocol_id: StringName = &""
@export var require_both_have_tag: StringName = &""
@export var require_any_has_tag: StringName = &""
@export var require_pair_tags: Array[StringName] = []
@export_multiline var observation_text: String = ""
@export var notebook_category: String = "Observation"
@export var priority: int = 10
