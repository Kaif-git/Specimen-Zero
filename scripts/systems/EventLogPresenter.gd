class_name EventLogPresenter
extends RefCounted

static var _last_group_key: String = ""
static var _last_group_turn: int = -1


static func reset_grouping() -> void:
	_last_group_key = ""
	_last_group_turn = -1


static func format_event(ev: PresentationEvent) -> String:
	if ev == null:
		return ""

	var src := "Your" if ev.source_id == "player" else (ev.source_name if ev.source_name != "" else "An enemy")
	var src_subj := "You" if ev.source_id == "player" else (ev.source_name if ev.source_name != "" else "An enemy")
	var tgt := "you" if ev.target_id == "player" else (ev.target_name if ev.target_name != "" else "the target")
	var dtype := String(ev.effect_type) if ev.effect_type != &"" else "physical"

	match ev.event_type:
		&"projectile_fired":
			return "" # Logged together with damage/block result to avoid double lines
		&"projectile_blocked":
			var block_name := String(ev.extra.get("blocker", "cover"))
			return "%s %s shot is blocked by %s." % [src, ev.cause_name, block_name]
		&"melee_performed":
			return "" # Damage/push/interrupt events supply exact consequence
		&"damage_applied":
			if ev.target_id == "player":
				return "%s hits you with %s for %d %s damage." % [ev.source_name if ev.source_name != "" else ev.cause_name, ev.cause_name, ev.amount, dtype]
			if ev.source_id == "player":
				return "Your %s hits %s for %d %s damage." % [ev.cause_name, tgt, ev.amount, dtype]
			return "%s takes %d %s damage from %s." % [ev.target_name, ev.amount, dtype, ev.cause_name]
		&"actor_staggered":
			return "%s is staggered and loses its next wind-up." % ev.target_name
		&"actor_interrupted":
			return "%s %s interrupts %s's %s." % [src, ev.cause_name, tgt, String(ev.extra.get("interrupted_label", "attack"))]
		&"actor_pushed":
			if bool(ev.extra.get("slid_ice", false)):
				return "%s pushes %s across ice, sliding an extra tile." % [src_subj, tgt]
			return "%s pushes %s back 1 tile." % [src_subj, tgt]
		&"actor_healed":
			return "%s restores %d HP." % [ev.cause_name, ev.amount]
		&"field_created":
			var gk := "fc|%s|%s" % [String(ev.cause_id), String(ev.effect_type)]
			if _last_group_turn == ev.turn_index and _last_group_key == gk:
				return ""
			_last_group_turn = ev.turn_index
			_last_group_key = gk
			return "%s creates %s across %d tile(s)." % [ev.source_name if ev.source_name != "" else ev.cause_name, String(ev.effect_type).replace("_", " "), maxi(1, ev.affected_cells.size())]
		&"field_affected_actor":
			return "%s affects %s (%d %s damage)." % [ev.cause_name, tgt, ev.amount, dtype]
		&"object_powered":
			return "Power reaches %s; it is now active." % ev.target_name
		&"remains_created":
			return "%s collapses. Its remains can be inspected." % ev.target_name
		&"remains_inspected":
			return "Inspected %s remains (%s)." % [ev.target_name, String(ev.extra.get("condition", "Unknown"))]
		&"sample_recovered":
			return "Recovered %d %s into your sealed specimen container." % [ev.amount, ev.target_name]
		&"specimen_captured":
			return "Contained live %s inside %s." % [ev.target_name, ev.cause_name]
		&"specimen_container_sealed":
			return "Sealed specimen container with %s." % ev.target_name
	return ""
