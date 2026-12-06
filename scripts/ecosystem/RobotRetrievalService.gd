class_name RobotRetrievalService
extends RefCounted

## Phase 7: Authoritative Corpse Tagging, RecoveryRequest State Machine,
## Robot Capacity & Route Checking, Destination Storage Capacity, and
## Off-Screen/Tactical Retrieval Scheduling preserving identity & decay.

const ACTIVE_STATUSES := ["requested", "queued", "assigned", "en_route", "collecting", "returning"]


static func ensure_retrieval_state(world: Dictionary) -> void:
	if not world.has("recovery_requests") or not (world["recovery_requests"] is Dictionary):
		world["recovery_requests"] = {}
	if not world.has("next_recovery_seq"):
		world["next_recovery_seq"] = 1
	if not world.has("delivered_specimens") or not (world["delivered_specimens"] is Array):
		world["delivered_specimens"] = []
	if not world.has("facilities") or not (world["facilities"] is Dictionary):
		world["facilities"] = {
			"general_storage": {"id": "general_storage", "display_name": "General Remains Storage", "built": true, "used": 0, "capacity": 10, "accepted": ["biological", "mechanical", "hybrid", "fungal"], "containment": false},
			"bio_holding": {"id": "bio_holding", "display_name": "Biological Holding", "built": true, "used": 0, "capacity": 5, "accepted": ["biological", "fungal"], "containment": false},
			"containment_bay": {"id": "containment_bay", "display_name": "Containment Bay", "built": true, "used": 0, "capacity": 3, "accepted": ["biological", "hybrid", "fungal", "hazardous"], "containment": true},
		}
	if not world.has("robots") or not (world["robots"] is Dictionary):
		world["robots"] = {
			"RETRIEVER-01": {
				"id": "RETRIEVER-01", "display_name": "Heavy Carrier Bot #1",
				"carry_capacity": 4, "current_load": 0,
				"allowed_categories": ["biological", "mechanical", "hybrid", "fungal"],
				"supports_containment": false, "state": "operational",
				"assigned_request_id": "", "location_room": "annex_entry",
			},
			"CONTAIN-02": {
				"id": "CONTAIN-02", "display_name": "Sealed Containment Hauler #2",
				"carry_capacity": 2, "current_load": 0,
				"allowed_categories": ["biological", "hybrid", "fungal", "hazardous"],
				"supports_containment": true, "state": "operational",
				"assigned_request_id": "", "location_room": "annex_entry",
			},
		}


static func get_active_request_for_remains(world: Dictionary, remains_or_corpse_id: String) -> Dictionary:
	ensure_retrieval_state(world)
	var reqs: Dictionary = world["recovery_requests"]
	for rid in reqs.keys():
		var r: Dictionary = reqs[rid]
		var st := String(r.get("status", ""))
		if not ACTIVE_STATUSES.has(st) and st != "blocked":
			continue
		if String(r.get("remains_id", "")) == remains_or_corpse_id or String(r.get("corpse_id", "")) == remains_or_corpse_id:
			return r
	return {}


