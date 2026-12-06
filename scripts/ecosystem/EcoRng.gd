class_name EcoRng
extends RefCounted

## Isolated deterministic RNG utilities for off-screen ecosystem simulation.
## Never uses global RNG so cosmetic visuals/UI cannot mutate ecological outcomes.


static func seed_for(world_seed: int, world_day: int, subsystem: String, entity_key: String = "") -> int:
	var raw := "%d|%d|%s|%s" % [world_seed, world_day, subsystem, entity_key]
	var digest := raw.sha256_buffer()
	var acc: int = 0
	for i in range(7):
		acc = (acc << 8) | int(digest[i])
	var s := acc & 0x7FFFFFFFFFFFFFFF
	return s if s != 0 else 1


static func make_rng(world_seed: int, world_day: int, subsystem: String, entity_key: String = "") -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(world_seed, world_day, subsystem, entity_key)
	return rng


static func roll_chance(world_seed: int, world_day: int, subsystem: String, entity_key: String, prob: float) -> bool:
	if prob <= 0.0:
		return false
	if prob >= 1.0:
		return true
	var rng := make_rng(world_seed, world_day, subsystem, entity_key)
	return rng.randf() < prob


static func roll_int(world_seed: int, world_day: int, subsystem: String, entity_key: String, min_v: int, max_v: int) -> int:
	if max_v <= min_v:
		return min_v
	var rng := make_rng(world_seed, world_day, subsystem, entity_key)
	return rng.randi_range(min_v, max_v)
