class_name CombatFeedbackFormatter
extends RefCounted

## Human-readable combat feedback built from the anatomical pipeline.
## No HP numbers in the player-facing text: damage is expressed as body trauma,
## pain, injury, and the body-part consequence the player can act on.


static func state_meta(state: String) -> Dictionary:
	match state:
		"normal":
			return {"label": "NORMAL", "short": "Normal", "icon": "✓", "color": "#5fd6a0", "rank": 0}
		"strained":
			return {"label": "STRAINED", "short": "Strained", "icon": "!", "color": "#e8bc52", "rank": 1}
		"impaired":
			return {"label": "IMPAIRED", "short": "Impaired", "icon": "▲", "color": "#e8863a", "rank": 2}
		"severely_impaired":
			return {"label": "SEV IMPAIRED", "short": "Severely impaired", "icon": "▲▲", "color": "#e85a3a", "rank": 3}
		"critical":
			return {"label": "CRITICAL", "short": "Critical", "icon": "!!", "color": "#f04438", "rank": 4}
		"disabled":
			return {"label": "DISABLED", "short": "Disabled", "icon": "✕", "color": "#d23a52", "rank": 5}
		"destroyed":
			return {"label": "DESTROYED", "short": "Destroyed", "icon": "✖", "color": "#8f2b3a", "rank": 6}
	return {"label": "UNKNOWN", "short": "Unknown", "icon": "?", "color": "#8f97a3", "rank": 0}


static func severity_label(severity: String) -> String:
	match severity:
		"minor": return "minor"
		"moderate": return "moderate"
		"severe": return "severe"
		"critical": return "critical"
	return severity


static func attack_family(action_name: String, damage_type: String = "", delivery_kind: String = "melee") -> Dictionary:
	var n := action_name.to_lower()
	var dt := damage_type.to_lower()
	var dk := delivery_kind.to_lower()

	if _has_any(n, ["bite", "snap", "maw", "mandible", "chew", "gnaw"]):
		return {"id": "bite", "label": "BITE", "verb": "bites"}
	if _has_any(n, ["claw", "talon", "rend", "rake", "clawed"]):
		return {"id": "claw", "label": "CLAW", "verb": "claws"}
	if _has_any(n, ["slash", "cleave", "swipe", "cut", "blade", "edge", "scythe"]):
		return {"id": "slash", "label": "SLASH", "verb": "slashes"}
	if _has_any(n, ["sting", "spike", "quill", "needle", "pierce", "spear", "lance", "impale"]):
		return {"id": "pierce", "label": "PIERCE", "verb": "pierces"}
	if _has_any(n, ["pulse", "shock", "arc", "zap", "discharge", "volt", "emp", "electric"]):
		return {"id": "electrical", "label": "ELECTRIC SHOCK", "verb": "shocks"}
	if _has_any(n, ["burn", "flame", "heat", "scorch", "thermal", "fire", "ember"]):
		return {"id": "heat", "label": "BURN", "verb": "burns"}
	if _has_any(n, ["acid", "corrosive", "dissolve", "chemical", "bile"]):
		return {"id": "corrosive", "label": "CORROSIVE SPLASH", "verb": "splashes"}
	if _has_any(n, ["spore", "gas", "toxin", "venom", "cloud", "miasma"]):
		return {"id": "toxin", "label": "TOXIN BURST", "verb": "bursts"}
	if _has_any(n, ["slam", "bump", "bash", "smash", "crush", "hammer", "club", "pound", "ram", "charge", "kick", "stomp", "shove", "impact"]):
		return {"id": "blunt", "label": "BLUNT STRIKE", "verb": "slams"}
	if _has_any(n, ["shot", "bolt", "beam", "slug", "round", "arrow", "lob", "projectile", "rifle", "cannon"]):
		return {"id": "projectile", "label": "SHOT", "verb": "shoots"}

	match dt:
		"cut": return {"id": "slash", "label": "SLASH", "verb": "slashes"}
		"pierce": return {"id": "pierce", "label": "PIERCE", "verb": "pierces"}
		"blunt": return {"id": "blunt", "label": "BLUNT STRIKE", "verb": "slams"}
		"heat": return {"id": "heat", "label": "BURN", "verb": "burns"}
		"electrical": return {"id": "electrical", "label": "ELECTRIC SHOCK", "verb": "shocks"}
		"corrosive": return {"id": "corrosive", "label": "CORROSIVE SPLASH", "verb": "splashes"}
		"biological", "spored":
			return {"id": "toxin", "label": "TOXIN BURST", "verb": "bursts"}
	if dk == "projectile" or dk == "beam":
		return {"id": "projectile", "label": "SHOT", "verb": "shoots"}
	return {"id": "blunt", "label": "IMPACT", "verb": "hits"}


