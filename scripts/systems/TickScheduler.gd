class_name TickScheduler
extends RefCounted

var global_tick: int = 0
var world_pulse_next_tick: int = 100


func reset() -> void:
	global_tick = 0
	world_pulse_next_tick = 100


static func get_typical_delay(actor: Actor) -> int:
	if actor == null or actor.data == null:
		return 100
	var base := float(actor.data.base_action_delay)
	var attr_fac := actor.attributes.get_action_delay_factor() if actor.attributes != null else 1.0
	var body_fac := BodyConditionResolver.get_global_delay_factor(actor.anatomy_state)
	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(actor)
	var cap_fac := float(caps.get("action_delay_mult", 1.0)) * (1.0 + (float(caps.get("movement_delay_mult", 1.0)) - 1.0) * 0.45)
	return clampi(roundi(base * attr_fac * body_fac * cap_fac), 45, 280)


static func get_speed_category(actor: Actor) -> String:
	var d := get_typical_delay(actor)
	if d < 80:
		return "Very Fast"
	if d < 95:
		return "Fast"
	if d <= 115:
		return "Standard"
	return "Slow"


static func compare_actors_ready_order(a: Actor, b: Actor) -> bool:
	if a.next_ready_tick != b.next_ready_tick:
		return a.next_ready_tick < b.next_ready_tick
	# Deterministic tie-break: Player priority -> spawn_order -> entity_id
	if a.is_player != b.is_player:
		return a.is_player
	if a.spawn_order != b.spawn_order:
		return a.spawn_order < b.spawn_order
	return a.entity_id < b.entity_id


static func select_next_actor(player: Actor, enemies: Array[Actor]) -> Actor:
	var candidates: Array[Actor] = []
	if player != null and is_instance_valid(player) and not player.is_dead:
		candidates.append(player)
	for en in enemies:
		if is_instance_valid(en) and not en.is_dead:
			candidates.append(en)
	if candidates.is_empty():
		return null
	candidates.sort_custom(compare_actors_ready_order)
	return candidates[0]


static func get_upcoming_timeline(player: Actor, enemies: Array[Actor], visible_only: Dictionary = {}, limit: int = 6) -> Array[Dictionary]:
	var actors: Array[Actor] = []
	if player != null and is_instance_valid(player) and not player.is_dead:
		actors.append(player)
	for en in enemies:
		if not is_instance_valid(en) or en.is_dead:
			continue
		if not visible_only.is_empty() and not visible_only.has(en.grid_pos) and not en.alerted:
			continue
		actors.append(en)
	if actors.is_empty():
		return []

	var sim_ticks: Dictionary = {}
	for a in actors:
		sim_ticks[a] = a.next_ready_tick

	var entries: Array[Dictionary] = []
	for _i in range(limit):
		actors.sort_custom(func(a: Actor, b: Actor) -> bool:
			var ta := int(sim_ticks[a])
			var tb := int(sim_ticks[b])
			if ta != tb:
				return ta < tb
			if a.is_player != b.is_player:
				return a.is_player
			if a.spawn_order != b.spawn_order:
				return a.spawn_order < b.spawn_order
			return a.entity_id < b.entity_id
		)
		var nxt := actors[0]
		var tick_val := int(sim_ticks[nxt])
		entries.append({
			"actor": nxt,
			"actor_id": nxt.entity_id,
			"display_name": "You" if nxt.is_player else (nxt.data.display_name if nxt.data != null else nxt.entity_id),
			"is_player": nxt.is_player,
			"ready_tick": tick_val,
			"speed_category": get_speed_category(nxt),
		})
		var step := 100 if nxt.is_player else get_typical_delay(nxt)
		sim_ticks[nxt] = tick_val + maxi(1, step)
	return entries


func to_dict(player: Actor, enemies: Array[Actor]) -> Dictionary:
	var actor_ticks := {}
	if player != null:
		actor_ticks[player.entity_id] = player.next_ready_tick
	for en in enemies:
		if is_instance_valid(en) and not en.is_dead:
			actor_ticks[en.entity_id] = en.next_ready_tick
	return {
		"global_tick": global_tick,
		"world_pulse_next_tick": world_pulse_next_tick,
		"actor_ticks": actor_ticks,
	}


func from_dict(d: Dictionary, player: Actor, enemies: Array[Actor]) -> void:
	global_tick = int(d.get("global_tick", 0))
	world_pulse_next_tick = int(d.get("world_pulse_next_tick", ((global_tick / 100) + 1) * 100))
	var ticks: Dictionary = d.get("actor_ticks", {})
	if player != null and ticks.has(player.entity_id):
		player.next_ready_tick = int(ticks[player.entity_id])
		player.readiness = global_tick - player.next_ready_tick
	for en in enemies:
		if is_instance_valid(en) and ticks.has(en.entity_id):
			en.next_ready_tick = int(ticks[en.entity_id])
			en.readiness = global_tick - en.next_ready_tick
