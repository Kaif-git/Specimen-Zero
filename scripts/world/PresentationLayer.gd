class_name PresentationLayer
extends Node2D

const TILE_SIZE := 16
const MAX_ACTIVE_VFX := 64

var camera: Camera2D
var sfx: SoundEffects
var _active_vfx_count: int = 0


func setup(p_camera: Camera2D, p_sfx: SoundEffects = null) -> void:
	camera = p_camera
	sfx = p_sfx


func handle_event(ev: PresentationEvent) -> void:
	if ev == null:
		return
	var reduced := bool(CampaignState.settings.get("reduced_animation", false))

	match ev.event_type:
		&"projectile_fired", &"projectile_blocked":
			_spawn_projectile_vfx(ev, reduced)
		&"melee_performed", &"attack_started":
			_spawn_melee_vfx(ev, reduced)
		&"ability_cast":
			_spawn_ability_vfx(ev, reduced)
		&"damage_applied", &"attack_hit":
			_spawn_floating_text(ev.target_cell, "-%d" % ev.amount, Color(0.98, 0.34, 0.30))
			if ev.target_id == "player":
				_nudge_camera(clampf(1.8 + float(ev.amount) * 0.28, 2.0, 4.2))
				_spawn_ring_burst(_cell_center(ev.target_cell), Color(0.98, 0.25, 0.25), 2.1, reduced)
			elif ev.amount >= 7:
				_nudge_camera(1.5)
		&"body_region_hit":
			_spawn_region_hit_cue(ev, reduced)
		&"armour_deflected":
			if ev.cause_name == "PARRIED" or ev.cause_name == "HARD PARRY":
				_spawn_floating_text(ev.target_cell, "PARRIED!", Color(0.32, 0.96, 0.86))
				_spawn_ring_burst(_cell_center(ev.target_cell), Color(0.32, 0.96, 0.86), 2.2, reduced)
			else:
				_spawn_armour_deflect_vfx(ev, reduced)
		&"attack_missed_or_blocked":
			_spawn_floating_text(ev.target_cell, ev.cause_name if ev.cause_name != "" else "MISS", Color(0.70, 0.74, 0.82))
		&"bleed_applied":
			_spawn_floating_text(ev.target_cell, "BLEED", Color(0.90, 0.18, 0.24))
		&"actor_healed":
			_spawn_floating_text(ev.target_cell, "+%d" % ev.amount, Color(0.36, 0.90, 0.56))
		&"actor_staggered":
			_spawn_floating_text(ev.target_cell, "STAGGER", Color(0.98, 0.80, 0.28))
			_spawn_ring_burst(_cell_center(ev.target_cell), Color(0.98, 0.80, 0.28), 1.6, reduced)
		&"actor_interrupted":
			_spawn_floating_text(ev.target_cell, "INTERRUPT", Color(0.32, 0.92, 1.0))
			_spawn_ring_burst(_cell_center(ev.target_cell), Color(0.32, 0.92, 1.0), 2.0, reduced)
			if sfx != null:
				sfx.play(&"interrupt")
		&"actor_pushed", &"actor_displaced":
			_spawn_displacement_vfx(ev, reduced)
		&"actor_dashed":
			_spawn_dash_vfx(ev, reduced)
		&"actor_ran":
			_spawn_run_vfx(ev, reduced)


func _cell_center(c: Vector2i) -> Vector2:
	return Vector2(c * TILE_SIZE) + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)


func _can_spawn_vfx(reduced: bool) -> bool:
	if reduced or DisplayServer.get_name() == "headless":
		return false
	return _active_vfx_count < MAX_ACTIVE_VFX


func _register_vfx(node: Node, lifetime: float) -> void:
	_active_vfx_count += 1
	add_child(node)
	var tw := create_tween()
	tw.tween_interval(lifetime)
	tw.tween_callback(func() -> void:
		_active_vfx_count = maxi(0, _active_vfx_count - 1)
		if is_instance_valid(node):
			node.queue_free()
	)


