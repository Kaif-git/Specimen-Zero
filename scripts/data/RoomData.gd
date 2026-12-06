class_name RoomData
extends Resource

@export var id: StringName = &""
@export var role: StringName = &""
@export var variant_id: StringName = &"a"
@export var geometry_family: StringName = &"vestibule"
@export var size_class: StringName = &"standard" # compact, standard, large, long_hall, multi_chamber
@export var tactical_feature: StringName = &"balanced"
@export var min_walkable_area: int = 24
@export var display_name: String = ""
@export var room_size: Vector2i = Vector2i(14, 10)
@export var grid_origin: Vector2i = Vector2i.ZERO
@export var floor_theme: StringName = &"slate"
@export var wall_style: StringName = &"lab_gray"
@export var is_safe_room: bool = false
@export var void_rects: Array[Rect2i] = []
@export var interior_wall_cells: Array[Vector2i] = []
@export var interior_doors: Array[Vector2i] = []
@export var connectors: Array[Dictionary] = []
@export var enemy_spawns: Array[Dictionary] = []
@export var spawn_markers: Array[Vector2i] = []
@export var allowed_encounters: Array[StringName] = []
@export var interactable_spawns: Array[Dictionary] = []
@export var hazard_cells: Array[Vector2i] = []
@export var decor_markers: Array[Dictionary] = []
@export var room_tags: Array[StringName] = []
@export var is_optional_room: bool = false
@export var boss_arena_variant_id: StringName = &""
@export var prop_variants: Array = [] # Array of Arrays of prop spawn dicts
@export var compatible_incidents: Array[StringName] = []
@export var preset_liquids: Array[Vector2i] = []
@export var environment_channels: Dictionary = {} # v1.5: spores, contamination, water, electrical, ventilation -> float 0..1