static func pain_tier(local_dmg: int, severity: String = "", damage_type: String = "", state_delta: int = 0) -> Dictionary:
	if local_dmg <= 0:
		return {"label": "NONE", "rank": 0, "color": "#8f97a3", "note": "No pain — the impact was fully absorbed."}
	var score := float(local_dmg)
	match severity:
		"moderate": score += 3.0
		"severe": score += 7.0
		"critical": score += 11.0
	score += float(maxi(0, state_delta)) * 2.0
	match damage_type.to_lower():
		"electrical": score += 5.0
		"heat": score += 4.0
		"corrosive": score += 3.0
		"cut": score += 1.0
		"pierce": score += 1.0
	if score <= 2.0:
		return {"label": "STING", "rank": 1, "color": "#d9c27a", "note": "A sharp sting flares through the hit."}
	if score <= 5.0:
		return {"label": "ACHE", "rank": 2, "color": "#e8b04a", "note": "A dull, spreading ache."}
	if score <= 9.0:
		return {"label": "BURN", "rank": 3, "color": "#e8903a", "note": "Hot, searing pain."}
	if score <= 14.0:
		return {"label": "SEAR", "rank": 4, "color": "#e86a3a", "note": "Pain lances through your body."}
	if score <= 20.0:
		return {"label": "AGONY", "rank": 5, "color": "#e8483a", "note": "Agonizing pain — your body screams."}
	if score <= 28.0:
		return {"label": "SHOCK", "rank": 6, "color": "#f02838", "note": "Pain shock floods your senses."}
	return {"label": "OVERLOAD", "rank": 7, "color": "#ff1030", "note": "Trauma overload — you can barely stand."}


## Ordered capability families, most lethal/limiting first.
const CAP_PRIORITY: Array[String] = ["core", "locomotion", "senses", "attack", "spore_sac", "grip", "neural", "breathing", "posture"]


## Current, plain-language list of what the creature can no longer do.
static func incapacity_status(actor: Actor) -> Dictionary:
	var cannot: Array[String] = []
	var weakened: Array[String] = []
	if actor == null or actor.anatomy_state == null:
		return {"cannot": cannot, "weakened": weakened}
	if actor.is_dead:
		cannot.append("act — it is incapacitated")
		return {"cannot": cannot, "weakened": weakened}
	var cap_rank: Dictionary = {}
	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(actor)
	for rid in actor.anatomy_state.region_states.keys():
		var rs: Dictionary = actor.anatomy_state.region_states[rid]
		var st := String(rs.get("state", "normal"))
		var rank := int(state_meta(st).get("rank", 0))
		if rank <= 0:
			continue
		var weights: Dictionary = rs.get("capability_weights", {})
		if weights.is_empty():
			var grp := _cap_group(String(rs.get("structural_group", "")))
			if grp != "":
				weights = {grp: 1.0}
		for cap_k in weights.keys():
			var grp2 := _cap_group(String(cap_k))
			if grp2 == "":
				continue
			if rank > int(cap_rank.get(grp2, 0)):
				cap_rank[grp2] = rank
	for grp in CAP_PRIORITY:
		if not cap_rank.has(grp):
			continue
		var entry := _capability_consequence(grp, int(cap_rank[grp]), caps)
		if entry.is_empty():
			continue
		if String(entry.get("kind", "")) == "cannot":
			cannot.append(String(entry.get("text", "")))
		else:
			weakened.append(String(entry.get("text", "")))
	if bool(caps.get("special_attack_disabled", false)) \
			and not _list_has(cannot, "spore") and not _list_has(weakened, "spore"):
		cannot.append("use its special attack")
	if not bool(caps.get("can_charge_or_lunge", true)) \
			and not _list_has(cannot, "charge") and not _list_has(weakened, "charge"):
		weakened.append("limping — cannot charge or lunge")
	var cannot_out: Array[String] = []
	for i in range(mini(3, cannot.size())):
		cannot_out.append(cannot[i])
	var weak_out: Array[String] = []
	for i in range(mini(2, weakened.size())):
		weak_out.append(weakened[i])
	return {"cannot": cannot_out, "weakened": weak_out}


