class_name ZoneThreatService
extends RefCounted

## Phase 6: Computes threshold & zone threat assessments connecting environment
## channels, expected archetypes, threat classes, player protection coverage,
## and counterplay paths without leaking hidden enemy coordinates.


static func get_zone_id_for_room(room: RoomData) -> StringName:
	if room == null:
		return &"entry_service_wing"
	match String(room.role):
		"greenhouse", "incubation", "quarantine_annex", "observation_theatre":
			return &"mycelium_nursery"
		"flooded_utility", "decon", "generator", "maintenance":
			return &"flooded_utility"
		"storage", "armory", "vault", "research", "checkpoint", "salvage_cache":
			return &"security_vault"
		"containment", "central":
			return &"deep_root_chamber"
		_:
			return &"entry_service_wing"


static func get_zone_profile_for_room(room: RoomData) -> ZoneThreatProfileData:
	return ZoneThreatProfileData.get_builtin_profile(get_zone_id_for_room(room))


static func assess_zone_for_player(room: RoomData, player: Actor, discovered_rooms: Array = []) -> Dictionary:
	var prof := get_zone_profile_for_room(room)
	var visited := (room != null and discovered_rooms.has(String(room.id)))
	var confidence := "Confirmed" if visited else ("Observed" if (room != null and not room.environment_channels.is_empty()) else "Preliminary")

	var detected_hazards: Array[String] = []
	var missing_gear: Array[String] = []
	var covered_gear: Array[String] = []

	for ch_v in prof.hazard_channels:
		var ch := StringName(String(ch_v))
		var info: Dictionary = EnvironmentExposureService.CHANNEL_INFO.get(String(ch), {"label": String(ch).capitalize(), "needs": "Protection"})
		detected_hazards.append(String(info["label"]))
		var mit := EnvironmentExposureService.get_channel_mitigation(player, ch)
		if float(mit.get("reduction", 0.0)) >= 0.40 or bool(mit.get("immune", false)):
			for src in (mit.get("sources", []) as Array):
				if not covered_gear.has(String(src)):
					covered_gear.append(String(src))
		else:
			var need := String(info["needs"])
			if not missing_gear.has(need):
				missing_gear.append(need)

	# Check physical armor coverage for High / Extreme zones
	var slots := ProtectionResolver.get_player_armor_slots()
	var intact_armor_cnt := 0
	for sl in slots.keys():
		if not bool((slots[sl] as Dictionary).get("broken", false)):
			intact_armor_cnt += 1
	if prof.threat_class in [&"high", &"extreme"] and intact_armor_cnt < 2:
		missing_gear.append("Head / Torso Ballistic Plating (Current: %d slot(s))" % intact_armor_cnt)

	var arch_names: Array[String] = []
	if visited or confidence != "Preliminary":
		for aid in prof.expected_archetypes:
			var ac := ContentRegistry.get_actor(aid)
			arch_names.append(ac.display_name if ac != null else String(aid).replace("_", " ").capitalize())
	else:
		arch_names.append("Unscouted")

	return {
		"zone_id": String(prof.id),
		"zone_name": room.display_name if (room != null and room.display_name != "") else prof.display_name,
		"threat_class": String(prof.threat_class).to_upper(),
		"theme_summary": prof.theme_summary,
		"warning_cue": prof.warning_cue,
		"hazards": detected_hazards,
		"expected_hostiles": arch_names,
		"covered": covered_gear,
		"missing": missing_gear,
		"counterplay": prof.counterplay_routes.duplicate(),
		"confidence": confidence,
		"safe_retreat_note": "Retreat back toward previous room or Entry Extraction remains open.",
	}


static func format_assessment_log(assess: Dictionary) -> String:
	var th_cls := String(assess.get("threat_class", "MODERATE"))
	var haz_s := ", ".join(assess.get("hazards", []))
	if haz_s == "":
		haz_s = "None detected"
	var miss: Array = assess.get("missing", [])
	var prep_s := ("MISSING PREP: " + "; ".join(miss)) if not miss.is_empty() else "Preparation covered"
	return "ZONE [%s | Threat: %s | %s] — Env: %s · %s" % [
		String(assess.get("zone_name", "Sector")),
		th_cls,
		String(assess.get("confidence", "Preliminary")),
		haz_s,
		prep_s,
	]
