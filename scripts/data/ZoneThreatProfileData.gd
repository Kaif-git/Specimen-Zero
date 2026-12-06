class_name ZoneThreatProfileData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var theme_summary: String = ""
@export var threat_class: StringName = &"moderate" # low | moderate | high | extreme
@export var expected_archetypes: Array[StringName] = []
@export var hazard_channels: Array[StringName] = []
@export var recommended_protection_tags: Array[StringName] = []
@export var useful_equipment_hints: Array[String] = []
@export var counterplay_routes: Array[String] = []
@export var valuable_specimens: Array[String] = []
@export var warning_cue: String = ""


static func get_builtin_profile(zone_id: StringName) -> ZoneThreatProfileData:
	var zp := ZoneThreatProfileData.new()
	match String(zone_id):
		"entry_service_wing":
			zp.id = &"entry_service_wing"
			zp.display_name = "Annex Entry / Service Wing"
			zp.theme_summary = "Stabilized perimeter bays with low biological presence and clear sightlines."
			zp.threat_class = &"low"
			zp.expected_archetypes = [&"spore_crawler"]
			zp.hazard_channels = []
			zp.recommended_protection_tags = [&"contact_barrier"]
			zp.useful_equipment_hints = ["Basic Field Armor", "Field Medkit"]
			zp.counterplay_routes = ["Direct retreat back to HQ lift or flank side cabinets"]
			zp.valuable_specimens = ["Fungal Tissue"]
			zp.warning_cue = "Minimal environmental pressure; good staging point before deeper branches."
		"mycelium_nursery":
			zp.id = &"mycelium_nursery"
			zp.display_name = "Mycelium Nursery"
			zp.theme_summary = "Dense fungal blooms, territorial ambushers, and spore-saturated air."
			zp.threat_class = &"moderate"
			zp.expected_archetypes = [&"spore_crawler", &"needleback", &"spore_lobber"]
			zp.hazard_channels = [&"spores"]
			zp.recommended_protection_tags = [&"airborne_filter", &"spore_resistance"]
			zp.useful_equipment_hints = ["Basic Respirator or Sealed Suit", "Spore Suppressant", "Smoke / Side Cover"]
			zp.counterplay_routes = ["Wear air filter, suppress spores, or flank around fungal vents"]
			zp.valuable_specimens = ["Spore Nodes", "Mutated Secretion Sacs"]
			zp.warning_cue = "Airborne spore cloud thickening beyond bulkhead — filter protection advised."
		"flooded_utility":
			zp.id = &"flooded_utility"
			zp.display_name = "Flooded Utility Section"
			zp.theme_summary = "Ankle-deep conductive runoff, broken conduits, and damp-zone scavengers."
			zp.threat_class = &"high"
			zp.expected_archetypes = [&"gloam_leech", &"security_drone"]
			zp.hazard_channels = [&"water", &"electrical", &"contamination"]
			zp.recommended_protection_tags = [&"terrain_protection", &"electrical_insulation", &"fluid_barrier"]
			zp.useful_equipment_hints = ["Reinforced Boots / Sealed Suit", "Insulated Gloves", "Circuit Breaker Console"]
			zp.counterplay_routes = ["Kill power at terminal, skirt dry walkways, or equip insulated boots/gloves"]
			zp.valuable_specimens = ["Mechanical Salvage", "Hydrostatic Carrion Samples"]
			zp.warning_cue = "Standing water carries exposed electrical faults and slick sludge — footwear & insulation advised."
		"security_vault":
			zp.id = &"security_vault"
			zp.display_name = "Security Vault & Armory"
			zp.theme_summary = "Hardened automated patrols, high-velocity lines of fire, and locked requisitions."
			zp.threat_class = &"high"
			zp.expected_archetypes = [&"security_drone", &"security_sentry", &"maintenance_drone"]
			zp.hazard_channels = [&"electrical"]
			zp.recommended_protection_tags = [&"contact_barrier"]
			zp.useful_equipment_hints = ["Ballistic Helmet & Assault Cuirass", "Shield / Cover", "Armor-Piercing Attacks"]
			zp.counterplay_routes = ["Break line-of-sight behind lab partitions, use Smoke Canisters, or target optic/power nodes"]
			zp.valuable_specimens = ["Drone Processors", "Heavy Plating"]
			zp.warning_cue = "Security threat directives active — heavy piercing fire detected ahead."
		"deep_root_chamber":
			zp.id = &"deep_root_chamber"
			zp.display_name = "Deep Root Containment"
			zp.theme_summary = "Fused bio-mechanical core combining spore surges, electrical arcs, and elite hostiles."
			zp.threat_class = &"extreme"
			zp.expected_archetypes = [&"grafted_sentinel", &"containment_brute", &"rooted_custodian"]
			zp.hazard_channels = [&"spores", &"electrical", &"contamination"]
			zp.recommended_protection_tags = [&"airborne_filter", &"electrical_insulation", &"fluid_barrier"]
			zp.useful_equipment_hints = ["Sealed Field Suit / Multi-Layer Armor", "Medkits, Bandages & Patch Kit", "Retreat Plan"]
			zp.counterplay_routes = ["Evade telegraphed arcs/sweeps, disrupt pylons, or retreat cleanly if armor breaks"]
			zp.valuable_specimens = ["Archive Tablet", "Core Hybrids"]
			zp.warning_cue = "Extreme multi-channel contamination and heavy trauma hazard — verify full preparation."
		_:
			return get_builtin_profile(&"entry_service_wing")
	return zp
