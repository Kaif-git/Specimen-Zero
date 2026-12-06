class_name ActorData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var sprite_id: String = ""
@export var sprite: Texture2D
@export var max_hp: int = 30
@export var max_stamina: int = 100
@export var base_strength: int = 5
@export var base_speed: int = 5
@export var base_stamina_attr: int = 5
@export var base_action_delay: int = 100
@export var base_posture: int = 40
@export var mass_class: StringName = &"medium" # light | medium | heavy | immovable
@export var anatomy_id: StringName = &"anatomy_humanoid"
@export var variation_profile_id: StringName = &""
@export var uses_stamina: bool = false

@export var base_melee_damage: int = 10
@export var damage_channel: StringName = &"blunt"
@export var ranged_damage: int = 0
@export var ranged_range: int = 0
@export var preferred_min_range: int = 1
@export var preferred_max_range: int = 1
@export var special_damage: int = 8
@export var special_range: int = 4
@export var special_status_id: StringName = &""
@export var special_status_duration: int = 2
@export var sight_range: int = 8
@export var material_tags: Array[StringName] = []
@export var property_tags: Array[StringName] = []
@export var electric_hazard_damage: int = 10
@export var behaviour_id: StringName = &"melee_chaser"
@export var drop_table: Array[Dictionary] = []
@export var is_boss: bool = false
@export var threat_cost: int = 1
@export var combat_role: StringName = &"melee"
@export var remains_profile_id: StringName = &""
@export var capture_profile_id: StringName = &""
@export var capture_eligible: bool = false

# v1.5 Entity Category, Motives, Faction & Environmental Tolerances
@export var entity_category: StringName = &"" # biological | mechanical | fungal | hybrid
@export var behavior_profile_id: StringName = &""
@export var faction_id: StringName = &""
@export var environmental_tolerances: Dictionary = {} # spores | contamination | water | electrical | heat | cold | ventilation -> float


func get_resolved_category() -> StringName:
	if entity_category != &"":
		return entity_category
	if property_tags.has(&"mechanical") or material_tags.has(&"metal"):
		if property_tags.has(&"organic") or property_tags.has(&"fungal"):
			return &"hybrid"
		return &"mechanical"
	if property_tags.has(&"fungal"):
		return &"fungal"
	return &"biological"