func _spawn_pixel_rect(pos: Vector2, sz: Vector2, col: Color, lifetime: float, vel: Vector2 = Vector2.ZERO) -> void:
	if _active_vfx_count >= MAX_ACTIVE_VFX:
		return
	var r := ColorRect.new()
	r.size = sz
	r.position = pos - sz * 0.5
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_vfx_count += 1
	add_child(r)
	var tw := create_tween()
	if vel != Vector2.ZERO:
		tw.tween_property(r, "position", r.position + vel, lifetime)
		tw.parallel().tween_property(r, "modulate:a", 0.0, lifetime)
	else:
		tw.tween_property(r, "modulate:a", 0.0, lifetime)
	tw.tween_callback(func() -> void:
		_active_vfx_count = maxi(0, _active_vfx_count - 1)
		if is_instance_valid(r):
			r.queue_free()
	)


func _spawn_ring_burst(pos: Vector2, col: Color, target_scale: float = 1.8, reduced: bool = false) -> void:
	if not _can_spawn_vfx(reduced):
		return
	var ring := ReferenceRect.new()
	ring.border_color = col
	ring.border_width = 1.5
	ring.editor_only = false
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.size = Vector2(8, 8)
	ring.position = pos - Vector2(4, 4)
	ring.pivot_offset = Vector2(4, 4)
	_active_vfx_count += 1
	add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector2(target_scale, target_scale), 0.12)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func() -> void:
		_active_vfx_count = maxi(0, _active_vfx_count - 1)
		if is_instance_valid(ring):
			ring.queue_free()
	)


func _spawn_dust_puff(pos: Vector2, col: Color = Color(0.72, 0.70, 0.64, 0.65), count: int = 3) -> void:
	var dirs := [Vector2(-4, -3), Vector2(4, -2), Vector2(0, 4), Vector2(-3, 3)]
	for i in range(mini(count, dirs.size())):
		_spawn_pixel_rect(pos, Vector2(2, 2), col, 0.18, dirs[i])


func _spawn_arc_slash(pos: Vector2, col: Color, wide: bool = false) -> void:
	if _active_vfx_count >= MAX_ACTIVE_VFX:
		return
	var line := Line2D.new()
	var span := 8.0 if wide else 6.0
	line.points = PackedVector2Array([pos + Vector2(-span, -span), pos + Vector2(2, -1), pos + Vector2(span, span)])
	line.width = 2.5 if wide else 1.5
	line.default_color = col
	_active_vfx_count += 1
	add_child(line)
	var tw := create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.13)
	tw.tween_callback(func() -> void:
		_active_vfx_count = maxi(0, _active_vfx_count - 1)
		if is_instance_valid(line):
			line.queue_free()
	)


func _spawn_projectile_vfx(ev: PresentationEvent, reduced: bool) -> void:
	var p0 := _cell_center(ev.source_cell)
	var p1 := _cell_center(ev.target_cell)
	var key := ev.presentation_key
	var col := Color(0.98, 0.86, 0.36, 1.0)
	var cue := &"melee_hit"
	if key == &"drone_bolt" or key == &"sentry_beam":
		col = Color(0.98, 0.36, 0.28, 1.0)
		cue = &"pistol_fire"
	elif key == &"spore_glob":
		col = Color(0.72, 0.86, 0.32, 1.0)
		cue = &"ability_pulse"

	if sfx != null:
		sfx.play(cue)
	if not _can_spawn_vfx(reduced):
		return

	_spawn_pixel_rect(p0, Vector2(5, 5), col, 0.08)

	var tracer := Line2D.new()
	tracer.points = PackedVector2Array([p0, p1])
	tracer.width = 2.0
	tracer.default_color = Color(col.r, col.g, col.b, 0.55)
	_register_vfx(tracer, 0.12)

	var bolt := ColorRect.new()
	bolt.size = Vector2(4, 4)
	bolt.position = p0 - Vector2(2, 2)
	bolt.color = Color.WHITE.lerp(col, 0.5)
	bolt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_vfx_count += 1
	add_child(bolt)
	var btw := create_tween()
	btw.tween_property(bolt, "position", p1 - Vector2(2, 2), 0.09)
	btw.tween_callback(func() -> void:
		_active_vfx_count = maxi(0, _active_vfx_count - 1)
		_spawn_ring_burst(p1, col, 1.7, false)
		if is_instance_valid(bolt):
			bolt.queue_free()
	)


