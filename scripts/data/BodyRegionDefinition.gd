class_name BodyRegionDefinition
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var parent_region_id: StringName = &""
@export var rolls_up_to_parent: bool = false
@export var node_type: StringName = &"region" # region | organ | limb | segment | appendage | interface
@export var functional_role: String = ""
@export var diagram_pos: Vector2 = Vector2(-1, -1)
@export var diagram_size: Vector2 = Vector2(104, 34)
@export var hit_weight_front: float = 1.0
@export var hit_weight_flank: float = 1.0
@export var hit_weight_overhead: float = 1.0
@export var base_integrity: int = 40
@export var cut_armor: int = 0
@export var pierce_armor: int = 0
@export var blunt_armor: int = 0
@export var tissue_tags: Array[StringName] = []
@export var linked_capabilities: Array[StringName] = [] # grip | locomotion | vision | breathing | posture | core
@export var linked_organ_ids: Array[StringName] = []
@export var impairment_condition_id: StringName = &""
@export var visibility_tier: StringName = &"visible" # visible | concealed | analysis_only
@export var is_vital: bool = false
@export var is_vulnerable: bool = false

# v1.0 Exact Anatomical Targeting & Injury-Capability Metadata
@export var targetable: bool = true
@export var non_targetable_reason: String = ""
@export var size_class: StringName = &"medium" # tiny | small | medium | large
@export var precision_difficulty: int = 0 # e.g. -20 for tiny sensory nodes, +10 for broad torso
@export var exposure_state: StringName = &"exposed" # exposed | partial | covered_by_parent | internal
@export var protected_by_region_id: StringName = &""
@export var structural_group: StringName = &"core" # locomotion | sensory | attack | stabilizer | protection | respiratory | neural | core
@export var bleed_susceptible: bool = true
@export var target_anchor_offset: Vector2 = Vector2.ZERO # local offset on 16x16 sprite for highlight marker
@export var capability_weights: Dictionary = {} # capability_id (String) -> float weight (e.g. {"grip": 0.45})
@export var damage_transfer_ratio: float = 0.0 # explicit fraction transferred to parent ONLY, never whole-limb overwrite
@export var durability_label: String = "" # species-appropriate unit label e.g. "Plating Durability", "Joint Integrity"

# v1.5 Structure / Functional Architecture metadata
@export var material_profile_id: StringName = &"" # soft_tissue | muscle | bone | chitin | fungal_mat | alloy_plating | wiring | electronics
@export var redundancy_group: StringName = &"" # e.g. &"locomotion_limb", &"optic_node" for proportional redundant degradation
@export var functional_system_ids: Array[StringName] = []
@export var damage_transfer_links: Array[Dictionary] = [] # [{"target_id": String, "ratio": float, "requires_penetration": bool, "channels": Array}]
@export var can_be_mutated: bool = true
