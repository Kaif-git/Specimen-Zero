class_name Actor
extends Node2D

const TILE_SIZE := 16
const CombatFeedbackFmt := preload("res://scripts/systems/CombatFeedbackFormatter.gd")

var entity_id: String = ""
var data: ActorData
var is_player: bool = false
var spawn_order: int = 0
var grid_pos: Vector2i = Vector2i.ZERO
var facing: Vector2i = Vector2i(0, 1)
var current_hp: int = 100
var max_hp: int = 100
var readiness: int = 0
var next_ready_tick: int = 0
var individual_seed: int = 0
var behavior_trait: String = ""
var sight_range_mod: int = 0
var special_range_mod: int = 0
var runtime_tags: Array[StringName] = []
var posture: int = 40
var max_posture: int = 40
var posture_state: String = "steady" # steady | pressured | staggered | downed | recovering
var guard_turns: int = 0
var guard_dir: Vector2i = Vector2i.ZERO
var brace_turns: int = 0
var brace_dir: Vector2i = Vector2i.ZERO
var opening_turns: int = 0
var attributes: AttributeComponent
var stamina: StaminaComponent
var anatomy_state: AnatomyState
## True once this actor's body has been bound to the campaign save for the
## current run. Re-syncing mid-run (level-up, stat refresh) must not rebuild
## the body from the stale pre-run snapshot: that silently healed injuries.
var anatomy_bound_to_campaign: bool = false
var ability_cooldowns: Dictionary = {}   # legacy/cooldown storage
var status_effects: Dictionary = {}      # status_id -> {"duration": int, "just_applied": bool}
var alerted: bool = false
var has_last_known_player_pos: bool = false
var last_known_player_pos: Vector2i = Vector2i(-1, -1)
var ai_state: String = "idle"
var intent_text: String = "Dormant"
var pending_telegraph: Dictionary = {}   # {"attack_id": String, "pattern": String, "label": String, "cells": Array[Vector2i], "damage": int, "status": String, "dir": Vector2i}
var special_cooldown: int = 0
var recovering_turns: int = 0
var is_dead: bool = false

# v1.0 Combat Opportunity, Intent, Parry & Injury History
var combat_state: String = "FREE" # FREE | WINDING_UP | COMMITTED | RESOLVING | RECOVERING | STAGGERED | PARRIED | DISABLED
var combat_state_until_tick: int = 0
var combat_state_source: String = ""
var recovery_until_tick: int = 0
var parry_active_until_tick: int = 0
var parry_arc_dir: Vector2i = Vector2i.ZERO
var parry_art_id: StringName = &""
var stagger_immunity_until_tick: int = 0
var current_intent: Dictionary = {}
var bleed_state: Dictionary = {} # {"severity": int, "pulses_left": int, "dmg_per_pulse": int, "source": String}
var action_history: Array[Dictionary] = []

# v1.4 Persistent Ecosystem Individual Links
var individual_id: String = ""
var life_stage: String = "adult"
var preservation_state: String = "wild"
var ecosystem_mutation_ids: Array[String] = []
var assigned_room_id: String = ""

# v1.5 Motive, Faction & Territory AI State
var current_motive: StringName = &""
var faction_id: StringName = &""
var territory_anchor: Vector2i = Vector2i(-999, -999)

var sprite: Sprite2D
var hp_bar_bg: ColorRect
var hp_bar_fill: ColorRect
var status_badge: Node2D
var condition_pips: Node2D


func setup(p_entity_id: String, p_data: ActorData, p_pos: Vector2i, p_is_player: bool, p_spawn_order: int = 0, p_max_hp_override: int = -1, p_ind_seed: int = 0) -> void:
	entity_id = p_entity_id
	data = p_data
	grid_pos = p_pos
	is_player = p_is_player
	spawn_order = p_spawn_order
	readiness = 0
	next_ready_tick = 0
	var use_seed := p_ind_seed if p_ind_seed > 0 else absi((p_entity_id + String(p_data.id)).hash())
	CreatureGenerator.apply_individual_generation(self, use_seed)
	max_hp = p_max_hp_override if p_max_hp_override > 0 else p_data.max_hp
	current_hp = max_hp

	_build_visuals()
	sync_visual_position(false, true)
	refresh_badges()


