extends Node2D

const PixelSprites = preload("res://scripts/pixel_sprites.gd")
const GridFOV = preload("res://scripts/fov.gd")
const CatacombsGenerator = preload("res://scripts/dungeon_generator.gd")

const TILE_SIZE := 16
const MAP_W := 40
const MAP_H := 30
const FOV_RADIUS := 8

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var decal_layer: TileMapLayer = $DecalLayer
@onready var wall_layer: TileMapLayer = $WallLayer
@onready var decor_layer: TileMapLayer = $DecorLayer
@onready var props_root: Node2D = $Props
@onready var entities_root: Node2D = $Entities
@onready var fog_sprite: Sprite2D = $FogSprite
@onready var camera: Camera2D = $Camera2D

@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var log_label: Label = $HUD/BottomBar/VBox/LogLabel
@onready var banner_label: Label = $HUD/GameOverBanner

var _use_test_map := false
var _fullbright := false
var _depth := 1
var _turns := 0
var _kills := 0
var _gold := 0

var _player_pos := Vector2i.ZERO
var _stairs_pos := Vector2i(-1, -1)
var _hp := 24
var _max_hp := 24
var _atk := 5
var _def := 1
var _dead := false

var _enemies: Array = []   # {pos: Vector2i, kind: String, hp: int, max_hp: int, atk: int, spr: Sprite2D, alerted: bool}
var _items: Array = []     # {pos: Vector2i, kind: String, spr: Sprite2D}
var _traps: Array = []     # {pos: Vector2i, spr: AnimatedSprite2D, armed: bool}

var _visible: Dictionary = {}
var _explored: Dictionary = {}
var _fog_image: Image
var _fog_texture: ImageTexture
var _player_spr: Sprite2D
var _logs: Array[String] = []


func _ready() -> void:
	_fog_image = Image.create(MAP_W, MAP_H, false, Image.FORMAT_RGBA8)
	_fog_texture = ImageTexture.create_from_image(_fog_image)
	fog_sprite.texture = _fog_texture
	fog_sprite.centered = false
	fog_sprite.scale = Vector2(TILE_SIZE, TILE_SIZE)
	fog_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	camera.position = Vector2(MAP_W * TILE_SIZE * 0.5, MAP_H * TILE_SIZE * 0.5)
	_start_new_run()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	if event.is_action_pressed("restart_game"):
		_start_new_run()
		return

	if event.keycode == KEY_TAB:
		_use_test_map = not _use_test_map
		_add_log("Switched to %s." % ("Reference Test Catacombs" if _use_test_map else "Procedural Catacombs"))
		_load_level(1)
		return

	if event.keycode == KEY_F:
		_fullbright = not _fullbright
		_refresh_visibility()
		_add_log("Fog of War: %s." % ("OFF (Inspection)" if _fullbright else "ON"))
		return

	if _dead:
		return

	var move_dir := Vector2i.ZERO
	if event.is_action_pressed("move_up"):
		move_dir = Vector2i(0, -1)
	elif event.is_action_pressed("move_down"):
		move_dir = Vector2i(0, 1)
	elif event.is_action_pressed("move_left"):
		move_dir = Vector2i(-1, 0)
	elif event.is_action_pressed("move_right"):
		move_dir = Vector2i(1, 0)
	elif event.is_action_pressed("wait_turn"):
		_add_log("You wait a turn.")
		_advance_turn()
		return
	elif event.keycode == KEY_E or event.keycode == KEY_ENTER:
		if _player_pos == _stairs_pos or _is_stairs_tile(_player_pos):
			_depth += 1
			_add_log("You descend to Catacombs Depth %d." % _depth)
			_load_level(_depth)
		else:
			_add_log("No stairs here to descend.")
		return

	if move_dir != Vector2i.ZERO:
		_try_player_step(move_dir)


func _start_new_run() -> void:
	_depth = 1
	_turns = 0
	_kills = 0
	_gold = 0
	_max_hp = 24
	_hp = _max_hp
	_atk = 5
	_def = 1
	_dead = false
	_logs.clear()
	banner_label.visible = false
	_add_log("Entered the Catacombs. Press [Tab] to inspect Reference Test Map.")
	_load_level(1)