## One-sentence version for the after-hit toast.
static func incapacity_headline(actor: Actor) -> String:
	var inc := incapacity_status(actor)
	var cannot: Array = inc.get("cannot", [])
	if not cannot.is_empty():
		return "It can no longer %s." % String(cannot[0])
	var weak: Array = inc.get("weakened", [])
	if not weak.is_empty():
		return "It is %s." % String(weak[0]).split(" — ")[0]
	return ""


## What the specific struck body part means for the creature right now.
static func region_state_consequence(actor: Actor, region_id: String, new_state: String) -> String:
	if actor == null or actor.anatomy_state == null or region_id == "":
		return ""
	var rs := actor.anatomy_state.get_region(region_id)
	if rs.is_empty():
		return ""
	var rank := int(state_meta(new_state).get("rank", 0))
	if rank < 3:
		return ""
	var weights: Dictionary = rs.get("capability_weights", {})
	var best := ""
	var best_w := 0.0
	for k in weights.keys():
		var w := float(weights[k])
		if w > best_w:
			best_w = w
			best = _cap_group(String(k))
	if best == "":
		best = _cap_group(String(rs.get("structural_group", "")))
	var entry := _capability_consequence(best, rank, AnatomyCapabilityService.evaluate_actor_capabilities(actor))
	if entry.is_empty():
		return ""
	if String(entry.get("kind", "")) == "cannot":
		return "It can no longer %s." % String(entry.get("text", ""))
	return "It is now %s." % String(entry.get("text", "")).split(" — ")[0]


static func _capability_consequence(grp: String, rank: int, caps: Dictionary = {}) -> Dictionary:
	# "Cannot" wording is reserved for limits the combat/AI systems actually
	# enforce (see AnatomyCapabilityService). Everything else is a penalty and
	# must read as "weakened", or the UI lies about what the creature can do.
	var can_move := bool(caps.get("can_move", true))
	var blind := bool(caps.get("blind", false))
	var special_off := bool(caps.get("special_attack_disabled", false))
	match grp:
		"core":
			if rank >= 5:
				return {"kind": "weakened", "text": "barely holding together — its core is ruined"}
			if rank >= 4:
				return {"kind": "weakened", "text": "near collapse — its vital core is critical"}
			if rank >= 3:
				return {"kind": "weakened", "text": "badly hurt — its vital core is failing"}
		"locomotion":
			if rank >= 5 and not can_move:
				return {"kind": "cannot", "text": "move, charge or lunge"}
			if rank >= 5:
				return {"kind": "weakened", "text": "barely able to move — its legs are wrecked"}
			if rank >= 3:
				return {"kind": "weakened", "text": "limping — cannot charge or lunge"}
		"senses":
			if rank >= 5 and blind:
				return {"kind": "cannot", "text": "see or track you"}
			if rank >= 5:
				return {"kind": "weakened", "text": "nearly blind — its senses are ruined"}
			if rank >= 3:
				return {"kind": "weakened", "text": "inaccurate — its senses are damaged"}
		"attack":
			if rank >= 5:
				return {"kind": "weakened", "text": "striking weakly — its weapon limbs are ruined"}
			if rank >= 3:
				return {"kind": "weakened", "text": "striking weakly"}
		"spore_sac":
			if rank >= 5 and special_off:
				return {"kind": "cannot", "text": "use its spore attack"}
			if rank >= 5:
				return {"kind": "weakened", "text": "losing its spore attack"}
			if rank >= 3:
				return {"kind": "weakened", "text": "losing its spore attack"}
		"grip":
			if rank >= 5:
				return {"kind": "weakened", "text": "barely holding on — its grip is ruined"}
			if rank >= 3:
				return {"kind": "weakened", "text": "losing its grip"}
		"neural":
			if rank >= 5:
				return {"kind": "weakened", "text": "barely reacting — its nerves are ruined"}
			if rank >= 3:
				return {"kind": "weakened", "text": "disoriented — slow to react"}
		"breathing":
			if rank >= 5:
				return {"kind": "weakened", "text": "barely recovering its stamina"}
			if rank >= 3:
				return {"kind": "weakened", "text": "breathing raggedly"}
		"posture":
			if rank >= 3:
				return {"kind": "weakened", "text": "off balance — easier to stagger"}
	return {}


