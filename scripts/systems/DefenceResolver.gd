class_name DefenceResolver
extends RefCounted

## Handles active directional shield guards, narrow vs wide shield arcs,
## timed parry clashes, and explicit failure reasons (outside arc, rear attack, overwhelmed).


static func is_in_guard_arc(attacker_pos: Vector2i, defender: Actor) -> Dictionary:
	if defender == null or defender.guard_dir == Vector2i.ZERO:
		return {"covered": false, "arc_reason": "No active guard stance"}
	var inc_v := Vector2(attacker_pos - defender.grid_pos)
	var g_v := Vector2(defender.guard_dir)
	if inc_v.length_squared() < 0.001 or g_v.length_squared() < 0.001:
		return {"covered": false, "arc_reason": "Invalid angle"}
	var cos_ang := inc_v.normalized().dot(g_v.normalized())

	var arc_mode := String(defender.get_meta("guard_arc_mode", "front_narrow"))
	if cos_ang < -0.05:
		return {"covered": false, "arc_reason": "Rear attack bypassed active guard"}
	if arc_mode == "front_wide":
		# 180-degree frontal + side arc (supports 8-way guard directions cleanly)
		return {"covered": cos_ang >= -0.05, "arc_reason": "" if cos_ang >= -0.05 else "Attack struck rear behind shield wall"}
	# Narrow frontal arc (~+/-45 deg, covers orthogonal + adjacent diagonal sector)
	if cos_ang < 0.45:
		return {"covered": false, "arc_reason": "Side attack fell outside narrow Buckler arc"}
	return {"covered": true, "arc_reason": ""}


static func resolve_incoming_defence(
	attacker: Actor,
	defender: Actor,
	base_damage: int,
	attack_force: int,
	current_tick: int,
	is_heavy_charge: bool = false
) -> Dictionary:
	if defender == null or attacker == null:
		return {"outcome": "unblocked", "damage": base_damage, "reason": ""}

	# 1. Check Active Timed Parry Window (Hard Parry or Buckler Deflect within parry window)
	if defender.parry_active_until_tick > current_tick and defender.parry_arc_dir != Vector2i.ZERO:
		var inc_v := Vector2(attacker.grid_pos - defender.grid_pos)
		var p_v := Vector2(defender.parry_arc_dir)
		var cos_p := inc_v.normalized().dot(p_v.normalized()) if inc_v.length_squared() > 0.001 else 1.0
		var part_id := defender.parry_art_id
		var is_buckler := (part_id == &"shield_deflect")
		if cos_p < -0.05:
			return {"outcome": "failed_parry", "damage": base_damage, "reason": "Parry failed: rear attack outside guard direction"}
		if cos_p < 0.45 and is_buckler:
			return {"outcome": "failed_parry", "damage": base_damage, "reason": "Buckler Deflect failed: side attack outside narrow 90° arc"}
		if is_buckler and (is_heavy_charge or attack_force >= 17):
			var partial := maxi(1, roundi(float(base_damage) * 0.50))
			defender.parry_active_until_tick = 0
			return {
				"outcome": "overwhelmed",
				"damage": partial,
				"blocks_knockback": false,
				"reason": "Buckler overwhelmed by heavy impact (50%% mitigated, no parry stagger)",
			}
		# Clean PARRY!
		defender.parry_active_until_tick = 0
		var parry_recovery := 55 if is_buckler else 75
		return {
			"outcome": "parried",
			"damage": 0,
			"blocks_knockback": true,
			"parry_recovery_ticks": parry_recovery,
			"opening_turns": 2,
			"stagger_attacker": not is_buckler,
			"reason": "PARRIED cleanly! %s knocked off-balance (+%d ticks, Opening created)" % [attacker.data.display_name, parry_recovery],
		}

	# 2. Check Standard Active Directional Guard (Shield Advance / Weapon Guard / Deflect residual)
	if defender.guard_turns > 0 and defender.guard_dir != Vector2i.ZERO:
		var arc := is_in_guard_arc(attacker.grid_pos, defender)
		if not bool(arc.get("covered", false)):
			return {"outcome": "bypassed_arc", "damage": base_damage, "reason": String(arc.get("arc_reason", "Outside guard arc"))}

		var mit_ratio := float(defender.get_meta("guard_mit_ratio", 0.65))
		var g_art := String(defender.get_meta("guard_art_id", ""))
		if (g_art == "shield_deflect" or g_art == "th_weapon_guard") and is_heavy_charge:
			mit_ratio = minf(mit_ratio, 0.45)
			return {
				"outcome": "blocked",
				"damage": maxi(1, roundi(float(base_damage) * (1.0 - mit_ratio))),
				"blocks_knockback": false,
				"opening_turns": 1,
				"reason": "Heavy impact strained light guard (reduced %d%%)" % roundi(mit_ratio * 100.0),
			}
		var reduced_dmg := maxi(1, roundi(float(base_damage) * (1.0 - mit_ratio)))
		return {
			"outcome": "blocked",
			"damage": reduced_dmg,
			"blocks_knockback": (g_art == "shield_advance"),
			"opening_turns": 2 if g_art in ["th_weapon_guard", "shield_deflect"] else 1,
			"reason": "Shield/Guard blocked attack (-%d%% damage, Opening created)" % roundi(mit_ratio * 100.0),
		}

	return {"outcome": "unblocked", "damage": base_damage, "reason": ""}


static func get_shield_arc_summary(player: Actor) -> Dictionary:
	var pw := CampaignState.get_primary_weapon()
	var sh := CampaignState.get_offhand_shield()
	if sh == null or (pw != null and pw.hand_requirement >= 2):
		if pw != null and pw.hand_requirement >= 2:
			return {"equipped": false, "title": "Active Blade Defence", "detail": "2H Weapon Guard / Hard Parry available on action bar."}
		return {"equipped": false, "title": "No Shield Equipped", "detail": "Natural anatomy only (Unarmoured unless protection gear is equipped)."}
	if sh.weapon_family == &"small_shield":
		return {
			"equipped": true,
			"title": sh.display_name + " (Active Directional)",
			"detail": "Front 90° narrow arc. Deflect parries light/medium attacks (+55t opening); overwhelmed by Heavy Charges.",
		}
	return {
		"equipped": true,
		"title": sh.display_name + " (Active Wall)",
		"detail": "Wide 180° front/flank arc. Shield Advance mitigates ~75%% of Heavy Charges & blocks knockback.",
	}
