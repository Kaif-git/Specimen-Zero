class_name WorldSummaryService
extends RefCounted


static func build_advance_summary(
	world: Dictionary,
	days_advanced: int,
	start_day: int,
	end_day: int,
	reason: String,
	raw_events: Array[Dictionary],
	warnings: Array[String]
) -> Dictionary:
	var by_room: Dictionary = {}
	var rooms: Dictionary = world.get("rooms", {})
	for rid in WorldPersistenceService.PERSISTENT_ANNEX_ROOM_ORDER:
		if rooms.has(rid):
			by_room[rid] = {
				"room_name": String(rooms[rid].get("display_name", rid)),
				"births": 0,
				"deaths": 0,
				"predations": 0,
				"migrations": [],
				"scavenges": 0,
				"growths": 0,
				"notes": [],
			}

	for ev in raw_events:
		var rid := String(ev.get("room_id", ""))
		if not by_room.has(rid):
			continue
		var entry: Dictionary = by_room[rid]
		var et := String(ev.get("type", ""))
		var txt := String(ev.get("text", ""))
		match et:
			"birth":
				entry["births"] = int(entry["births"]) + 1
			"death":
				entry["deaths"] = int(entry["deaths"]) + 1
				entry["notes"].append(txt)
			"predation":
				entry["predations"] = int(entry["predations"]) + 1
				entry["notes"].append(txt)
			"migration":
				(entry["migrations"] as Array).append(txt)
			"scavenge":
				entry["scavenges"] = int(entry["scavenges"]) + 1
			"growth":
				entry["growths"] = int(entry["growths"]) + 1

	var lines: Array[String] = []
	lines.append("THE ANNEX — %d DAYS LATER (Days %d -> %d | %s)" % [days_advanced, start_day, end_day, reason.replace("_", " ").capitalize()])

	var quiet_rooms: Array[String] = []
	for rid in WorldPersistenceService.PERSISTENT_ANNEX_ROOM_ORDER:
		if not by_room.has(rid):
			continue
		var entry: Dictionary = by_room[rid]
		var rname := String(entry["room_name"])
		var rlines: Array[String] = []
		if int(entry["births"]) > 0:
			rlines.append("  + %d new juvenile(s) appeared." % int(entry["births"]))
		if int(entry["predations"]) > 0:
			rlines.append("  - %d predation event(s) occurred." % int(entry["predations"]))
		if int(entry["deaths"]) > 0:
			rlines.append("  - %d organism(s) perished from natural causes." % int(entry["deaths"]))
		if int(entry["growths"]) > 0:
			rlines.append("  * %d juvenile(s) matured into adults." % int(entry["growths"]))
		if int(entry["scavenges"]) > 0:
			rlines.append("  * Scavengers fed on remains in the chamber.")
		var migs: Array = entry["migrations"]
		if not migs.is_empty():
			rlines.append("  -> %s" % String(migs[0]))
			if migs.size() > 1:
				rlines.append("  -> (+%d additional movement(s))" % (migs.size() - 1))
		if rlines.is_empty():
			quiet_rooms.append(rname)
		else:
			lines.append("")
			lines.append("[b]%s[/b]" % rname)
			for rl in rlines:
				lines.append(rl)

	if not quiet_rooms.is_empty():
		lines.append("")
		lines.append("No significant changes recorded in: %s." % ", ".join(quiet_rooms))

	# Preserved individuals status summary
	var pres_lines: Array[String] = []
	var inds: Dictionary = world.get("individuals", {})
	var keys := inds.keys()
	keys.sort()
	for iid in keys:
		var ind: Dictionary = inds[iid]
		if String(ind.get("preservation_state", "wild")) == "preserved":
			var r_id := String(ind.get("room_id", ""))
			var r_nm := String(rooms.get(r_id, {}).get("display_name", r_id))
			var sp_nm := String(ind.get("species_id", "")).replace("_", " ").capitalize()
			if bool(ind.get("alive", true)):
				pres_lines.append("  [Preserved] %s (%s): Alive in %s" % [String(iid), sp_nm, r_nm])
			else:
				pres_lines.append("  [Preserved] %s (%s): Died (%s) in %s" % [String(iid), sp_nm, String(ind.get("death_cause", "unknown")), r_nm])
	if not pres_lines.is_empty():
		lines.append("")
		lines.append("[b]Preserved Individuals[/b]")
		for pl in pres_lines:
			lines.append(pl)

	return {
		"days_advanced": days_advanced,
		"start_day": start_day,
		"end_day": end_day,
		"reason": reason,
		"event_count": raw_events.size(),
		"warnings": warnings,
		"lines": lines,
		"text": "\n".join(lines),
	}