func _spawn_melee_vfx(ev: PresentationEvent, reduced: bool) -> void:
	var key := ev.presentation_key
	if sfx != null:
		if key in [&"heavy_strike", &"hammer_impact"]:
			sfx.play(&"heavy_hit")
		elif key == &"parry":
			sfx.play(&"interrupt")
		else:
			sfx.play(&"melee_hit")
	if not _can_spawn_vfx(reduced):
		return

	var p0 := _cell_center(ev.source_cell)
	var cells := ev.affected_cells if not ev.affected_cells.is_empty() else [ev.target_cell]

	match key:
		&"feint":
			# Subtle false-start arc, never shows damaging hit flash
			var pc := _cell_center(cells[0])
			_spawn_arc_slash(p0.lerp(pc, 0.5), Color(0.55, 0.85, 0.95, 0.55), false)
		&"parry":
			var pc := _cell_center(cells[0])
			_spawn_ring_burst(pc, Color(0.32, 0.94, 1.0, 0.95), 1.9, false)
			_spawn_pixel_rect(pc, Vector2(5, 5), Color(1.0, 0.96, 0.72), 0.12)
		&"heavy_strike":
			_nudge_camera(2.0)
			for c in cells:
				var pc := _cell_center(c)
				_spawn_arc_slash(pc, Color(1.0, 0.65, 0.24, 0.95), true)
				_spawn_ring_burst(pc, Color(1.0, 0.65, 0.24, 0.95), 2.0, false)
				_spawn_dust_puff(pc, Color(0.75, 0.66, 0.54, 0.65), 3)
		&"hammer_impact":
			_nudge_camera(2.4)
			for c in cells:
				var pc := _cell_center(c)
				_spawn_ring_burst(pc, Color(0.98, 0.76, 0.28, 0.95), 2.2, false)
				_spawn_dust_puff(pc, Color(0.68, 0.62, 0.54, 0.75), 4)
		&"thrust", &"disrupting_thrust":
			var end_p := _cell_center(cells[-1])
			var line := Line2D.new()
			line.points = PackedVector2Array([p0, end_p])
			line.width = 2.0
			line.default_color = Color(0.36, 0.92, 1.0, 0.95)
			_register_vfx(line, 0.14)
			_spawn_ring_burst(end_p, Color(0.36, 0.92, 1.0, 0.95), 1.6, false)
		&"lunge":
			var end_p := _cell_center(cells[-1])
			_spawn_dust_puff(p0, Color(0.50, 0.90, 0.75, 0.65), 3)
			var line := Line2D.new()
			line.points = PackedVector2Array([p0, end_p])
			line.width = 2.0
			line.default_color = Color(0.42, 0.96, 0.72, 0.95)
			_register_vfx(line, 0.14)
			_spawn_arc_slash(end_p, Color(0.42, 0.96, 0.72, 0.95), false)
		&"retreat_cut":
			var pc := _cell_center(cells[0])
			_spawn_arc_slash(pc, Color(0.95, 0.88, 0.68, 0.95), false)
			_spawn_dust_puff(p0, Color(0.72, 0.72, 0.78, 0.55), 3)
		&"wide_swing", &"sweeping_strike":
			for c in cells:
				var pc := _cell_center(c)
				_spawn_arc_slash(pc, Color(0.98, 0.84, 0.42, 0.90), true)
				_spawn_ring_burst(pc, Color(0.98, 0.84, 0.42, 0.85), 1.5, false)
		&"knockback", &"hook":
			var pc := _cell_center(cells[0])
			var line := Line2D.new()
			line.points = PackedVector2Array([p0, pc])
			line.width = 2.2
			line.default_color = Color(0.84, 0.90, 0.98, 0.90)
			_register_vfx(line, 0.14)
			_spawn_ring_burst(pc, Color(0.84, 0.90, 0.98, 0.90), 1.7, false)
		_:
			for c in cells:
				var pc := _cell_center(c)
				_spawn_arc_slash(pc, Color(0.95, 0.92, 0.78, 0.95), false)
				_spawn_ring_burst(pc, Color(0.95, 0.92, 0.78, 0.90), 1.4, false)


func _spawn_ability_vfx(ev: PresentationEvent, reduced: bool) -> void:
	if sfx != null:
		sfx.play(&"ability_pulse")
	if not _can_spawn_vfx(reduced):
		return
	for c in ev.affected_cells:
		_spawn_ring_burst(_cell_center(c), Color(0.30, 0.92, 1.0, 0.95), 1.8, false)


