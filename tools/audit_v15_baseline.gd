extends Node

## Phase 0 Baseline Audit & Instrumentation Harness (v1.5 Sec 2)
## Reproducible fixed-seed scenarios measuring current combat lethality,
## injury progression, armor mitigation, and determinism BEFORE Phase 1-2 overhaul.

const FIXED_SEED := 150001


func _ready() -> void:
	SaveManager._save_disabled_for_tests = true
	ContentRegistry.ensure_loaded()
	ShortcutRegistry.ensure_input_map()

	print("=== PHASE 0 BASELINE AUDIT (Seed=%d) ===" % FIXED_SEED)
	var run1 := _run_full_audit(FIXED_SEED)
	var run2 := _run_full_audit(FIXED_SEED)
	var det_ok := (JSON.stringify(run1) == JSON.stringify(run2))
	print("[AUDIT] Determinism (identical seed -> identical metrics & trace): %s" % ("PASS" if det_ok else "FAIL"))
	print("")
	print("--- SAMPLE ATTACK_RESOLVED TRACE ---")
	print(CombatTraceLogger.format_trace_entry(run1.get("sample_trace", {})))
	print("")
	print("--- RECORDED BASELINE METRICS ---")
	for line in run1.get("summary_lines", []):
		print(line)
	get_tree().quit(0 if det_ok else 1)


func _build_env() -> Dictionary:
	var grid := GridService.new()
	add_child(grid)
	grid.clear_all(16, 12)
	for y in range(12):
		for x in range(16):
			grid.set_cell(Vector2i(x, y), true, false, false, &"stone", &"audit_room")
	var resolver := CombatResolver.new()
	add_child(resolver)
	var eff := EffectResolver.new()
	add_child(eff)
	resolver.setup(grid, eff, Callable(), null, Callable(), null, func() -> int: return 100)
	return {"grid": grid, "resolver": resolver, "eff": eff}


func _cleanup_env(env: Dictionary) -> void:
	(env["resolver"] as Node).free()
	(env["eff"] as Node).free()
	(env["grid"] as Node).free()


func _spawn(grid: GridService, id_str: String, is_p: bool, pos: Vector2i) -> Actor:
	var ad := ContentRegistry.get_actor(StringName(id_str))
	var act := Actor.new()
	act.setup(id_str, ad, pos, is_p)
	add_child(act)
	grid.register_actor(act)
	return act


func _reset_campaign_gear(armor: Dictionary) -> void:
	CampaignState.reset_to_new_campaign()
	CampaignState.run_active = true
	CampaignState.equipped_protection = armor.duplicate(true)
	CampaignState.run_equipped_protection = armor.duplicate(true)
	CampaignState.run_armor_durability.clear()
	for slot in armor.keys():
		var pd := ContentRegistry.get_protection(StringName(String(armor[slot])))
		if pd != null:
			CampaignState.run_armor_durability[slot] = pd.max_durability


func _simulate_enemy_vs_player(enemy_id: String, armor: Dictionary, attack_count: int, seed_offset: int) -> Dictionary:
	seed(FIXED_SEED + seed_offset)
	CombatTraceLogger.clear()
	CombatTraceLogger.set_seed(FIXED_SEED + seed_offset)
	_reset_campaign_gear(armor)
	var env := _build_env()
	var grid: GridService = env["grid"]
	var res: CombatResolver = env["resolver"]
	var player := _spawn(grid, "player", true, Vector2i(4, 5))
	var enemy := _spawn(grid, enemy_id, false, Vector2i(5, 5))
	enemy.alerted = true

	var hit_minor := -1
	var hit_mod := -1
	var hit_sev := -1
	var hit_crit := -1
	var hit_cap_loss := -1
	var hit_defeat := -1
	var one_hit_caps := 0
	var no_conseq := 0
	var total_raw := 0
	var total_abs := 0

	for i in range(1, attack_count + 1):
		if player.is_dead:
			break
		var pre_caps := AnatomyCapabilityService.evaluate_actor_capabilities(player)
		var pre_lost := (pre_caps.get("active_badges", []) as Array).size()
		var out := res.resolve_melee(enemy, player) if enemy_id != "security_drone" else res.resolve_ranged(enemy, player, enemy.data.base_melee_damage, "Security Bolt", &"drone_bolt")
		var trs := CombatTraceLogger.get_recent_traces(1)
		var last_t: Dictionary = trs[0] if not trs.is_empty() else {}
		total_raw += int(last_t.get("raw_force", 0))
		total_abs += int(last_t.get("armor_absorbed", 0))
		var post_caps := AnatomyCapabilityService.evaluate_actor_capabilities(player)
		var post_lost := (post_caps.get("active_badges", []) as Array).size()
		if int(last_t.get("final_integrity_loss", 0)) <= 0 and String(last_t.get("injury", "none")) == "none":
			no_conseq += 1
		if post_lost > pre_lost and hit_cap_loss < 0:
			hit_cap_loss = i
		if i == 1 and post_lost > pre_lost:
			one_hit_caps += 1
		for inj in player.anatomy_state.injuries:
			var sev := String(inj.get("severity", "minor"))
			if sev == "minor" and hit_minor < 0: hit_minor = i
			if sev == "moderate" and hit_mod < 0: hit_mod = i
			if sev in ["severe", "major"] and hit_sev < 0: hit_sev = i
			if sev == "critical" and hit_crit < 0: hit_crit = i
		if player.is_dead and hit_defeat < 0:
			hit_defeat = i

	var sample_t := CombatTraceLogger.get_recent_traces(1)[0] if not CombatTraceLogger.get_recent_traces(1).is_empty() else {}
	player.free()
	enemy.free()
	_cleanup_env(env)
	return {
		"enemy": enemy_id,
		"armored": not armor.is_empty(),
		"minor_hit": hit_minor,
		"mod_hit": hit_mod,
		"sev_hit": hit_sev,
		"crit_hit": hit_crit,
		"cap_loss_hit": hit_cap_loss,
		"defeat_hit": hit_defeat,
		"no_conseq_hits": no_conseq,
		"one_hit_caps": one_hit_caps,
		"armor_mit_pct": roundi(100.0 * float(total_abs) / float(maxi(1, total_raw))),
		"sample_trace": sample_t,
	}


func _run_full_audit(_seed: int) -> Dictionary:
	var scenarios := [
		_simulate_enemy_vs_player("spore_crawler", {}, 20, 1),
		_simulate_enemy_vs_player("needleback", {}, 20, 2),
		_simulate_enemy_vs_player("security_drone", {}, 20, 3),
		_simulate_enemy_vs_player("needleback", {"body": "light_recon_vest", "head": "ballistic_helmet"}, 20, 4),
		_simulate_enemy_vs_player("security_drone", {"body": "heavy_assault_cuirass", "head": "ballistic_helmet"}, 20, 5),
	]
	var lines: Array[String] = []
	for s in scenarios:
		lines.append(
			"%s [%s]: minor@%d mod@%d sev@%d crit@%d cap_loss@%d defeat@%d no_conseq=%d/20 armor_mit=%d%%" % [
				String(s["enemy"]),
				"ARMORED" if bool(s["armored"]) else "UNARMORED",
				int(s["minor_hit"]), int(s["mod_hit"]), int(s["sev_hit"]), int(s["crit_hit"]),
				int(s["cap_loss_hit"]), int(s["defeat_hit"]), int(s["no_conseq_hits"]), int(s["armor_mit_pct"]),
			]
		)
	var sample_t: Dictionary = scenarios[1].get("sample_trace", {})
	return {"scenarios": scenarios, "summary_lines": lines, "sample_trace": sample_t}
