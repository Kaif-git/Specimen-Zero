class_name InjuryProseService
extends RefCounted

## Human-readable injury/consequence prose.
##
## The simulation already knows *what* changed (integrity, bleeding, capability
## weights); this service turns that into words a player can act on without
## reading a stat sheet. Keep it honest: prose must never promise a hard limit
## the combat/AI systems do not enforce.


static func _region_group(rs: Dictionary) -> String:
	var grp := String(rs.get("structural_group", ""))
	if grp != "":
		return grp
	for c in (rs.get("linked_capabilities", []) as Array):
		var cs := String(c)
		if cs in ["locomotion", "vision", "sensory_cluster", "arm_force", "grip", "neural", "breathing"]:
			return cs
	return "core"


static func _pain_line(group: String, state: String) -> String:
	match state:
		"strained":
			return "It is sore and swollen. Everything still works, but it aches."
		"impaired":
			match group:
				"locomotion":
					return "It still bears weight, but every step hurts and the leg feels weak."
				"sensory":
					return "It throbs and your vision swims when you turn your head."
				"attack", "grip":
					return "It aches and your grip feels unsteady under load."
				"breathing", "respiratory":
					return "It hurts to breathe deeply and your wind runs short."
			return "It is painful and swollen, but the tissue is still intact."
		"severely_impaired":
			match group:
				"locomotion":
					return "It barely takes your weight. You limp, and sudden movement sends a sharp pain up the leg."
				"sensory":
					return "Your sight blurs badly and bright light stabs."
				"attack", "grip":
					return "You can barely hold anything with it; the limb shakes and gives way."
				"breathing", "respiratory":
					return "Every breath is shallow and ragged."
			return "It is badly damaged and hardly usable, though not gone."
		"critical":
			match group:
				"locomotion":
					return "The limb is wrecked. Standing on it is agony and the knee gives way."
				"sensory":
					return "You can barely see; shapes smear together."
				"attack", "grip":
					return "The limb hangs useless and any force makes you gasp."
				"breathing", "respiratory":
					return "Breathing is a struggle; you cannot get enough air."
			return "It is close to ruin and only just holding together."
		"disabled", "destroyed":
			match group:
				"locomotion":
					return "The limb is ruined. It cannot carry you and drags uselessly."
				"sensory":
					return "The sense organ is destroyed; that channel is gone."
				"attack", "grip":
					return "The limb is ruined and cannot strike or hold."
				"breathing", "respiratory":
					return "The tissue is destroyed and cannot do its job."
			return "It is destroyed and no longer functions."
	return ""


static func describe_region(rs: Dictionary, timing: Dictionary = {}) -> String:
	if rs.is_empty():
		return ""
	var state := String(rs.get("state", "normal"))
	if state == "normal":
		return ""
	var name := String(rs.get("display_name", "Body part"))
	var group := _region_group(rs)
	var out := _pain_line(group, state)
	if out == "":
		return ""
	out = "%s: %s" % [name, out]
	if group == "locomotion" and float(timing.get("percent", 0)) > 0.0:
		out += " Walking costs %d ticks instead of %d (+%d%%)." % [
			int(timing.get("ticks", 0)), int(timing.get("clean_ticks", 0)), int(timing.get("percent", 0))
		]
	return out


static func describe_injury(inj: Dictionary) -> String:
	if inj.is_empty():
		return ""
	var rname := String(inj.get("region_name", inj.get("region_id", "the body")))
	var dtype := String(inj.get("damage_type", "blunt"))
	var severity := String(inj.get("severity", "minor"))
	var bleeding := bool(inj.get("bleeding", false)) and not bool(inj.get("stabilized", false))
	var line := ""

	# Damage type first: a cut, a puncture and a bruise are different injuries
	# even when the durability number looks the same.
	match dtype:
		"cut":
			line = "%s has a cut through the skin — it stings, and the muscle under it is weakened." % rname
		"pierce":
			line = "%s has a puncture. The skin looks closed, but there is bleeding and deep bruising inside." % rname
		"blunt":
			match severity:
				"severe", "critical":
					line = "%s is badly bruised and something inside is cracked; bearing load or force on it is painful." % rname
				_:
					line = "%s is bruised and swollen. Nothing is torn, but pressing on it hurts and movement is stiff." % rname
		"heat":
			line = "%s is burned — the skin is raw, tight and throbs." % rname
		"electrical":
			line = "%s took a nerve burn — it tingles and responds sluggishly." % rname
		"corrosive":
			line = "%s has chemical erosion — the tissue is inflamed and slow to close." % rname
		_:
			line = "%s is injured and painful." % rname

	if bleeding:
		var rate := int(inj.get("bleed_rate", 1))
		line += " It is still bleeding%s." % (" steadily" if rate >= 2 else "")
	if String(inj.get("category", "recoverable")) == "persistent":
		line += " This will not mend on its own."
	return line