func _spawn_dash_vfx(ev: PresentationEvent, reduced: bool) -> void:
	if sfx != null:
		sfx.play(&"melee_hit")
	if not _can_spawn_vfx(reduced):
		return
	_spawn_dust_puff(_cell_center(ev.source_cell), Color(0.34, 0.86, 0.96, 0.65), 3)
	for c in ev.affected_cells:
		_spawn_pixel_rect(_cell_center(c), Vector2(10, 10), Color(0.30, 0.86, 0.96, 0.42), 0.16)
	_spawn_ring_burst(_cell_center(ev.target_cell), Color(0.36, 0.92, 1.0, 0.85), 1.6, false)


func _spawn_run_vfx(ev: PresentationEvent, reduced: bool) -> void:
	if not _can_spawn_vfx(reduced):
		return
	for c in ev.affected_cells:
		_spawn_dust_puff(_cell_center(c), Color(0.68, 0.66, 0.60, 0.50), 2)


func _spawn_displacement_vfx(ev: PresentationEvent, reduced: bool) -> void:
	var collided := bool(ev.extra.get("collided", false))
	_spawn_floating_text(ev.target_cell, "SLAM!" if collided else "PUSH", Color(0.98, 0.72, 0.34) if collided else Color(0.82, 0.88, 0.96))
	if not _can_spawn_vfx(reduced):
		return
	var line := Line2D.new()
	line.points = PackedVector2Array([_cell_center(ev.source_cell), _cell_center(ev.target_cell)])
	line.width = 2.0
	line.default_color = Color(0.84, 0.90, 0.98, 0.85)
	_register_vfx(line, 0.14)
	if collided:
		_nudge_camera(2.0)
		_spawn_dust_puff(_cell_center(ev.target_cell), Color(0.96, 0.68, 0.34, 0.80), 4)


func _spawn_armour_deflect_vfx(ev: PresentationEvent, reduced: bool) -> void:
	_spawn_floating_text(ev.target_cell, "DEFLECT", Color(0.58, 0.78, 0.96))
	if not _can_spawn_vfx(reduced):
		return
	var pc := _cell_center(ev.target_cell)
	_spawn_pixel_rect(pc, Vector2(6, 6), Color(0.68, 0.84, 0.98, 0.85), 0.12)


func _spawn_region_hit_cue(ev: PresentationEvent, reduced: bool) -> void:
	if not _can_spawn_vfx(reduced):
		return
	var rname := String(ev.extra.get("region_name", ""))
	if rname != "":
		var new_st := String(ev.extra.get("new_state", "normal"))
		var old_st := String(ev.extra.get("old_state", "normal"))
		var l_dmg := int(ev.extra.get("local_dmg", 0))
		var shifted := (new_st != old_st and new_st != "normal")
		var lbl := Label.new()
		if shifted:
			lbl.text = "%s %s!" % [rname.to_upper(), new_st.replace("_", " ").to_upper()]
			lbl.add_theme_color_override("font_color", Color(0.98, 0.32, 0.26, 0.98))
		elif l_dmg > 0:
			lbl.text = "%s (-%d)" % [rname, l_dmg]
			lbl.add_theme_color_override("font_color", Color(0.96, 0.78, 0.42, 0.94))
		else:
			lbl.text = rname
			lbl.add_theme_color_override("font_color", Color(0.96, 0.78, 0.42, 0.92))
		lbl.position = Vector2(ev.target_cell * TILE_SIZE) + Vector2(-8, -20)
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.z_index = 13
		_active_vfx_count += 1
		add_child(lbl)
		var tw := create_tween()
		tw.tween_property(lbl, "position:y", lbl.position.y - 8.0, 0.65)
		tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.65)
		tw.tween_callback(func() -> void:
			_active_vfx_count = maxi(0, _active_vfx_count - 1)
			if is_instance_valid(lbl):
				lbl.queue_free()
		)


func _spawn_floating_text(cell: Vector2i, text: String, col: Color) -> void:
	if bool(CampaignState.settings.get("reduced_animation", false)) or DisplayServer.get_name() == "headless":
		return
	if _active_vfx_count >= MAX_ACTIVE_VFX:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.position = Vector2(cell * TILE_SIZE) + Vector2(-2, -10)
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", col)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 12
	_active_vfx_count += 1
	add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 10.0, 0.45)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func() -> void:
		_active_vfx_count = maxi(0, _active_vfx_count - 1)
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


func _nudge_camera(px: float) -> void:
	if camera == null or bool(CampaignState.settings.get("reduced_shake", false)):
		return
	camera.offset = Vector2(px, -px * 0.5)
	var tw := create_tween()
	tw.tween_property(camera, "offset", Vector2.ZERO, 0.10)
