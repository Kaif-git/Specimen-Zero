class_name TelegraphPresenter
extends RefCounted

## Renders world-space enemy intent badges, multi-pattern telegraph overlays,
## recovery/parried/staggered cues, and anatomical zone highlight reticles.
## All Control nodes strictly use MOUSE_FILTER_IGNORE so world targeting is never blocked.

const THREAT_COLORS := {
	"high": Color(0.95, 0.30, 0.28, 0.96),
	"medium": Color(0.95, 0.72, 0.24, 0.95),
	"low": Color(0.45, 0.80, 0.92, 0.90),
}


static func rebuild_telegraphs(
	telegraph_layer: Node2D,
	enemies: Array[Actor],
	player: Actor,
	global_tick: int,
	visible_cells: Dictionary,
	tile_size: int = 16
) -> void:
	if telegraph_layer == null:
		return
	for c in telegraph_layer.get_children():
		c.queue_free()

	for en in enemies:
		if not is_instance_valid(en) or en.is_dead:
			continue
		var is_vis := visible_cells.is_empty() or visible_cells.has(en.grid_pos)
		if not is_vis:
			continue

		EnemyIntentService.refresh_intent_phase(en, global_tick, is_vis)

		# 1. Status badge above/beside enemy when winding, committed, parried, staggered, or recovering
		var badge_text := ""
		var badge_col := Color(0.92, 0.72, 0.24, 0.95)
		if not en.current_intent.is_empty():
			var intent := en.current_intent
			var rem := maxi(0, int(intent.get("windup_remaining_ticks", 0)))
			var act_lbl := String(intent.get("display_name", "Attack")).left(9)
			var th_lvl := String(intent.get("threat_level", "medium"))
			var th_tag := "!" if th_lvl == "high" else ("~" if th_lvl == "medium" else ".")
			var commit_mark := "★" if en.combat_state == "COMMITTED" else "»"
			badge_text = "%s%s %dt%s" % [commit_mark, act_lbl, rem, th_tag]
			badge_col = THREAT_COLORS.get(th_lvl, Color.ORANGE)
		elif en.combat_state == "PARRIED":
			var r_p := maxi(0, en.combat_state_until_tick - global_tick)
			badge_text = "PARRIED %dt" % r_p
			badge_col = Color(0.32, 0.95, 0.85, 0.98)
		elif en.combat_state == "STAGGERED":
			var r_s := maxi(0, en.combat_state_until_tick - global_tick)
			badge_text = "STAGGER %dt" % r_s
			badge_col = Color(0.96, 0.78, 0.24, 0.98)
		elif en.combat_state == "RECOVERING":
			var r_r := maxi(0, en.combat_state_until_tick - global_tick)
			if r_r > 0:
				badge_text = "REC %dt" % r_r
				badge_col = Color(0.45, 0.88, 0.56, 0.92)

		if badge_text != "":
			var pill := ColorRect.new()
			pill.color = Color(0.06, 0.08, 0.11, 0.82)
			pill.size = Vector2(maxf(32.0, badge_text.length() * 4.5 + 4.0), 10.0)
			pill.position = Vector2(en.grid_pos * tile_size) + Vector2(-8, -14)
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			telegraph_layer.add_child(pill)

			var lbl := Label.new()
			lbl.text = badge_text
			lbl.position = pill.position + Vector2(2, -1)
			lbl.add_theme_font_size_override("font_size", 7)
			lbl.add_theme_color_override("font_color", badge_col)
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			telegraph_layer.add_child(lbl)

		# 2. Render danger cells from structured EnemyIntent / pending_telegraph
		if en.pending_telegraph.is_empty():
			continue
		var pat := String(en.pending_telegraph.get("pattern", "aoe"))
		var spr_id := "telegraph_danger"
		if pat == "line":
			spr_id = "telegraph_line"
		elif pat == "charge":
			spr_id = "telegraph_charge"

		var tint := Color(1.0, 0.45, 0.35, 0.78) if pat == "melee" else (Color(1.0, 0.80, 0.28, 0.85) if pat == "charge" else Color(1.0, 1.0, 1.0, 0.85))
		var cue_char := "⚔" if pat == "melee" else ("⚡" if pat == "line" else ("»" if pat == "charge" else "!"))

		var cells: Array = en.pending_telegraph.get("cells", [])
		for cell_v in cells:
			var cell: Vector2i = cell_v
			var spr := Sprite2D.new()
			spr.texture = PixelSprites.get_sprite(spr_id)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.modulate = tint
			spr.centered = false
			spr.position = Vector2(cell * tile_size)
			telegraph_layer.add_child(spr)

			var cue := Label.new()
			cue.text = cue_char
			cue.position = Vector2(cell * tile_size) + Vector2(5, -2)
			cue.add_theme_font_size_override("font_size", 8)
			cue.add_theme_color_override("font_color", tint)
			cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
			telegraph_layer.add_child(cue)


static func add_precision_zone_marker(overlay_layer: Node2D, target_actor: Actor, zone_id: String, tile_size: int = 16, is_recommended_preview: bool = false) -> void:
	if overlay_layer == null or target_actor == null or target_actor.is_dead or zone_id == "":
		return
	if target_actor.anatomy_state == null or not target_actor.anatomy_state.region_states.has(zone_id):
		return
	var rs: Dictionary = target_actor.anatomy_state.region_states[zone_id]
	var off: Vector2 = rs.get("target_anchor_offset", Vector2.ZERO)
	var center := Vector2(target_actor.grid_pos * tile_size) + Vector2(tile_size * 0.5, tile_size * 0.5) + off
	var ring := ReferenceRect.new()
	ring.border_color = Color(0.28, 0.92, 1.0, 0.94) if is_recommended_preview else Color(1.0, 0.84, 0.25, 0.98)
	ring.border_width = 1.5
	ring.editor_only = false
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.size = Vector2(9, 9)
	ring.position = center - Vector2(4.5, 4.5)
	overlay_layer.add_child(ring)
	var tag := Label.new()
	tag.text = ("★ " if is_recommended_preview else "◎ ") + String(rs.get("display_name", zone_id))
	tag.position = center + Vector2(-12, 6)
	tag.add_theme_font_size_override("font_size", 7)
	tag.add_theme_color_override("font_color", ring.border_color)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(tag)
