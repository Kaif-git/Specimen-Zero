class_name AnatomyDefinition
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var anatomy_version: int = 1
@export var formation_label: String = ""
@export var formation_summary: String = ""
@export var footprint_cells: Array[Vector2i] = [Vector2i(0, 0)]
@export var diagram_size: Vector2 = Vector2(460, 420)
@export var body_regions: Array[BodyRegionDefinition] = []
@export var organ_definitions: Array[OrganDefinition] = []
@export var capabilities: Array[StringName] = []
@export var tissue_type: StringName = &"organic" # organic | mechanical | hybrid
@export var bleed_capable: bool = true
@export var survival_mode: StringName = &"vital_organ_or_pool" # vital_organ_or_pool | distributed_network | chassis_power_core
@export var vital_node_ids: Array[StringName] = []
@export var distributed_collapse_threshold: float = 0.35
@export var defeat_cause_template: String = "Vital core destroyed"
@export var integrity_unit_label: String = "Tissue Durability"
