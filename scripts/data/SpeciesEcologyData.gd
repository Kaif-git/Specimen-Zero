class_name SpeciesEcologyData
extends Resource

@export var species_id: StringName = &""
@export var display_name: String = ""
@export var category: StringName = &"biological" # biological | mechanical
@export var ecological_role: StringName = &"grazer" # grazer | predator | scavenger | mechanical
@export var actor_id: StringName = &""
@export var anatomy_id: StringName = &""
@export var taxon_tags: Array[StringName] = []

# Habitat suitability preferences (0..1 ideal centers + tolerances)
@export var ideal_fungal_cover: float = 0.5
@export var ideal_moisture: float = 0.5
@export var ideal_shelter: float = 0.5
@export var disturbance_tolerance: float = 0.5
@export var min_suitability_to_thrive: float = 0.28

# Feeding & predation
@export var food_preferences: Array[StringName] = [] # &"fungal" | &"organic" | &"prey_spore_crawler" | &"prey_gloam_leech"
@export var prey_species_ids: Array[StringName] = []
@export var daily_food_need: float = 1.0
@export var max_hunger: float = 10.0
@export var starvation_mortality_threshold: float = 8.5

# Reproduction & life stages
@export var can_reproduce: bool = true
@export var reproduction_interval_days: int = 5
@export var reproduction_min_suitability: float = 0.45
@export var reproduction_min_food: float = 3.0
@export var reproduction_prob: float = 0.35
@export var offspring_max: int = 1
@export var juvenile_age_days: int = 6
@export var old_age_days: int = 45
@export var max_lifespan_days: int = 75
@export var regional_cap: int = 30
@export var local_preferred_cap: int = 6

# Mutations
@export var mutation_chance: float = 0.22
@export var inherit_mutation_prob: float = 0.45
@export var allowed_mutation_ids: Array[StringName] = []

# Corpse lifecycle profile reference
@export var leaves_corpse: bool = true
@export var corpse_organic_units: int = 10
@export var corpse_material_id: String = "fungal_tissue"
@export var corpse_material_units: int = 3
@export var decomposition_days_per_stage: int = 3