func sync_from_campaign_state() -> void:
	if not is_player:
		return
	ContentRegistry.ensure_loaded()
	if attributes == null:
		attributes = AttributeComponent.new()
	attributes.setup(CampaignState.player_strength, CampaignState.player_speed, CampaignState.player_stamina_attr)
	max_hp = CampaignState.get_max_hp()
	current_hp = mini(current_hp, max_hp)
	if stamina == null:
		stamina = StaminaComponent.new()
	stamina.setup(CampaignState.get_max_stamina())
	if CampaignState.run_active and CampaignState.run_player_stamina > 0:
		stamina.current_stamina = clampi(CampaignState.run_player_stamina, 0, stamina.max_stamina)
	var anat_def := ContentRegistry.get_anatomy(&"anatomy_humanoid")
	if not anatomy_bound_to_campaign:
		if not CampaignState.player_anatomy_dict.is_empty():
			anatomy_state = AnatomyState.from_dict(CampaignState.player_anatomy_dict, anat_def)
		elif anatomy_state == null:
			anatomy_state = AnatomyState.create_from_definition(anat_def)
		anatomy_bound_to_campaign = true
	# Keep the campaign snapshot in step with the live body so HQ/medical views
	# and any later save see the same injuries the run is actually playing with.
	if anatomy_state != null:
		CampaignState.player_anatomy_dict = anatomy_state.to_dict()


# --- Sec 12.3 Common Combat Actor Interface ---

func get_combat_stats() -> Dictionary:
	return {
		"hp": current_hp,
		"max_hp": max_hp,
		"stamina": stamina.current_stamina if stamina != null else 0,
		"max_stamina": stamina.max_stamina if stamina != null else 0,
		"strength": attributes.strength if attributes != null else 5,
		"speed": attributes.speed if attributes != null else 5,
		"stamina_attr": attributes.stamina_attr if attributes != null else 5,
		"posture": posture,
		"max_posture": max_posture,
		"posture_state": posture_state,
	}


func get_anatomy_state() -> AnatomyState:
	return anatomy_state


func get_facing() -> Vector2i:
	return facing


func set_facing_from_delta(delta: Vector2i) -> void:
	if delta == Vector2i.ZERO:
		return
	if absi(delta.x) >= absi(delta.y):
		facing = Vector2i(signi(delta.x), 0)
	else:
		facing = Vector2i(0, signi(delta.y))


func get_position_cell() -> Vector2i:
	return grid_pos


func get_available_actions() -> Array[WeaponArtData]:
	return WeaponArtResolver.get_active_weapon_arts(self) if is_player else []


func can_pay_stamina(cost: int) -> bool:
	return stamina == null or stamina.can_pay(cost)


func apply_condition(cond_id: String) -> void:
	if anatomy_state != null and cond_id != "" and not anatomy_state.active_conditions.has(cond_id):
		anatomy_state.active_conditions.append(cond_id)


func get_overall_body_status() -> Dictionary:
	if anatomy_state == null:
		return {
			"tier": "dead" if is_dead else "operational",
			"label": "Destroyed" if (is_dead and data != null and data.get_resolved_category() == &"mechanical") else ("Dead" if is_dead else "Operational"),
			"color_hex": "#e85252" if is_dead else "#48d888",
			"critical_vitals": 0,
			"cause": "",
		}
	var def := ContentRegistry.get_anatomy(anatomy_state.definition_id)
	return anatomy_state.get_overall_body_status(def)


func get_operational_state() -> Dictionary:
	return SurvivalResolver.evaluate_survival(self)


func get_armor_slots() -> Dictionary:
	return ProtectionResolver.get_player_armor_slots() if is_player else {}


func is_region_armored(region_id: String) -> bool:
	if is_player:
		return not ProtectionResolver.get_player_armor_for_region(region_id, self).is_empty()
	if anatomy_state != null and anatomy_state.region_states.has(region_id):
		var rs: Dictionary = anatomy_state.region_states[region_id]
		return int(rs.get("cut_armor", 0)) > 0 or int(rs.get("pierce_armor", 0)) > 0 or int(rs.get("blunt_armor", 0)) > 0
	return false