static func tag_remains_for_recovery(
	rem: RemainsEntity,
	world: Dictionary = {},
	priority: int = 1,
	destination_id: String = ""
) -> Dictionary:
	if world.is_empty():
		world = WorldPersistenceService.get_world_state()
	ensure_retrieval_state(world)
	if rem == null:
		return {"ok": false, "reason": "No remains selected."}
	if rem.integrity_state == &"unrecoverable" or rem.whole_recovered:
		return {"ok": false, "reason": "Remains are unrecoverable or already recovered."}

	var key_id := rem.corpse_id if rem.corpse_id != "" else rem.remains_id
	var existing := get_active_request_for_remains(world, key_id)
	if not existing.is_empty():
		return {"ok": false, "reason": "Already tagged (%s: %s)." % [String(existing["request_id"]), String(existing["status"]).capitalize()], "request": existing}

	var sp_id := String(rem.species_id)
	var ac := ContentRegistry.get_actor(StringName(sp_id))
	var cat := String(ac.get_resolved_category()) if ac != null else "biological"
	var meta: Dictionary = rem.remains_metadata
	var cont_req := bool(meta.get("contaminated", false)) or (rem.size_class == &"large" and cat == "hybrid")
	var size_u := 2 if rem.size_class == &"large" else 1
	var room_id := ""
	if not rem.persistent_corpse_dict.is_empty():
		room_id = String(rem.persistent_corpse_dict.get("room_id", ""))
	if room_id == "":
		room_id = "annex_entry"

	var dest := destination_id
	if dest == "":
		dest = "containment_bay" if cont_req else ("bio_holding" if cat in ["biological", "fungal"] else "general_storage")

	var seq := int(world.get("next_recovery_seq", 1))
	world["next_recovery_seq"] = seq + 1
	var req_id := "REQ-%04d" % seq

	var req := RecoveryRequest.new()
	req.request_id = StringName(req_id)
	req.remains_id = StringName(rem.remains_id)
	req.corpse_id = StringName(rem.corpse_id)
	req.species_id = StringName(sp_id)
	req.display_name = rem.get_display_name()
	req.room_id = StringName(room_id)
	req.destination_id = StringName(dest)
	req.priority = clampi(priority, 0, 3)
	req.status = &"requested"
	req.created_world_time = int(world.get("world_day", 1))
	req.size_units = size_u
	req.containment_required = cont_req
	req.route_cost = _compute_route_cost(world, "annex_entry", room_id)

	var req_dict := req.to_dict()
	# Snapshot identity & metadata cleanly so it survives even before pickup
	req_dict["individual_id"] = String(rem.persistent_corpse_dict.get("individual_id", meta.get("individual_id", "")))
	req_dict["anatomy_dict"] = (rem.persistent_corpse_dict.get("anatomy_dict", {}) as Dictionary).duplicate(true)
	req_dict["mutation_ids"] = (rem.persistent_corpse_dict.get("mutation_ids", []) as Array).duplicate()
	req_dict["death_cause"] = String(rem.persistent_corpse_dict.get("death_cause", rem.cause_of_defeat))
	req_dict["category"] = cat
	req_dict["decay_stage"] = String(rem.persistent_corpse_dict.get("decay_stage", "fresh"))

	world["recovery_requests"][req_id] = req_dict
	if rem.corpse_id != "" and world.get("corpses", {}).has(rem.corpse_id):
		world["corpses"][rem.corpse_id]["recovery_request_id"] = req_id

	# Immediately evaluate queue + eligibility
	var eval := _try_queue_and_assign_request(world, req_dict)
	return {"ok": true, "request": req_dict, "reason": String(eval.get("reason", "Tagged for retrieval."))}


static func cancel_request(world: Dictionary, request_id: String) -> Dictionary:
	ensure_retrieval_state(world)
	var reqs: Dictionary = world["recovery_requests"]
	if not reqs.has(request_id):
		return {"ok": false, "reason": "Unknown request %s." % request_id}
	var req: Dictionary = reqs[request_id]
	var st := String(req.get("status", ""))
	if st in ["delivered", "cancelled", "expired"]:
		return {"ok": false, "reason": "Request already %s." % st}
	_release_robot(world, req)
	req["status"] = "cancelled"
	req["last_status_reason"] = "Cancelled by operative"
	var cid := String(req.get("corpse_id", ""))
	if cid != "" and world.get("corpses", {}).has(cid):
		world["corpses"][cid]["recovery_request_id"] = ""
	return {"ok": true, "request": req}


