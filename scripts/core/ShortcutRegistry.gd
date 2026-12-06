class_name ShortcutRegistry
extends RefCounted

const SHORTCUTS := [
	{"action": "move_up", "key": "W / Up", "label": "Move North / Aim", "context": "world_or_target"},
	{"action": "move_down", "key": "S / Down", "label": "Move South / Aim", "context": "world_or_target"},
	{"action": "move_left", "key": "A / Left", "label": "Move West / Aim", "context": "world_or_target"},
	{"action": "move_right", "key": "D / Right", "label": "Move East / Aim", "context": "world_or_target"},
	{"action": "toggle_run", "key": "R", "label": "Toggle Run Mode", "context": "world"},
	{"action": "dash_mode", "key": "Shift+Dir / X", "label": "Dash (18 Stm)", "context": "world"},
	{"action": "recover_stamina", "key": "F", "label": "Catch Breath (Recover Stamina)", "context": "world"},
	{"action": "wait_turn", "key": "Space", "label": "Wait / Confirm Target", "context": "world_or_target"},
	{"action": "interact", "key": "E", "label": "Interact", "context": "world"},
	{"action": "inspect_toggle", "key": "I", "label": "Inspect Mode", "context": "world"},
	{"action": "inspect", "key": "Tab", "label": "Cycle Target / Inspect", "context": "world_or_target"},
	{"action": "cycle_zone", "key": "Z", "label": "Cycle Anatomical Hit Zone", "context": "target"},
	{"action": "body_inspector", "key": "B", "label": "Body Anatomy Diagram", "context": "world"},
	{"action": "controls_reference", "key": "C", "label": "Controls Reference", "context": "any"},
	{"action": "cancel", "key": "Esc / RMB", "label": "Cancel Targeting / Close", "context": "any"},
	{"action": "ability_1", "key": "1 - 6", "label": "Weapon Art Quick Slots", "context": "world"},
	{"action": "use_medkit", "key": "H", "label": "Use Field Medkit", "context": "world"},
	{"action": "use_bandage", "key": "K", "label": "Apply Hemostatic Bandage (Stop Bleed)", "context": "world"},
	{"action": "use_repair_kit", "key": "T", "label": "Use Armor Patch Kit (+22 Durability)", "context": "world"},
	{"action": "use_smoke", "key": "G", "label": "Throw Smoke Canister", "context": "world"},
	{"action": "use_suppressant", "key": "J", "label": "Use Spore Suppressant", "context": "world"},
	{"action": "open_map", "key": "M", "label": "Sector Map", "context": "world"},
	{"action": "target_diag", "key": "F3", "label": "Target Coordinate Diagnostics (Debug)", "context": "debug"},
]

static var _synced: bool = false


static func ensure_input_map() -> void:
	if _synced:
		return
	_synced = true

	# Reassign R cleanly from legacy reload_weapon to toggle_run, and F from legacy firearm_action to recover_stamina
	_bind_single_key("toggle_run", KEY_R)
	_bind_single_key("recover_stamina", KEY_F)
	_bind_single_key("dash_mode", KEY_X)
	_bind_single_key("inspect_toggle", KEY_I)
	_bind_single_key("body_inspector", KEY_B)
	_bind_single_key("controls_reference", KEY_C)
	_bind_single_key("target_diag", KEY_F3)
	_bind_single_key("open_inventory", KEY_P if FeatureFlags.is_combat_first_mode() else KEY_I)
	_bind_single_key("art_slot_4", KEY_4)
	_bind_single_key("art_slot_5", KEY_5)
	_bind_single_key("art_slot_6", KEY_6)


static func _bind_single_key(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	else:
		InputMap.action_erase_events(action_name)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	InputMap.action_add_event(action_name, ev)


static func get_shortcut_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in SHORTCUTS:
		if String(s.get("context", "")) == "debug" and not FeatureFlags.show_debug_combat_panel():
			continue
		out.append(s.duplicate())
	return out


static func get_context_hint(mode: int, run_active: bool, has_adjacent_interactable: bool = false) -> String:
	match mode:
		1, 2, 3: # ACTION_SELECTED / TARGETING_ACTOR / TARGETING_CELL
			return "Click Target / Enter Confirm · Tab Enemy · Z Hit Zone · Esc Cancel"
		4: # DIRECTION_PREVIEW
			return "WASD / Click Direction · Enter Confirm · Esc Cancel"
		5: # DASH_PREVIEW
			return "WASD / Arrows Aim · Enter / Click Dash · Esc Cancel"
		6: # INSPECT
			return "Click Body Diagram · Esc / RMB Close Inspect"
		_:
			var parts: Array[String] = ["WASD Move"]
			parts.append("R Run [ON]" if run_active else "R Run")
			parts.append("Shift+Dir Dash")
			if has_adjacent_interactable:
				parts.append("E Interact")
			parts.append("I Inspect · B Body · C Controls")
			return " · ".join(parts)


static func validate_no_conflicts() -> Array[String]:
	var errs: Array[String] = []
	var seen_world_keys: Dictionary = {}
	for s in SHORTCUTS:
		var ctx := String(s.get("context", ""))
		var key := String(s.get("key", ""))
		if ctx in ["world", "world_or_target", "any"]:
			if seen_world_keys.has(key):
				errs.append("Shortcut conflict on key '%s': %s vs %s" % [key, seen_world_keys[key], s.get("action")])
			else:
				seen_world_keys[key] = String(s.get("action", ""))
	return errs