func is_defeated() -> bool:
	if is_dead:
		return true
	if anatomy_state != null:
		var def := ContentRegistry.get_anatomy(anatomy_state.definition_id)
		var vf := anatomy_state.check_vital_failure(def)
		if bool(vf.get("failed", false)):
			return true
		if is_player:
			return false
	return current_hp <= 0


func get_sight_range() -> int:
	var base := data.sight_range if data != null else 8
	base += sight_range_mod
	if anatomy_state != null:
		var caps := AnatomyCapabilityService.evaluate_actor_capabilities(self)
		if bool(caps.get("blind", false)):
			# Fully destroyed sensory tissue: only reacts to what is touching it.
			return 1
		var delta := int(caps.get("sight_range_delta", 0))
		if delta == 0:
			delta = -BodyConditionResolver.get_sight_range_penalty(anatomy_state)
		base += delta
	if is_player and CampaignState.run_equipped_modifications.has("targeting_optic"):
		base += 1
	return maxi(2, base)


func update_posture(posture_dmg: int) -> Dictionary:
	if posture_dmg <= 0:
		return {"changed": false, "state": posture_state}
	var old_st := posture_state
	posture = maxi(0, posture - posture_dmg)
	if posture <= 0:
		posture_state = "staggered"
	elif float(posture) <= float(max_posture) * 0.4:
		posture_state = "pressured"
	return {"changed": posture_state != old_st, "old_state": old_st, "state": posture_state, "posture": posture}


func recover_posture(amount: int) -> void:
	posture = mini(max_posture, posture + maxi(0, amount))
	if posture_state in ["staggered", "recovering"] and float(posture) >= float(max_posture) * 0.6:
		posture_state = "steady"
	elif posture_state == "pressured" and float(posture) >= float(max_posture) * 0.75:
		posture_state = "steady"


func _build_visuals() -> void:
	sprite = Sprite2D.new()
	sprite.texture = data.sprite if data.sprite != null else AssetRegistry.resolve_texture(data.sprite_id)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	if sprite.texture != null:
		var sz := sprite.texture.get_size()
		if sz.x > TILE_SIZE or sz.y > TILE_SIZE:
			sprite.offset = Vector2((TILE_SIZE - sz.x) * 0.5, TILE_SIZE - sz.y)
	add_child(sprite)

	hp_bar_bg = ColorRect.new()
	hp_bar_bg.size = Vector2(14, 2)
	hp_bar_bg.position = Vector2(1, -3)
	hp_bar_bg.color = Color(0.08, 0.08, 0.10, 0.9)
	hp_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar_bg.visible = false
	add_child(hp_bar_bg)

	hp_bar_fill = ColorRect.new()
	hp_bar_fill.size = Vector2(14, 2)
	hp_bar_fill.position = Vector2(1, -3)
	hp_bar_fill.color = Color(0.86, 0.28, 0.26, 0.95) if not is_player else Color(0.28, 0.84, 0.52, 0.95)
	hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar_fill.visible = false
	add_child(hp_bar_fill)

	status_badge = Node2D.new()
	status_badge.position = Vector2(0, -10)
	add_child(status_badge)

	condition_pips = Node2D.new()
	condition_pips.position = Vector2.ZERO
	add_child(condition_pips)


func sync_visual_position(animate: bool = true, reduced_anim: bool = false) -> void:
	var target := Vector2(grid_pos * TILE_SIZE)
	if not animate or reduced_anim:
		position = target
		return
	var tw := create_tween()
	tw.tween_property(self, "position", target, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func flash_hit(col: Color) -> void:
	if not is_instance_valid(sprite):
		return
	sprite.modulate = col
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color.WHITE, 0.12)


func refresh_badges() -> void:
	# v1.3: Hide generic overhead HP bar (body condition + armor + vital alerts replace HP bars)
	if is_instance_valid(hp_bar_bg) and is_instance_valid(hp_bar_fill):
		hp_bar_bg.visible = false
		hp_bar_fill.visible = false
	if is_instance_valid(status_badge):
		for c in status_badge.get_children():
			c.queue_free()
		var idx := 0
		for sid in status_effects.keys():
			if int(status_effects[sid].get("duration", 0)) <= 0:
				continue
			var sdata := ContentRegistry.get_status(StringName(sid))
			var ico := Sprite2D.new()
			var icon_id := sdata.icon_id if sdata != null else ("status_" + String(sid))
			ico.texture = PixelSprites.get_sprite(icon_id)
			ico.scale = Vector2(0.5, 0.5)
			ico.position = Vector2(idx * 8, 0)
			ico.centered = false
			status_badge.add_child(ico)
			idx += 1
	_refresh_condition_pips()