static func advance_world_retrieval_step(world: Dictionary, cur_day: int, day_events: Array[Dictionary]) -> void:
	ensure_retrieval_state(world)
	var reqs: Dictionary = world["recovery_requests"]
	var keys := reqs.keys()
	keys.sort()

	# 1. Check decay expiration first (remains decay while queued/in-transit!)
	for rid in keys:
		var req: Dictionary = reqs[rid]
		var st := String(req.get("status", ""))
		if not ACTIVE_STATUSES.has(st) and st != "blocked":
			continue
		var cid := String(req.get("corpse_id", ""))
		if cid != "" and world.get("corpses", {}).has(cid):
			var cp: Dictionary = world["corpses"][cid]
			req["decay_stage"] = String(cp.get("decay_stage", "fresh"))
			if String(cp.get("decay_stage", "")) == "skeletonized" or int(cp.get("organic_remaining", 1)) <= 0:
				if String(req.get("category", "biological")) != "mechanical":
					_release_robot(world, req)
					req["status"] = "expired"
					req["last_status_reason"] = "Specimen decomposed past viable condition while waiting"
					day_events.append({"type": "retrieval", "room_id": String(req.get("room_id", "")), "text": "Recovery request %s (%s) expired due to decomposition." % [rid, String(req.get("display_name", ""))]})

	# 2. Priority-sorted deterministic assignment for requested/queued/blocked requests
	var pending: Array[Dictionary] = []
	for rid in keys:
		var r: Dictionary = reqs[rid]
		if String(r.get("status", "")) in ["requested", "queued", "blocked"]:
			pending.append(r)
	pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := int(a.get("priority", 1))
		var pb := int(b.get("priority", 1))
		if pa != pb: return pa > pb
		var ta := int(a.get("created_world_time", 0))
		var tb := int(b.get("created_world_time", 0))
		if ta != tb: return ta < tb
		return String(a.get("request_id", "")) < String(b.get("request_id", ""))
	)
	for pr in pending:
		_try_queue_and_assign_request(world, pr)

	# 3. Advance assigned missions cleanly through en_route -> collecting -> returning -> delivered
	for rid in keys:
		var req: Dictionary = reqs[rid]
		var st := String(req.get("status", ""))
		match st:
			"assigned":
				req["status"] = "en_route"
				req["last_status_reason"] = "Robot %s en route" % String(req.get("assigned_robot_id", ""))
			"en_route":
				req["progress_ticks"] = int(req.get("progress_ticks", 0)) + 1
				if int(req["progress_ticks"]) >= int(req.get("route_cost", 1)):
					req["status"] = "collecting"
					req["last_status_reason"] = "Collecting %s" % String(req.get("display_name", "remains"))
			"collecting":
				req["status"] = "returning"
				req["last_status_reason"] = "Transporting to %s" % String(req.get("destination_id", "storage"))
			"returning":
				var fac_chk := _check_destination_eligibility(world, req)
				if not bool(fac_chk.get("ok", false)):
					req["status"] = "blocked"
					req["last_status_reason"] = String(fac_chk.get("reason", "Destination unavailable"))
					_release_robot(world, req)
				else:
					_complete_delivery(world, req, cur_day, day_events)


static func _try_queue_and_assign_request(world: Dictionary, req: Dictionary) -> Dictionary:
	var route_cost := int(req.get("route_cost", 1))
	if route_cost < 0:
		req["status"] = "blocked"
		req["last_status_reason"] = "Route inaccessible from staging bay to %s" % String(req.get("room_id", ""))
		return {"ok": false, "reason": req["last_status_reason"]}

	var dest_chk := _check_destination_eligibility(world, req)
	if not bool(dest_chk.get("ok", false)):
		req["status"] = "blocked"
		req["last_status_reason"] = String(dest_chk.get("reason", "Destination blocked"))
		return {"ok": false, "reason": req["last_status_reason"]}

	req["status"] = "queued"
	var robots: Dictionary = world["robots"]
	var rkeys := robots.keys()
	rkeys.sort()
	var need_size := int(req.get("size_units", 1))
	var need_cont := bool(req.get("containment_required", false))
	var cat := String(req.get("category", "biological"))

	var block_reason := "All compatible robots currently busy or out of capacity"
	for bot_id in rkeys:
		var bot: Dictionary = robots[bot_id]
		if String(bot.get("state", "operational")) != "operational":
			block_reason = "%s is %s" % [bot_id, String(bot.get("state", "inactive"))]
			continue
		if String(bot.get("assigned_request_id", "")) != "":
			continue
		var free_cap := int(bot.get("carry_capacity", 0)) - int(bot.get("current_load", 0))
		if free_cap < need_size:
			block_reason = "Insufficient robot carry capacity (need %d, free %d)" % [need_size, free_cap]
			continue
		var allowed: Array = bot.get("allowed_categories", [])
		if not allowed.has(cat):
			block_reason = "No idle robot supports category '%s'" % cat
			continue
		if need_cont and not bool(bot.get("supports_containment", false)):
			block_reason = "Requires containment-rated robot (none available/idle)"
			continue

		# Assign cleanly!
		bot["assigned_request_id"] = String(req["request_id"])
		bot["current_load"] = int(bot.get("current_load", 0)) + need_size
		req["assigned_robot_id"] = String(bot_id)
		req["status"] = "assigned"
		req["last_status_reason"] = "Assigned to %s -> %s" % [String(bot_id), String(req["destination_id"])]
		return {"ok": true, "reason": req["last_status_reason"]}

	req["status"] = "blocked" if (need_cont or block_reason.contains("capacity")) else "queued"
	req["last_status_reason"] = block_reason
	return {"ok": false, "reason": block_reason}