func _load_level(depth: int) -> void:
	_depth = depth
	_explored.clear()
	_visible.clear()
	_enemies.clear()
	_items.clear()
	_traps.clear()
	for c in entities_root.get_children():
		c.queue_free()

	var info: Dictionary
	if _use_test_map:
		info = CatacombsGenerator.build_from_test_map(floor_layer, decal_layer, wall_layer, decor_layer, props_root)
	else:
		info = CatacombsGenerator.generate_procedural(depth, MAP_W, MAP_H, floor_layer, decal_layer, wall_layer, decor_layer, props_root)

	_player_pos = info["player_start"]
	_stairs_pos = info["stairs_pos"]

	# Traps (animated spikes)
	var spike_frames: SpriteFrames = load("res://resources/anim_spike.tres")
	for tp in info["trap_spawns"]:
		var pos: Vector2i = tp
		if _is_blocked(pos):
			continue
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = spike_frames
		spr.animation = &"default"
		spr.frame = 0
		spr.centered = false
		spr.position = Vector2(pos * TILE_SIZE)
		entities_root.add_child(spr)
		_traps.append({"pos": pos, "spr": spr, "armed": true})

	# Items
	for it in info["item_spawns"]:
		var pos: Vector2i = it["pos"]
		if _is_blocked(pos):
			continue
		var kind: String = it["kind"]
		var spr := Sprite2D.new()
		spr.texture = PixelSprites.get_sprite(kind)
		spr.centered = false
		spr.position = Vector2(pos * TILE_SIZE)
		entities_root.add_child(spr)
		_items.append({"pos": pos, "kind": kind, "spr": spr})

	# Enemies
	for en in info["enemy_spawns"]:
		var pos: Vector2i = en["pos"]
		if _is_blocked(pos) or pos == _player_pos:
			continue
		var kind: String = en["kind"]
		var stats := _enemy_stats(kind, depth)
		var spr := Sprite2D.new()
		spr.texture = PixelSprites.get_sprite(kind)
		spr.centered = false
		spr.position = Vector2(pos * TILE_SIZE)
		entities_root.add_child(spr)
		_enemies.append({
			"pos": pos,
			"kind": kind,
			"hp": stats.hp,
			"max_hp": stats.hp,
			"atk": stats.atk,
			"spr": spr,
			"alerted": false,
		})

	# Player sprite
	_player_spr = Sprite2D.new()
	_player_spr.texture = PixelSprites.get_sprite("player")
	_player_spr.centered = false
	_player_spr.z_index = 2
	_player_spr.position = Vector2(_player_pos * TILE_SIZE)
	entities_root.add_child(_player_spr)

	_refresh_visibility()
	_update_hud()


func _enemy_stats(kind: String, depth: int) -> Dictionary:
	var scale_hp := (depth - 1) * 2
	var scale_atk := (depth - 1) / 2
	match kind:
		"bat":
			return {"hp": 5 + scale_hp / 2, "atk": 2 + scale_atk}
		"warden":
			return {"hp": 14 + scale_hp, "atk": 5 + scale_atk}
		_:
			return {"hp": 8 + scale_hp, "atk": 3 + scale_atk}


func _try_player_step(dir: Vector2i) -> void:
	var target := _player_pos + dir
	if target.x < 0 or target.x >= MAP_W or target.y < 0 or target.y >= MAP_H:
		return

	var enemy = _enemy_at(target)
	if enemy != null:
		_attack_enemy(enemy)
		_advance_turn()
		return

	if _is_blocked(target):
		return

	_player_pos = target
	_player_spr.position = Vector2(_player_pos * TILE_SIZE)

	_check_items_and_traps()
	if _player_pos == _stairs_pos or _is_stairs_tile(_player_pos):
		_add_log("Stairs down here — press [E] or [Enter] to descend.")

	_advance_turn()


func _attack_enemy(enemy: Dictionary) -> void:
	var dmg := maxi(1, _atk + randi_range(-1, 1))
	enemy["hp"] -= dmg
	enemy["alerted"] = true
	_flash_sprite(enemy["spr"], Color(1.5, 0.4, 0.4))
	if enemy["hp"] <= 0:
		_kills += 1
		_gold += 15 if enemy["kind"] == "warden" else 6
		_add_log("You slay the %s for %d dmg!" % [enemy["kind"].capitalize(), dmg])
		enemy["spr"].queue_free()
		_enemies.erase(enemy)
	else:
		_add_log("You strike %s for %d dmg (%d/%d HP)." % [enemy["kind"].capitalize(), dmg, enemy["hp"], enemy["max_hp"]])


func _check_items_and_traps() -> void:
	for i in range(_items.size() - 1, -1, -1):
		var it: Dictionary = _items[i]
		if it["pos"] == _player_pos:
			if it["kind"] == "potion":
				var heal := mini(_max_hp - _hp, 8)
				_hp += heal
				_add_log("Drank Crimson Vial (+%d HP)." % heal)
			else:
				_gold += 25
				_atk += 1
				_add_log("Found Golden Relic! (+25 Gold, +1 ATK)")
			it["spr"].queue_free()
			_items.remove_at(i)

	for tr in _traps:
		if tr["pos"] == _player_pos and tr["armed"]:
			tr["armed"] = false
			tr["spr"].play("default")
			var dmg := maxi(1, 3 - _def)
			_hp = maxi(0, _hp - dmg)
			_add_log("Spike trap springs! You take %d damage." % dmg)
			_flash_sprite(_player_spr, Color(1.5, 0.3, 0.3))
			if _hp <= 0:
				_trigger_death()


