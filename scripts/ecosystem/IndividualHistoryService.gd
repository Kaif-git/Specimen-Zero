class_name IndividualHistoryService
extends RefCounted

const MAX_HISTORY_PER_INDIVIDUAL := 12


static func record_event(ind: Dictionary, day: int, kind: String, text: String) -> void:
	if ind.is_empty():
		return
	var hist: Array = ind.get("history", [])
	hist.append({
		"day": day,
		"kind": kind,
		"text": text,
	})
	while hist.size() > MAX_HISTORY_PER_INDIVIDUAL:
		hist.remove_at(0)
	ind["history"] = hist


static func format_history_lines(ind: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for h in (ind.get("history", []) as Array):
		if h is Dictionary:
			out.append("Day %d: %s" % [int(h.get("day", 0)), String(h.get("text", ""))])
	return out


static func build_arrow_summary(ind: Dictionary) -> String:
	var parts: Array[String] = []
	for h in (ind.get("history", []) as Array):
		if h is Dictionary:
			parts.append("%s (D%d)" % [String(h.get("text", "")), int(h.get("day", 0))])
	return " -> ".join(parts) if not parts.is_empty() else "No recorded events"
