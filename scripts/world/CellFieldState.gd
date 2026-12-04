class_name CellFieldState
extends RefCounted

var liquid_id: StringName = &""
var liquid_depth: int = 0 # 0..3
var liquid_source_id: String = ""
var liquid_flow_direction: Vector2i = Vector2i.ZERO

var gases: Dictionary = {} # gas_id (StringName) -> {"density": int, "turns": int, "source_id": String}
var temperature_level: int = 0 # -2..+2
var thermal_source_turns: int = 0

var fire_intensity: int = 0 # 0..3
var fire_turns_remaining: int = 0
var fire_source_id: String = ""

var electric_charge_turns: int = 0
var electric_source_id: String = ""

var surface_state: StringName = &"" # "", "ice", "charred", "wet"
var surface_turns_remaining: int = 0

var last_reactions: Array[String] = []


func is_empty() -> bool:
	return (
		liquid_depth <= 0
		and gases.is_empty()
		and temperature_level == 0
		and thermal_source_turns <= 0
		and fire_intensity <= 0
		and electric_charge_turns <= 0
		and surface_state == &""
	)


func get_gas_density(gid: StringName) -> int:
	if gases.has(gid):
		return int(gases[gid].get("density", 0))
	return 0


func set_gas(gid: StringName, density: int, turns: int, src_id: String) -> void:
	if density <= 0:
		gases.erase(gid)
		return
	var clamped := clampi(density, 0, 3)
	if not gases.has(gid) and gases.size() >= 2:
		# Cap at 2 gas types per cell (keep higher priority, then stable ID)
		var g_new := ContentRegistry.get_gas(gid)
		var pri_new := g_new.priority if g_new != null else 0
		var worst_id: StringName = &""
		var worst_pri := 999999
		for existing_id in gases.keys():
			var ge := ContentRegistry.get_gas(existing_id)
			var pe := ge.priority if ge != null else 0
			if pe < worst_pri or (pe == worst_pri and String(existing_id) > String(worst_id)):
				worst_pri = pe
				worst_id = existing_id
		if pri_new < worst_pri:
			push_warning("Gas cap reached; suppressed lower-priority gas '%s'" % String(gid))
			return
		if worst_id != &"":
			gases.erase(worst_id)
	gases[gid] = {
		"density": clamped,
		"turns": maxi(1, turns),
		"source_id": src_id,
	}


func set_liquid(lid: StringName, depth: int, src_id: String, dir: Vector2i = Vector2i.ZERO) -> void:
	if depth <= 0 or lid == &"":
		liquid_id = &""
		liquid_depth = 0
		liquid_source_id = ""
		liquid_flow_direction = Vector2i.ZERO
		return
	liquid_id = lid
	liquid_depth = clampi(depth, 0, 3)
	liquid_source_id = src_id
	liquid_flow_direction = dir


func clone_snapshot() -> Dictionary:
	return {
		"liquid_id": liquid_id,
		"liquid_depth": liquid_depth,
		"liquid_source_id": liquid_source_id,
		"gases": gases.duplicate(true),
		"temperature_level": temperature_level,
		"fire_intensity": fire_intensity,
		"fire_turns_remaining": fire_turns_remaining,
		"fire_source_id": fire_source_id,
		"surface_state": surface_state,
		"surface_turns_remaining": surface_turns_remaining,
	}


func to_dict() -> Dictionary:
	var g_ser := {}
	for k in gases.keys():
		g_ser[String(k)] = gases[k].duplicate(true)
	return {
		"liquid_id": String(liquid_id),
		"liquid_depth": liquid_depth,
		"liquid_source_id": liquid_source_id,
		"gases": g_ser,
		"temperature_level": temperature_level,
		"thermal_source_turns": thermal_source_turns,
		"fire_intensity": fire_intensity,
		"fire_turns_remaining": fire_turns_remaining,
		"fire_source_id": fire_source_id,
		"electric_charge_turns": electric_charge_turns,
		"electric_source_id": electric_source_id,
		"surface_state": String(surface_state),
		"surface_turns_remaining": surface_turns_remaining,
	}


static func from_dict(d: Dictionary) -> CellFieldState:
	var c := CellFieldState.new()
	c.liquid_id = StringName(d.get("liquid_id", ""))
	c.liquid_depth = int(d.get("liquid_depth", 0))
	if c.liquid_depth <= 0:
		c.liquid_id = &""
	c.liquid_source_id = String(d.get("liquid_source_id", ""))
	var raw_g: Dictionary = d.get("gases", {})
	for gk in raw_g.keys():
		c.gases[StringName(gk)] = raw_g[gk].duplicate(true)
	c.temperature_level = clampi(int(d.get("temperature_level", 0)), -2, 2)
	c.thermal_source_turns = int(d.get("thermal_source_turns", 0))
	c.fire_intensity = clampi(int(d.get("fire_intensity", 0)), 0, 3)
	c.fire_turns_remaining = int(d.get("fire_turns_remaining", 0))
	c.fire_source_id = String(d.get("fire_source_id", ""))
	c.electric_charge_turns = int(d.get("electric_charge_turns", 0))
	c.electric_source_id = String(d.get("electric_source_id", ""))
	c.surface_state = StringName(d.get("surface_state", ""))
	c.surface_turns_remaining = int(d.get("surface_turns_remaining", 0))
	return c
