class_name AttackProfile
extends RefCounted

## Shared v1.3 Attack Resolution Contract (melee, enemy strikes, and future projectile/firearm attacks).
## Routes identically through: hit location -> armor coverage -> armor absorb/deflect/penetration + durability -> residual body/injury effect.

var source_id: String = ""
var source_name: String = ""
var action_id: StringName = &""
var action_name: String = ""
var delivery_kind: StringName = &"melee" # melee | projectile | hazard | beam
var damage_type: StringName = &"blunt" # cut | pierce | blunt | heat | electrical | corrosive | force
var base_damage: int = 6
var penetration: int = 0
var blunt_trauma_ratio: float = 0.20 # fraction of blocked impact still transferring as blunt trauma when unpadded
var accuracy_bonus: int = 0
var variance_ratio: float = 0.15
var target_zone_id: String = ""
var bleed_chance: float = 0.0
var bleed_severity: int = 0
var stagger_turns: int = 0
var posture_damage: int = 12
var interrupt_power: int = 0
var armor_wear_mult: float = 1.0
var threat_class: StringName = &"" # low | moderate | high | extreme


func get_threat_class() -> StringName:
	if threat_class != &"":
		return threat_class
	var score := base_damage + penetration * 2
	if score >= 24:
		return &"extreme"
	if score >= 15:
		return &"high"
	if score >= 9:
		return &"moderate"
	return &"low"


static func from_weapon_art(attacker: Actor, weapon: WeaponData, art: WeaponArtData, damage_amt: int, p_target_zone: String = "") -> AttackProfile:
	var ap := AttackProfile.new()
	ap.source_id = attacker.entity_id if attacker != null else ""
	ap.source_name = attacker.data.display_name if (attacker != null and attacker.data != null) else "Attacker"
	ap.action_id = art.id if art != null else &"strike"
	ap.action_name = art.display_name if art != null else "Strike"
	ap.delivery_kind = &"projectile" if (art != null and art.max_range > 1 and art.tags.has(&"thrown")) else &"melee"
	var ch := art.damage_channel if (art != null and art.damage_channel != &"") else (weapon.damage_channel if weapon != null else &"cut")
	ap.damage_type = &"blunt" if ch == &"force" else ch
	ap.base_damage = maxi(1, damage_amt)
	ap.penetration = art.armor_penetration if art != null else 0
	if ap.damage_type == &"pierce":
		ap.penetration += 2
		ap.blunt_trauma_ratio = 0.10
		ap.armor_wear_mult = 0.85
	elif ap.damage_type == &"blunt":
		ap.blunt_trauma_ratio = 0.35
		ap.armor_wear_mult = 1.25
	else:
		ap.blunt_trauma_ratio = 0.15
		ap.armor_wear_mult = 1.0
	ap.accuracy_bonus = art.accuracy_bonus if art != null else 0
	ap.variance_ratio = art.variance_ratio if art != null else 0.15
	ap.target_zone_id = p_target_zone
	ap.bleed_chance = art.bleed_chance if art != null else 0.0
	ap.bleed_severity = art.bleed_severity if art != null else 0
	ap.stagger_turns = art.stagger_turns if art != null else 0
	ap.posture_damage = art.posture_damage if art != null else 12
	ap.interrupt_power = art.interrupt_power if art != null else 0
	return ap


static func from_enemy_intent(attacker: Actor, intent: Dictionary, damage_amt: int, dmg_channel: StringName = &"cut") -> AttackProfile:
	var ap := AttackProfile.new()
	ap.source_id = attacker.entity_id if attacker != null else ""
	ap.source_name = attacker.data.display_name if (attacker != null and attacker.data != null) else "Enemy"
	ap.action_id = StringName(String(intent.get("attack_id", "enemy_strike")))
	ap.action_name = String(intent.get("display_name", "Strike"))
	var pat := String(intent.get("pattern", "adjacent_single"))
	ap.delivery_kind = &"projectile" if pat in ["ranged_line", "ranged_lob"] else &"melee"
	var dt := StringName(String(intent.get("damage_type", String(dmg_channel))))
	ap.damage_type = &"blunt" if (dt == &"physical" or dt == &"force") else dt
	ap.base_damage = maxi(1, damage_amt)
	ap.penetration = int(intent.get("penetration", 2 if ap.damage_type == &"pierce" else (1 if ap.damage_type == &"electrical" else 0)))
	ap.blunt_trauma_ratio = 0.30 if ap.damage_type == &"blunt" else (0.12 if ap.damage_type == &"cut" else 0.08)
	ap.target_zone_id = String(intent.get("target_region_id", ""))
	ap.bleed_chance = float(intent.get("bleed_chance", 0.35 if ap.damage_type in [&"cut", &"pierce"] else 0.0))
	ap.bleed_severity = int(intent.get("bleed_severity", 1))
	ap.posture_damage = int(intent.get("posture_damage", 10))
	ap.armor_wear_mult = float(intent.get("armor_wear_mult", 1.2 if ap.damage_type == &"corrosive" else 1.0))
	return ap


static func make_projectile_profile(
	p_source_id: String,
	p_source_name: String,
	p_action_name: String,
	p_damage: int,
	p_penetration: int,
	p_damage_type: StringName = &"pierce",
	p_target_zone: String = ""
) -> AttackProfile:
	var ap := AttackProfile.new()
	ap.source_id = p_source_id
	ap.source_name = p_source_name
	ap.action_id = &"projectile_shot"
	ap.action_name = p_action_name
	ap.delivery_kind = &"projectile"
	ap.damage_type = p_damage_type
	ap.base_damage = maxi(1, p_damage)
	ap.penetration = p_penetration
	ap.blunt_trauma_ratio = 0.14 if p_damage_type == &"pierce" else 0.25
	ap.target_zone_id = p_target_zone
	ap.bleed_chance = 0.55 if p_damage_type == &"pierce" else 0.20
	ap.bleed_severity = 1
	ap.posture_damage = 14
	ap.armor_wear_mult = 1.1
	return ap