static func _cap_group(cap: String) -> String:
	match cap:
		"vision", "sensory_cluster":
			return "senses"
		"arm_force", "attack":
			return "attack"
		"grip", "weapon_stability":
			return "grip"
		"breathing", "respiratory":
			return "breathing"
		"protection", "stabilizer":
			return ""
		"core", "locomotion", "spore_sac", "neural", "posture":
			return cap
	return ""


static func _list_has(list: Array[String], needle: String) -> bool:
	for item in list:
		if item.contains(needle):
			return true
	return false


static func format_incoming(ev: PresentationEvent) -> String:
	if ev == null:
		return ""
	var m: Dictionary = ev.extra
	var fam := attack_family(String(m.get("action_name", ev.cause_name)), String(m.get("damage_type", String(ev.effect_type))), String(m.get("delivery_kind", "melee")))
	var rname := String(m.get("region_name", ev.cause_name))
	var local_dmg := int(m.get("local_dmg", ev.amount))
	var old_state := String(m.get("old_state", "normal"))
	var new_state := String(m.get("new_state", "normal"))
	var integ := int(m.get("integrity", 0))
	var max_i := maxi(1, int(m.get("max_integrity", 1)))
	var injury := String(m.get("injury_title", ""))
	var severity := severity_label(String(m.get("injury_severity", "")))
	var new_meta := state_meta(new_state)
	var pain := pain_tier(local_dmg, String(m.get("injury_severity", "")), String(m.get("damage_type", "")), state_meta(new_state).get("rank", 0) - state_meta(old_state).get("rank", 0))

	var head := ""
	if ev.source_name != "":
		head = "[color=#8f97a3]%s[/color] " % ev.source_name
	head += "[b][color=#ff6a5a]%s[/color][/b] [color=#8f97a3]—[/color] [b][color=#ffd0c8]%s[/color][/b]" % [fam.label, rname if rname != "" else ev.cause_name]
	head += "   [color=%s][b]PAIN %s[/b][/color]" % [String(pain["color"]), String(pain["label"])]
	if local_dmg > 0:
		head += " [color=#8f97a3](-%d body)[/color]" % local_dmg

	var detail: Array[String] = []
	if injury != "":
		var inj_txt := injury
		if severity != "":
			inj_txt += " (%s)" % severity
		detail.append(inj_txt)
	if bool(m.get("injury_bleeding", false)):
		detail.append("[color=#e84a4a]Bleeding %d/turn[/color]" % maxi(1, int(m.get("bleed_rate", 1))))
	if old_state != new_state:
		detail.append("[color=%s][b]%s[/b][/color] (%d/%d integrity)" % [String(new_meta["color"]), String(new_meta["label"]), integ, max_i])
	else:
		detail.append("%d/%d integrity" % [integ, max_i])

	var armor: Dictionary = m.get("armor", {})
	var absorbed := int(m.get("absorbed_damage", armor.get("absorbed_damage", 0)))
	if bool(armor.get("is_armored", false)) and absorbed > 0:
		detail.append("[color=#7fb8e8]%s absorbed %d[/color]" % [String(armor.get("armor_name", "Armor")), absorbed])
	var vital_hits := _string_list(m.get("vital_impacted", []))
	if not vital_hits.is_empty():
		detail.append("[color=#ff7a5a][b]VITAL: %s[/b][/color]" % ", ".join(vital_hits))

	var lines: Array[String] = [head]
	if not detail.is_empty():
		lines.append(" · ".join(detail))

	var eff := String(m.get("effect_summary", ""))
	if eff != "":
		lines.append("[color=#e8bc52]%s[/color]" % eff)
	lines.append("[color=#8f97a3]%s[/color]" % String(pain["note"]))
	return "\n".join(lines)


