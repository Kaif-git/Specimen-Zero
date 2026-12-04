class_name PresentationEvent
extends RefCounted

var event_type: StringName = &""
var source_id: String = ""
var source_name: String = ""
var target_id: String = ""
var target_name: String = ""
var source_cell: Vector2i = Vector2i.ZERO
var target_cell: Vector2i = Vector2i.ZERO
var cause_id: StringName = &""
var cause_name: String = ""
var amount: int = 0
var effect_type: StringName = &""
var affected_cells: Array[Vector2i] = []
var presentation_key: StringName = &""
var extra: Dictionary = {}
var turn_index: int = 0


static func make(
	p_type: StringName,
	p_src_id: String = "",
	p_src_name: String = "",
	p_tgt_id: String = "",
	p_tgt_name: String = "",
	p_src_cell: Vector2i = Vector2i.ZERO,
	p_tgt_cell: Vector2i = Vector2i.ZERO,
	p_cause_id: StringName = &"",
	p_cause_name: String = "",
	p_amount: int = 0,
	p_effect_type: StringName = &"",
	p_pres_key: StringName = &"",
	p_extra: Dictionary = {},
	p_cells: Array[Vector2i] = [],
	p_turn: int = 0
) -> PresentationEvent:
	var ev := PresentationEvent.new()
	ev.event_type = p_type
	ev.source_id = p_src_id
	ev.source_name = p_src_name
	ev.target_id = p_tgt_id
	ev.target_name = p_tgt_name
	ev.source_cell = p_src_cell
	ev.target_cell = p_tgt_cell
	ev.cause_id = p_cause_id
	ev.cause_name = p_cause_name
	ev.amount = p_amount
	ev.effect_type = p_effect_type
	ev.presentation_key = p_pres_key
	ev.extra = p_extra
	ev.affected_cells = p_cells.duplicate()
	ev.turn_index = p_turn
	return ev
