class_name StatusData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var duration_turns: int = 2
@export var tick_damage: int = 0
@export var icon_id: String = ""
@export var accent_color: Color = Color.CYAN
@export var blocks_statuses: Array[StringName] = []
@export var push_resistance_mod: int = 0
@export var conductive_link: bool = false
@export var electrical_damage_bonus: int = 0