static func format_outgoing(ev: PresentationEvent, target: Actor = null) -> String:
	if ev == null:
		return ""
	var m: Dictionary = ev.extra
	var fam := attack_family(String(m.get("action_name", ev.cause_name)), String(m.get("damage_type", String(ev.effect_type))), String(m.get("delivery_kind", "melee")))
	var rname := String(m.get("region_name", ev.cause_name))
	var new_state := String(m.get("new_state", "normal"))
	var new_meta := state_meta(new_state)
	var injury := String(m.get("injury_title", ""))
	var severity := severity_label(String(m.get("injury_severity", "")))
	var head := "[b][color=#7fe3c4]YOUR %s[/color][/b] [color=#8f97a3]→[/color] [b]%s[/b]" % [fam.label, rname if rname != "" else ev.cause_name]
	if new_state != "normal":
		head += "   [color=%s][b]%s[/b][/color]" % [String(new_meta["color"]), String(new_meta["label"])]

	var detail: Array[String] = []
	if injury != "":
		var inj_txt := injury
		if severity != "":
			inj_txt += " (%s)" % severity
		detail.append(inj_txt)
	if bool(m.get("injury_bleeding", false)):
		detail.append("[color=#e84a4a]Bleeding %d/turn[/color]" % maxi(1, int(m.get("bleed_rate", 1))))
	var armor: Dictionary = m.get("armor", {})
	if bool(armor.get("is_armored", false)):
		var outcome := String(armor.get("outcome", "absorbed")).to_upper()
		detail.append("[color=#7fb8e8]%s %s[/color]" % [String(armor.get("armor_name", "Armor")), outcome])

	var lines: Array[String] = [head]
	if not detail.is_empty():
		lines.append(" · ".join(detail))
	var hint := exploit_hint_for_region(target, String(m.get("region_id", "")), new_state)
	if hint != "":
		lines.append("[color=#e8bc52]%s[/color]" % hint)
	if new_state != "normal" and new_state != String(m.get("old_state", "normal")):
		var just := region_state_consequence(target, String(m.get("region_id", "")), new_state)
		if just != "":
			lines.append("[b][color=#ff9a86]%s[/color][/b]" % just)
	return "\n".join(lines)


static func format_deflected(ev: PresentationEvent) -> String:
	if ev == null:
		return ""
	var player_hit := ev.target_id == "player"
	var cause := String(ev.cause_name)
	if cause == "":
		cause = "Guard"
	var target_name := String(ev.target_name)
	if player_hit:
		var region := String(ev.extra.get("region_name", ""))
		var absorbed := int(ev.extra.get("absorbed", ev.amount))
		var line := "[b][color=#8fc8ff]BLOCKED[/color][/b] [color=#8f97a3]—[/color] [b]%s[/b] turned the blow aside" % cause
		if region != "":
			line += " on %s" % region
		if absorbed > 0:
			line += " (%d absorbed)" % absorbed
		return line + "."
	if ev.source_id == "player":
		if String(ev.presentation_key) == "parry" or cause == "PARRIED":
			return "[b][color=#8fc8ff]PARRY[/color][/b] [color=#8f97a3]—[/color] you turn aside [b]%s[/b]'s strike." % target_name
		return "[b][color=#8fc8ff]DEFLECTED[/color][/b] [color=#8f97a3]—[/color] [b]%s[/b] catches your blow (%s)." % [target_name, cause]
	return ""


static func format_missed(ev: PresentationEvent) -> String:
	if ev == null:
		return ""
	if ev.target_id == "player":
		return "[b][color=#8fc8ff]EVADED[/color][/b] [color=#8f97a3]—[/color] %s's attack misses you." % (ev.source_name if ev.source_name != "" else "The enemy")
	if ev.source_id == "player":
		var reason := String(ev.extra.get("reason", "no opening"))
		return "[b][color=#e8bc52]MISS[/color][/b] [color=#8f97a3]—[/color] your strike finds no opening on [b]%s[/b] (%s)." % [ev.target_name, reason]
	return ""