func _advance_turn() -> void:
	if _dead:
		return
	_turns += 1
	_refresh_visibility()

	# Enemy turns
	for enemy in _enemies:
		var epos: Vector2i = enemy["pos"]
		if _visible.has(epos):
			enemy["alerted"] = true
		if not enemy["alerted"]:
			continue

		var dist := absi(epos.x - _player_pos.x) + absi(epos.y - _player_pos.y)
		if dist == 1:
			var dmg := maxi(1, int(enemy["atk"]) - _def + randi_range(0, 1))
			_hp = maxi(0, _hp - dmg)
			_flash_sprite(_player_spr, Color(1.5, 0.3, 0.3))
			_add_log("%s hits you for %d dmg!" % [enemy["kind"].capitalize(), dmg])
			if _hp <= 0:
				_trigger_death()
				break
		else:
			var step := _choose_enemy_step(epos, _player_pos)
			if step != epos and not _is_blocked(step) and _enemy_at(step) == null and step != _player_pos:
				enemy["pos"] = step
				enemy["spr"].position = Vector2(step * TILE_SIZE)

	_refresh_visibility()
	_update_hud()


func _choose_enemy_step(from: Vector2i, to: Vector2i) -> Vector2i:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var best := from
	var best_d := absi(from.x - to.x) + absi(from.y - to.y)
	for d in dirs:
		var cand: Vector2i = from + d
		if _is_blocked(cand) or _enemy_at(cand) != null:
			continue
		var cd := absi(cand.x - to.x) + absi(cand.y - to.y)
		if cd < best_d:
			best_d = cd
			best = cand
	return best


func _trigger_death() -> void:
	_dead = true
	banner_label.visible = true
	_add_log("You perished on Depth %d. Press [R] to restart." % _depth)
	_update_hud()


func _refresh_visibility() -> void:
	_visible = GridFOV.compute_fov(_player_pos, FOV_RADIUS, MAP_W, MAP_H, _is_opaque)
	for p in _visible.keys():
		_explored[p] = true

	GridFOV.update_fog_image(_fog_image, MAP_W, MAP_H, _player_pos, FOV_RADIUS, _visible, _explored, _fullbright)
	_fog_texture.update(_fog_image)

	for en in _enemies:
		en["spr"].visible = _fullbright or _visible.has(en["pos"])
	for it in _items:
		it["spr"].visible = _fullbright or _explored.has(it["pos"])
		it["spr"].modulate = Color.WHITE if (_fullbright or _visible.has(it["pos"])) else Color(0.45, 0.48, 0.55)
	for tr in _traps:
		tr["spr"].visible = _fullbright or _explored.has(tr["pos"])


func _is_blocked(pos: Vector2i) -> bool:
	if pos.x < 0 or pos.x >= MAP_W or pos.y < 0 or pos.y >= MAP_H:
		return true
	if floor_layer.get_cell_source_id(pos) == -1 and decal_layer.get_cell_source_id(pos) == -1 and wall_layer.get_cell_source_id(pos) == -1:
		return true
	for layer: TileMapLayer in [decor_layer, wall_layer]:
		var td: TileData = layer.get_cell_tile_data(pos)
		if td != null and bool(td.get_custom_data("blocks_movement")):
			return true
	return false


func _is_opaque(pos: Vector2i) -> bool:
	if pos.x < 0 or pos.x >= MAP_W or pos.y < 0 or pos.y >= MAP_H:
		return true
	var td: TileData = wall_layer.get_cell_tile_data(pos)
	if td != null and bool(td.get_custom_data("blocks_sight")):
		return true
	return false


func _is_stairs_tile(pos: Vector2i) -> bool:
	for layer: TileMapLayer in [decal_layer, wall_layer]:
		var td: TileData = layer.get_cell_tile_data(pos)
		if td != null and String(td.get_custom_data("tile_kind")) == "stairs_down":
			return true
	return false


func _enemy_at(pos: Vector2i):
	for en in _enemies:
		if en["pos"] == pos:
			return en
	return null


func _flash_sprite(spr: CanvasItem, col: Color) -> void:
	if not is_instance_valid(spr):
		return
	spr.modulate = col
	var tw := create_tween()
	tw.tween_property(spr, "modulate", Color.WHITE, 0.14)


func _add_log(msg: String) -> void:
	_logs.append(msg)
	if _logs.size() > 3:
		_logs.remove_at(0)
	if is_instance_valid(log_label):
		log_label.text = "\n".join(_logs)


func _update_hud() -> void:
	var mode_str := "Test Scene" if _use_test_map else "Procedural"
	status_label.text = "Depth %d  |  HP %d/%d  |  ATK %d  |  Gold %d  |  Kills %d  |  Turn %d  |  [%s]" % [
		_depth, _hp, _max_hp, _atk, _gold, _kills, _turns, mode_str
	]
	log_label.text = "\n".join(_logs)
