class_name PresentationEventBus
extends Node

signal event_emitted(ev: PresentationEvent)

var history: Array[PresentationEvent] = []
var has_visual_events_this_turn: bool = false
var current_turn_index: int = 0


func begin_turn(t_idx: int) -> void:
	current_turn_index = t_idx
	has_visual_events_this_turn = false


func emit_event(ev: PresentationEvent) -> void:
	if ev == null:
		return
	if ev.turn_index == 0:
		ev.turn_index = current_turn_index
	history.append(ev)
	if history.size() > 200:
		history.remove_at(0)
	if ev.event_type in [
		&"projectile_fired", &"projectile_blocked", &"melee_performed",
		&"ability_cast", &"damage_applied", &"actor_pushed", &"actor_interrupted"
	]:
		has_visual_events_this_turn = true
	event_emitted.emit(ev)