static func wound_summary(actor: Actor, max_items: int = 4, bbcode: bool = true) -> String:
	if actor == null or actor.anatomy_state == null:
		return ""
	var wounds: Array[Dictionary] = []
	for rid in actor.anatomy_state.region_states.keys():
		var rs: Dictionary = actor.anatomy_state.region_states[rid]
		var st := String(rs.get("state", "normal"))
		if st == "normal":
			continue
		var meta := state_meta(st)
		wounds.append({
			"name": String(rs.get("display_name", rid)),
			"state": st,
			"rank": int(meta.get("rank", 0)),
			"integrity": int(rs.get("integrity", 0)),
			"max_integrity": maxi(1, int(rs.get("max_integrity", 1))),
			"color": String(meta.get("color", "#8f97a3")),
		})
	wounds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("rank", 0)) > int(b.get("rank", 0))
	)
	if wounds.is_empty():
		return "No visible wounds."
	var parts: Array[String] = []
	for i in range(mini(max_items, wounds.size())):
		var w: Dictionary = wounds[i]
		if bbcode:
			parts.append("%s [color=%s]%s[/color] %d/%d" % [String(w["name"]), String(w["color"]), String(state_meta(String(w["state"])).get("label", "")), int(w["integrity"]), int(w["max_integrity"])])
		else:
			parts.append("%s %s %d/%d" % [String(w["name"]), String(state_meta(String(w["state"])).get("label", "")), int(w["integrity"]), int(w["max_integrity"])])
	var txt := " · ".join(parts)
	if wounds.size() > max_items:
		if bbcode:
			txt += " [color=#8f97a3]+%d more[/color]" % (wounds.size() - max_items)
		else:
			txt += " +%d more" % (wounds.size() - max_items)
	return txt


static func weak_points(actor: Actor, max_items: int = 2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if actor == null or actor.anatomy_state == null or actor.is_dead:
		return out
	if actor.anatomy_state.discovery_tier == "uninspected":
		return out
	var scored: Array[Dictionary] = []
	for rid in actor.anatomy_state.region_states.keys():
		var rs: Dictionary = actor.anatomy_state.region_states[rid]
		if bool(rs.get("rolls_up_to_parent", false)) and not bool(rs.get("is_vital", false)):
			continue
		var vis := String(rs.get("visibility_tier", "visible"))
		if vis == "analysis_only" and not actor.anatomy_state.discovery_tier in ["characterized", "studied"]:
			continue
		var cw: Dictionary = rs.get("capability_weights", {})
		var is_vital := bool(rs.get("is_vital", false))
		var mode := ""
		var reason := ""
		var score := 0.0
		if is_vital or float(cw.get("core", 0.0)) > 0.0:
			mode = "kill"
			reason = "lethal core"
			score += 100.0
		if float(cw.get("neural", 0.0)) > 0.0:
			mode = "kill" if mode == "" else "kill"
			reason = "neural collapse" if reason == "" else reason + " / neural collapse"
			score += 70.0
		if float(cw.get("spore_sac", 0.0)) > 0.0:
			if mode == "":
				mode = "disable"
			reason = "chokes spore attacks" if reason == "" else reason + " / chokes spores"
			score += 45.0
		if float(cw.get("locomotion", 0.0)) > 0.0:
			if mode == "":
				mode = "disable"
			reason = "cripples movement" if reason == "" else reason
			score += 40.0
		if float(cw.get("arm_force", 0.0)) > 0.0 or float(cw.get("grip", 0.0)) > 0.0 or float(cw.get("weapon_stability", 0.0)) > 0.0:
			if mode == "":
				mode = "disable"
			reason = "disarms its strikes" if reason == "" else reason
			score += 35.0
		if float(cw.get("vision", 0.0)) > 0.0 or float(cw.get("sensory_cluster", 0.0)) > 0.0 or float(cw.get("breathing", 0.0)) > 0.0:
			if mode == "":
				mode = "disable"
			reason = "blinds / chokes it" if reason == "" else reason
			score += 30.0
		if score <= 0.0:
			continue
		var st := String(rs.get("state", "normal"))
		if st in ["impaired", "severely_impaired", "critical"]:
			score += 20.0
			reason += " (already damaged)"
		elif st in ["disabled", "destroyed"]:
			score += 30.0
			reason = "finish it — already " + String(state_meta(st).get("short", st)).to_lower()
		var teval := AnatomicalHitResolver.evaluate_zone_targetability(null, actor, rid, null)
		var targetable := bool(teval.get("targetable", false))
		if not targetable:
			score -= 15.0
			reason += " [guarded: %s]" % String(teval.get("reason", "exposed only from flank"))
		scored.append({
			"id": rid,
			"name": String(rs.get("display_name", rid)),
			"mode": mode,
			"reason": reason,
			"targetable": targetable,
			"score": score,
		})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("score", 0.0)) > float(b.get("score", 0.0))
	)
	for i in range(mini(max_items, scored.size())):
		out.append(scored[i])
	return out


