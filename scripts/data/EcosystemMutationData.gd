class_name EcosystemMutationData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var species_ids: Array[StringName] = []
@export var variation_trait_id: StringName = &"" # Optional link to visual/anatomical VariationTraitData

# Ecological modifiers (all prototype mutations have concrete simulation effects)
@export var consumption_mult: float = 1.0
@export var prey_attraction_bonus: float = 0.0
@export var habitat_tolerance_bonus: float = 0.0
@export var scavenge_efficiency_mult: float = 1.0
@export var material_yield_mult: float = 1.0
@export var migration_preference_mult: float = 1.0
@export var resilience_bonus: float = 0.0

# v1.5 Structural, Capability & Resistance Data (drives combat, survival & inspect UI without species branches)
@export var affected_structures: Array[StringName] = []
@export var integrity_bonus: int = 0
@export var armor_bonus: int = 0
@export var capability_mods: Dictionary = {} # e.g. {"sight_range_delta": 2, "melee_force_mult": 0.15}
@export var exposure_resistance_mods: Dictionary = {} # e.g. {"spores": 0.35, "corrosive": 0.25}
@export var survival_or_behavior_note: String = ""
@export var unknown_aspects: Array[String] = ["Chemical resistance has not been tested."]
