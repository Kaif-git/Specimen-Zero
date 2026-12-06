class_name CombatTraceLogger
extends RefCounted

## Phase 0 / Phase 8 Instrumentation: Structured causal combat event trace logger.
## Records exact calculation inputs and outputs for every resolved attack without
## cluttering player-facing combat log lines.

const MAX_TRACES := 250

static var traces: Array[Dictionary] = []
static var enabled: bool = true
static var current_seed: int = 0


static func clear() -> void:
	traces.clear()


static func set_seed(seed_val: int) -> void:
	current_seed = seed_val


static func record_attack(entry: Dictionary) -> void:
	if not enabled:
		return
	var stamped := entry.duplicate(true)
	if not stamped.has("seed"):
		stamped["seed"] = current_seed
	traces.append(stamped)
	if traces.size() > MAX_TRACES:
		traces.remove_at(0)


static func get_recent_traces(limit: int = 20) -> Array[Dictionary]:
	if traces.is_empty():
		return []
	var start := maxi(0, traces.size() - maxi(1, limit))
	var out: Array[Dictionary] = []
	for i in range(start, traces.size()):
		out.append(traces[i])
	return out


static func format_trace_entry(t: Dictionary) -> String:
	var cap_changes: Variant = t.get("capability_changes", [])
	var cap_str := ""
	if cap_changes is Array:
		cap_str = "; ".join(cap_changes) if not (cap_changes as Array).is_empty() else "none"
	else:
		cap_str = str(cap_changes)
	var lines: Array[String] = [
		"ATTACK_RESOLVED",
		"attacker: %s" % String(t.get("attacker", "unknown")),
		"attack: %s [%s]" % [String(t.get("attack", "strike")), String(t.get("threat_class", "moderate"))],
		"target: %s" % String(t.get("target", "unknown")),
		"hit_structure: %s" % String(t.get("hit_structure", "none")),
		"raw_force: %d" % int(t.get("raw_force", 0)),
		"armor_absorbed: %d" % int(t.get("armor_absorbed", 0)),
		"penetration_after_armor: %d" % int(t.get("penetration_after_armor", 0)),
		"structure_resistance: %d" % int(t.get("structure_resistance", 0)),
		"final_integrity_loss: %d" % int(t.get("final_integrity_loss", 0)),
		"injury: %s" % String(t.get("injury", "none")),
		"capability_changes: %s" % cap_str,
		"survival_check: %s" % String(t.get("survival_check", "passed")),
	]
	return "\n".join(lines)


static func export_recent_text(limit: int = 30) -> String:
	var blocks: Array[String] = []
	for t in get_recent_traces(limit):
		blocks.append(format_trace_entry(t))
	return "\n\n".join(blocks)