static func weak_point_line(actor: Actor, max_items: int = 2) -> String:
	if actor == null or actor.anatomy_state == null or actor.is_dead:
		return ""
	if actor.anatomy_state.discovery_tier == "uninspected":
		return "Anatomy unknown — [Inspect] it to map weak points."
	var wps := weak_points(actor, max_items)
	if wps.is_empty():
		return "No exploitable weak point mapped."
	var parts: Array[String] = []
	for w in wps:
		var mode := String(w.get("mode", "disable")).to_upper()
		parts.append("[b]%s[/b] [color=#8f97a3](%s — %s)[/color]" % [String(w.get("name", "")), mode, String(w.get("reason", ""))])
	return " · ".join(parts)


static func weak_point_text(actor: Actor, max_items: int = 2) -> String:
	if actor == null or actor.anatomy_state == null or actor.is_dead:
		return ""
	if actor.anatomy_state.discovery_tier == "uninspected":
		return "Anatomy unknown — inspect it to map weak points."
	var wps := weak_points(actor, max_items)
	if wps.is_empty():
		return "No exploitable weak point mapped."
	var parts: Array[String] = []
	for w in wps:
		parts.append("%s (%s — %s)" % [String(w.get("name", "")), String(w.get("mode", "disable")).to_upper(), String(w.get("reason", ""))])
	return " · ".join(parts)


static func exploit_hint_for_region(actor: Actor, region_id: String, new_state: String) -> String:
	if actor == null or actor.anatomy_state == null or region_id == "":
		return ""
	var rs := actor.anatomy_state.get_region(region_id)
	if rs.is_empty():
		return ""
	var cw: Dictionary = rs.get("capability_weights", {})
	if new_state in ["disabled", "destroyed"]:
		if bool(rs.get("is_vital", false)) or float(cw.get("core", 0.0)) > 0.0:
			return "Exploit: %s is destroyed — the creature is collapsing." % String(rs.get("display_name", region_id))
		return "Exploit: %s is disabled — press the advantage or finish another limb." % String(rs.get("display_name", region_id))
	if float(cw.get("locomotion", 0.0)) > 0.0:
		return "Exploit: movement crippled — it can no longer charge or lunge cleanly."
	if float(cw.get("arm_force", 0.0)) > 0.0 or float(cw.get("grip", 0.0)) > 0.0:
		return "Exploit: its strikes are weakened — trade blows now."
	if float(cw.get("vision", 0.0)) > 0.0 or float(cw.get("sensory_cluster", 0.0)) > 0.0:
		return "Exploit: senses damaged — its accuracy and sight are failing."
	if float(cw.get("spore_sac", 0.0)) > 0.0:
		return "Exploit: spore sac ruptured — its ranged attacks are disrupted."
	return ""


static func _state_rank(state: String) -> int:
	return int(state_meta(state).get("rank", 0))


static func _has_any(text: String, needles: Array) -> bool:
	for n in needles:
		if text.contains(String(n)):
			return true
	return false


static func _string_list(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for v in (raw as Array):
			out.append(String(v))
	return out