static func _check_destination_eligibility(world: Dictionary, req: Dictionary) -> Dictionary:
	var facs: Dictionary = world.get("facilities", {})
	var dest_id := String(req.get("destination_id", "general_storage"))
	if not facs.has(dest_id):
		return {"ok": false, "reason": "Destination facility '%s' does not exist" % dest_id}
	var fac: Dictionary = facs[dest_id]
	if not bool(fac.get("built", true)):
		return {"ok": false, "reason": "%s unavailable (facility not built)" % String(fac.get("display_name", dest_id))}
	if bool(req.get("containment_required", false)) and not bool(fac.get("containment", false)):
		return {"ok": false, "reason": "%s lacks required hazardous containment" % String(fac.get("display_name", dest_id))}
	var used := int(fac.get("used", 0))
	var cap := int(fac.get("capacity", 0))
	var need := int(req.get("size_units", 1))
	if used + need > cap:
		return {"ok": false, "reason": "Insufficient storage capacity in %s (%d/%d used)" % [String(fac.get("display_name", dest_id)), used, cap]}
	return {"ok": true}


static func _complete_delivery(world: Dictionary, req: Dictionary, cur_day: int, day_events: Array[Dictionary]) -> void:
	var dest_id := String(req.get("destination_id", "general_storage"))
	var fac: Dictionary = world["facilities"][dest_id]
	fac["used"] = int(fac.get("used", 0)) + int(req.get("size_units", 1))
	_release_robot(world, req)
	req["status"] = "delivered"
	req["last_status_reason"] = "Delivered to %s on Day %d" % [String(fac.get("display_name", dest_id)), cur_day]

	var spec_rec := {
		"request_id": String(req["request_id"]),
		"corpse_id": String(req.get("corpse_id", "")),
		"individual_id": String(req.get("individual_id", "")),
		"species_id": String(req.get("species_id", "")),
		"display_name": String(req.get("display_name", "")),
		"anatomy_dict": (req.get("anatomy_dict", {}) as Dictionary).duplicate(true),
		"mutation_ids": (req.get("mutation_ids", []) as Array).duplicate(),
		"death_cause": String(req.get("death_cause", "")),
		"original_room_id": String(req.get("room_id", "")),
		"destination_id": dest_id,
		"delivered_day": cur_day,
		"decay_stage": String(req.get("decay_stage", "fresh")),
	}
	(world["delivered_specimens"] as Array).append(spec_rec)
	var cid := String(req.get("corpse_id", ""))
	if cid != "" and world.get("corpses", {}).has(cid):
		world["corpses"][cid]["harvested"] = true
		world["corpses"][cid]["delivered_to"] = dest_id
	day_events.append({
		"type": "retrieval",
		"room_id": String(req.get("room_id", "")),
		"text": "Robot %s delivered %s (%s) to %s." % [String(req.get("assigned_robot_id", "Bot")), String(req.get("display_name", "remains")), String(req.get("individual_id", "")), String(fac.get("display_name", dest_id))],
	})


static func _release_robot(world: Dictionary, req: Dictionary) -> void:
	var bid := String(req.get("assigned_robot_id", ""))
	if bid != "" and world.get("robots", {}).has(bid):
		var bot: Dictionary = world["robots"][bid]
		if String(bot.get("assigned_request_id", "")) == String(req.get("request_id", "")):
			bot["assigned_request_id"] = ""
		bot["current_load"] = maxi(0, int(bot.get("current_load", 0)) - int(req.get("size_units", 1)))


static func _compute_route_cost(world: Dictionary, from_room: String, to_room: String) -> int:
	if from_room == to_room:
		return 1
	var rooms: Dictionary = world.get("rooms", {})
	if not rooms.has(from_room) or not rooms.has(to_room):
		return 1
	var visited := {from_room: 0}
	var q: Array[String] = [from_room]
	var head := 0
	while head < q.size():
		var cur := q[head]
		head += 1
		var d := int(visited[cur])
		if cur == to_room:
			return maxi(1, d)
		var r: Dictionary = rooms.get(cur, {})
		for nb_v in (r.get("connected_room_ids", []) as Array):
			var nb := String(nb_v)
			if not visited.has(nb):
				visited[nb] = d + 1
				q.append(nb)
	return -1 # Unreachable route!
