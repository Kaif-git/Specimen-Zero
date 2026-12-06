class_name RecoveryRequest
extends Resource

@export var request_id: StringName = &""
@export var remains_id: StringName = &""
@export var corpse_id: StringName = &""
@export var species_id: StringName = &""
@export var display_name: String = ""
@export var room_id: StringName = &""
@export var destination_id: StringName = &"general_storage" # bio_holding | general_storage | containment_bay
@export var priority: int = 1 # 0=Low, 1=Normal, 2=High, 3=Critical
@export var status: StringName = &"requested" # requested | queued | assigned | en_route | collecting | returning | delivered | blocked | expired | cancelled
@export var assigned_robot_id: StringName = &""
@export var created_world_time: int = 1
@export var last_status_reason: String = ""
@export var size_units: int = 1
@export var containment_required: bool = false
@export var progress_ticks: int = 0
@export var route_cost: int = 1


func to_dict() -> Dictionary:
	return {
		"request_id": String(request_id),
		"remains_id": String(remains_id),
		"corpse_id": String(corpse_id),
		"species_id": String(species_id),
		"display_name": display_name,
		"room_id": String(room_id),
		"destination_id": String(destination_id),
		"priority": priority,
		"status": String(status),
		"assigned_robot_id": String(assigned_robot_id),
		"created_world_time": created_world_time,
		"last_status_reason": last_status_reason,
		"size_units": size_units,
		"containment_required": containment_required,
		"progress_ticks": progress_ticks,
		"route_cost": route_cost,
	}


static func from_dict(d: Dictionary) -> RecoveryRequest:
	var r := RecoveryRequest.new()
	r.request_id = StringName(String(d.get("request_id", "")))
	r.remains_id = StringName(String(d.get("remains_id", "")))
	r.corpse_id = StringName(String(d.get("corpse_id", "")))
	r.species_id = StringName(String(d.get("species_id", "")))
	r.display_name = String(d.get("display_name", "Remains"))
	r.room_id = StringName(String(d.get("room_id", "")))
	r.destination_id = StringName(String(d.get("destination_id", "general_storage")))
	r.priority = int(d.get("priority", 1))
	r.status = StringName(String(d.get("status", "requested")))
	r.assigned_robot_id = StringName(String(d.get("assigned_robot_id", "")))
	r.created_world_time = int(d.get("created_world_time", 1))
	r.last_status_reason = String(d.get("last_status_reason", ""))
	r.size_units = maxi(1, int(d.get("size_units", 1)))
	r.containment_required = bool(d.get("containment_required", false))
	r.progress_ticks = int(d.get("progress_ticks", 0))
	r.route_cost = maxi(1, int(d.get("route_cost", 1)))
	return r
