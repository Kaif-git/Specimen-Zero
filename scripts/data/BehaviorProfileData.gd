class_name BehaviorProfileData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var primary_motive: StringName = &"scavenge_survive" # scavenge_survive | predation | territorial_defense | security_directive | maintenance_directive
@export var motive_weights: Dictionary = {
	"survival": 1.0,
	"predation": 0.0,
	"territory": 0.0,
	"scavenge": 0.5,
	"security": 0.0,
	"maintenance": 0.0,
	"hazard_avoidance": 0.8,
}
@export var flee_integrity_threshold: float = 0.45
@export var territory_radius: int = 4
@export var preferred_min_range: int = 1
@export var preferred_max_range: int = 1
@export var avoids_hazard_channels: Array[StringName] = [&"electrical", &"heat", &"corrosive"]
@export var tolerates_hazard_channels: Array[StringName] = []
@export var default_faction_id: StringName = &"wildlife"
@export var ignores_neutral_player: bool = false
@export var responds_to_alarms: bool = false
@export var predator_target_factions: Array[StringName] = []
@export var feared_factions: Array[StringName] = []


static func get_builtin_profile(profile_id: StringName, fallback_actor: ActorData = null) -> BehaviorProfileData:
	var bp := BehaviorProfileData.new()
	var pid := String(profile_id)
	if pid == "" and fallback_actor != null:
		pid = String(fallback_actor.id)
	match pid:
		"spore_crawler", "grazer_cautious":
			bp.id = &"grazer_cautious"
			bp.display_name = "Cautious Fungal Grazer"
			bp.primary_motive = &"scavenge_survive"
			bp.flee_integrity_threshold = 0.58
			bp.default_faction_id = &"wildlife_grazer"
			bp.tolerates_hazard_channels = [&"spores"]
			bp.avoids_hazard_channels = [&"electrical", &"heat", &"corrosive", &"water"]
			bp.feared_factions = [&"wildlife_predator"]
		"needleback", "predator_territorial":
			bp.id = &"predator_territorial"
			bp.display_name = "Territorial Ambush Predator"
			bp.primary_motive = &"predation"
			bp.motive_weights = {"survival": 0.7, "predation": 1.0, "territory": 0.9, "hazard_avoidance": 0.8}
			bp.flee_integrity_threshold = 0.25
			bp.territory_radius = 5
			bp.default_faction_id = &"wildlife_predator"
			bp.tolerates_hazard_channels = [&"spores"]
			bp.avoids_hazard_channels = [&"electrical", &"heat", &"corrosive"]
			bp.predator_target_factions = [&"wildlife_grazer", &"wildlife_scavenger"]
		"gloam_leech", "scavenger_stealth":
			bp.id = &"scavenger_stealth"
			bp.display_name = "Opportunistic Scavenger"
			bp.primary_motive = &"scavenge_survive"
			bp.motive_weights = {"survival": 1.0, "scavenge": 1.0, "hazard_avoidance": 0.7}
			bp.flee_integrity_threshold = 0.55
			bp.default_faction_id = &"wildlife_scavenger"
			bp.tolerates_hazard_channels = [&"spores", &"water", &"contamination"]
			bp.avoids_hazard_channels = [&"electrical", &"heat"]
			bp.feared_factions = [&"wildlife_predator"]
		"security_drone", "security_sentry", "security_patrol":
			bp.id = &"security_patrol"
			bp.display_name = "Annex Security Directive"
			bp.primary_motive = &"security_directive"
			bp.motive_weights = {"survival": 0.3, "security": 1.0, "hazard_avoidance": 0.9}
			bp.flee_integrity_threshold = 0.0
			bp.default_faction_id = &"annex_security"
			bp.responds_to_alarms = true
			bp.tolerates_hazard_channels = [&"spores", &"contamination"]
			bp.avoids_hazard_channels = [&"electrical", &"water", &"heat"]
		"maintenance_drone", "maintenance_directive":
			bp.id = &"maintenance_directive"
			bp.display_name = "Facility Maintenance Directive"
			bp.primary_motive = &"maintenance_directive"
			bp.motive_weights = {"survival": 0.8, "maintenance": 1.0, "hazard_avoidance": 1.0}
			bp.flee_integrity_threshold = 0.65
			bp.default_faction_id = &"annex_maintenance"
			bp.ignores_neutral_player = true
			bp.tolerates_hazard_channels = [&"spores", &"contamination"]
			bp.avoids_hazard_channels = [&"electrical", &"water", &"heat"]
		_:
			bp.id = &"default_hostile"
			bp.display_name = "Containment Hostile"
			bp.primary_motive = &"territorial_defense"
			bp.flee_integrity_threshold = 0.20
			bp.default_faction_id = &"fungal_colony" if (fallback_actor != null and fallback_actor.get_resolved_category() == &"fungal") else &"wildlife_predator"
			bp.tolerates_hazard_channels = [&"spores"]
	return bp
