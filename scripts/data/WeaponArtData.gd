class_name WeaponArtData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var weapon_family: StringName = &"sword" # sword | axe | spear | hammer | short_blade | two_handed | small_shield | large_shield | unarmed
@export var is_basic_fallback: bool = false
@export var starter_unlocked: bool = true
@export var unlock_order: int = 0
@export var mastery_unlock_uses: int = 0

@export var stamina_cost: int = 8
@export var time_cost: int = 100
@export var min_range: int = 1
@export var max_range: int = 1
@export var targeting_shape: StringName = &"single" # single | line | arc | self_adjacent | self_lane | self_guard
@export var target_limit: int = 1

@export var damage_channel: StringName = &"cut" # cut | pierce | blunt | force
@export var base_damage_bonus: int = 0
@export var damage_multiplier: float = 1.0
@export var secondary_target_mult: float = 0.75
@export var multi_hit_count: int = 1
@export var armor_penetration: int = 0
@export var exposed_bonus_damage: int = 0

@export var posture_damage: int = 15
@export var interrupt_power: int = 0
@export var knockback_distance: int = 0
@export var pull_distance: int = 0
@export var stagger_turns: int = 0

@export var movement_pattern: StringName = &"none" # none | advance_to_target | retreat_step | pass_through | side_step | crushing_leap | lance_brace | active_guard | hard_parry | deflect | clinch_turn | disengage
@export var requires_enemy_telegraph: bool = false
@export var applies_opening_turns: int = 0
@export var precision_capable: bool = false
@export var crowded_penalty_mult: float = 1.0
@export var disarms_weapon: bool = false
@export var sets_brace_turns: int = 0
@export var sets_guard_turns: int = 0
@export var handling_requirement_bonus: int = 0

@export var tags: Array[StringName] = []
@export var role_label: String = "Attack"
@export var action_category: StringName = &"attack" # attack | movement | control | defence
@export var animation_id: StringName = &"slash"
@export var sound_id: StringName = &"melee"
@export var vfx_id: StringName = &"slash_flash"
@export var telegraph_id: StringName = &""
@export var icon_id: String = ""

# v1.0 Differentiation, Phase Timing, Precision & Injury Fields
@export var audit_status: StringName = &"KEEP" # KEEP | REDESIGN | MERGE | REMOVE_DEFER
@export var merged_into_art_id: StringName = &""
@export var active_in_combat_bar: bool = true
@export var accuracy_bonus: int = 0 # flat % bonus/penalty to hit target zone
@export var variance_ratio: float = 0.15 # +/- outcome spread for non-fake forecast range
@export var bleed_chance: float = 0.0
@export var bleed_severity: int = 0
@export var windup_ticks: int = 0
@export var commit_fraction: float = 0.55
@export var parry_window_ticks: int = 0
@export var shield_arc_mode: StringName = &"" # "" | front_narrow | front_wide | weapon_parry
@export var mitigation_ratio: float = 0.0
@export var ideal_use_case: String = ""
