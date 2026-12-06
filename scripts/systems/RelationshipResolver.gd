class_name RelationshipResolver
extends RefCounted

## Phase 4: Directional faction & species relationship matrix.
## Supports allied, tolerated, neutral, avoided, prey, rival, and hostile without
## scattering species-name conditionals through EnemyAI.

# Directed matrix: source_faction -> { target_faction -> relationship }
const BASE_RELATIONS := {
	"wildlife_grazer": {
		"wildlife_grazer": &"allied",
		"wildlife_predator": &"avoided",
		"wildlife_scavenger": &"tolerated",
		"annex_maintenance": &"neutral",
		"annex_security": &"avoided",
		"player": &"hostile",
	},
	"wildlife_predator": {
		"wildlife_predator": &"tolerated",
		"wildlife_grazer": &"prey",
		"wildlife_scavenger": &"prey",
		"annex_security": &"rival",
		"annex_maintenance": &"neutral",
		"player": &"hostile",
	},
	"wildlife_scavenger": {
		"wildlife_scavenger": &"tolerated",
		"wildlife_grazer": &"neutral",
		"wildlife_predator": &"avoided",
		"annex_maintenance": &"neutral",
		"annex_security": &"avoided",
		"player": &"hostile",
	},
	"annex_security": {
		"annex_security": &"allied",
		"annex_maintenance": &"allied",
		"wildlife_grazer": &"neutral",
		"wildlife_scavenger": &"neutral",
		"wildlife_predator": &"rival",
		"fungal_colony": &"hostile",
		"player": &"hostile",
	},
	"annex_maintenance": {
		"annex_maintenance": &"allied",
		"annex_security": &"allied",
		"wildlife_grazer": &"tolerated",
		"wildlife_scavenger": &"tolerated",
		"wildlife_predator": &"avoided",
		"player": &"neutral",
	},
	"fungal_colony": {
		"fungal_colony": &"allied",
		"wildlife_grazer": &"allied",
		"annex_security": &"hostile",
		"player": &"hostile",
	},
}

static var dynamic_overrides: Dictionary = {} # "src_id->dst_id" or "faction->player" -> StringName


static func clear_dynamic_overrides() -> void:
	dynamic_overrides.clear()


static func resolve_faction(actor: Actor) -> String:
	if actor == null:
		return "neutral"
	if actor.is_player:
		return "player"
	if actor.data != null and actor.data.faction_id != &"":
		return String(actor.data.faction_id)
	var bp := get_behavior_profile(actor)
	if bp != null and bp.default_faction_id != &"":
		return String(bp.default_faction_id)
	return "wildlife_predator"


static func get_behavior_profile(actor: Actor) -> BehaviorProfileData:
	if actor == null or actor.data == null:
		return BehaviorProfileData.get_builtin_profile(&"default_hostile")
	var bp_id := actor.data.behavior_profile_id if actor.data.behavior_profile_id != &"" else actor.data.id
	return BehaviorProfileData.get_builtin_profile(bp_id, actor.data)


static func get_relationship(source: Actor, target: Actor) -> StringName:
	if source == null or target == null or source == target:
		return &"allied"
	var sid := resolve_faction(source)
	var tid := resolve_faction(target)

	var actor_key := "%s->%s" % [source.entity_id, target.entity_id]
	if dynamic_overrides.has(actor_key):
		return StringName(String(dynamic_overrides[actor_key]))
	var fac_key := "%s->%s" % [sid, tid]
	if dynamic_overrides.has(fac_key):
		return StringName(String(dynamic_overrides[fac_key]))

	if BASE_RELATIONS.has(sid):
		var row: Dictionary = BASE_RELATIONS[sid]
		if row.has(tid):
			return StringName(String(row[tid]))
	return &"neutral"


static func set_provoked(source: Actor, target: Actor) -> void:
	if source == null or target == null:
		return
	var k := "%s->%s" % [source.entity_id, target.entity_id]
	dynamic_overrides[k] = &"hostile"


static func trigger_alarm(actors: Array, source_actor: Actor, alarm_room_id: String = "") -> int:
	var alerted_count := 0
	for a_v in actors:
		var a := a_v as Actor
		if a == null or a.is_dead or a.is_player or a == source_actor:
			continue
		var bp := get_behavior_profile(a)
		if bp != null and bp.responds_to_alarms:
			if alarm_room_id == "" or a.assigned_room_id == "" or a.assigned_room_id == alarm_room_id:
				a.alerted = true
				a.current_motive = &"alarm_response"
				a.intent_text = "Alarm response — classifying threat"
				alerted_count += 1
	return alerted_count