func _refresh_condition_pips() -> void:
	# v1.3: No HP bars. Enemies show injury pips coloured by body-region state.
	if not is_instance_valid(condition_pips):
		return
	for c in condition_pips.get_children():
		c.queue_free()
	if is_player or anatomy_state == null:
		return
	var wounded: Array[Dictionary] = []
	for rid in anatomy_state.region_states.keys():
		var rs: Dictionary = anatomy_state.region_states[rid]
		var st := String(rs.get("state", "normal"))
		if st == "normal":
			continue
		var meta := CombatFeedbackFmt.state_meta(st)
		wounded.append({
			"rank": int(meta.get("rank", 0)),
			"color": String(meta.get("color", "#8f97a3")),
		})
	if wounded.is_empty():
		return
	wounded.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("rank", 0)) > int(b.get("rank", 0))
	)
	var count := mini(6, wounded.size())
	for i in range(count):
		var pip := ColorRect.new()
		pip.size = Vector2(3, 3)
		pip.position = Vector2(1 + i * 4, 17)
		pip.color = Color.html(String(wounded[i]["color"]))
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		condition_pips.add_child(pip)


func get_all_tags() -> Array[StringName]:
	var out: Array[StringName] = []
	if data != null:
		for t in data.property_tags:
			if not out.has(t):
				out.append(t)
		for m in data.material_tags:
			if not out.has(m):
				out.append(m)
	for gt in runtime_tags:
		if not out.has(gt):
			out.append(gt)
	if is_player:
		for gt in CampaignState.get_player_granted_tags():
			if not out.has(gt):
				out.append(gt)
	return out


func has_tag(tag: StringName) -> bool:
	return get_all_tags().has(tag)


func has_status(status_id: String) -> bool:
	return status_effects.has(status_id) and int(status_effects[status_id].get("duration", 0)) > 0


func apply_status(status_id: String, duration: int) -> void:
	if duration <= 0:
		return
	status_effects[status_id] = {
		"duration": duration,
		"just_applied": true,
	}
	refresh_badges()


func remove_status(status_id: String) -> void:
	if status_effects.has(status_id):
		status_effects.erase(status_id)
		refresh_badges()


func start_ability_cooldown(ability_id: String, turns: int) -> void:
	if turns <= 0:
		return
	ability_cooldowns[ability_id] = {
		"remaining": turns,
		"just_applied": true,
	}


func get_ability_cooldown(ability_id: String) -> int:
	if not ability_cooldowns.has(ability_id):
		return 0
	return int(ability_cooldowns[ability_id].get("remaining", 0))


func record_history(tick: int, label: String, detail: String = "") -> void:
	action_history.append({
		"tick": tick,
		"label": label,
		"detail": detail,
	})
	if action_history.size() > 14:
		action_history.remove_at(0)


func get_combat_state_label(global_tick: int) -> String:
	var rem := maxi(0, combat_state_until_tick - global_tick)
	match combat_state:
		"WINDING_UP":
			return "Winding Up (%dt)" % rem
		"COMMITTED":
			return "Committed (%dt)" % rem
		"RECOVERING":
			return "Recovering (%dt)" % rem
		"STAGGERED":
			return "Staggered (%dt)" % rem
		"PARRIED":
			return "Parried (%dt)" % rem
		"DISABLED":
			return "Disabled"
	return "Ready"


func tick_cooldowns() -> void:
	for aid in ability_cooldowns.keys():
		var entry: Dictionary = ability_cooldowns[aid]
		if bool(entry.get("just_applied", false)):
			entry["just_applied"] = false
		else:
			entry["remaining"] = maxi(0, int(entry.get("remaining", 0)) - 1)
			if int(entry["remaining"]) == 0:
				ability_cooldowns.erase(aid)
