class_name MaterialResolver
extends RefCounted


static func get_entity_tags(ent: WorldEntity) -> Array[StringName]:
	var out: Array[StringName] = []
	if ent == null or ent.data == null:
		return out
	if ent.data.material_id != &"":
		var m := ContentRegistry.get_material(ent.data.material_id)
		if m != null:
			for t in m.tags:
				if not out.has(t):
					out.append(t)
	for mt in ent.data.material_tags:
		var mapped := ContentRegistry.get_material(mt)
		if mapped != null:
			for t in mapped.tags:
				if not out.has(t):
					out.append(t)
		elif not out.has(mt):
			out.append(mt)
	for pt in ent.data.property_tags:
		if not out.has(pt):
			out.append(pt)
	if ent.data.conductive and not out.has(&"conductive"):
		out.append(&"conductive")
	if ent.data.transparent and not out.has(&"transparent"):
		out.append(&"transparent")
	if ent.is_pushable() and not out.has(&"pushable"):
		out.append(&"pushable")
	if ent.state != null and ent.state.is_charred and out.has(&"flammable"):
		out.erase(&"flammable")
	return out


static func get_conductivity(ent: WorldEntity) -> float:
	if ent == null or ent.data == null:
		return 0.0
	var tags := get_entity_tags(ent)
	if tags.has(&"insulating"):
		return 0.0
	var best := 1.0 if ent.data.conductive or tags.has(&"conductive") else 0.0
	if ent.data.material_id != &"":
		var m := ContentRegistry.get_material(ent.data.material_id)
		if m != null:
			best = maxf(best, m.conductivity)
	for mt in ent.data.material_tags:
		var m2 := ContentRegistry.get_material(mt)
		if m2 != null:
			best = maxf(best, m2.conductivity)
	return best


static func get_flammability(ent: WorldEntity) -> float:
	if ent == null or ent.data == null:
		return 0.0
	if ent.state != null and ent.state.is_charred:
		return 0.0
	var tags := get_entity_tags(ent)
	if tags.has(&"waterproof") or tags.has(&"non_flammable") or tags.has(&"fire_resistant"):
		return 0.0
	var best := 0.6 if tags.has(&"flammable") else 0.0
	if ent.data.material_id != &"":
		var m := ContentRegistry.get_material(ent.data.material_id)
		if m != null:
			best = maxf(best, m.flammability)
	for mt in ent.data.material_tags:
		var m2 := ContentRegistry.get_material(mt)
		if m2 != null:
			best = maxf(best, m2.flammability)
	return best


static func is_actor_conductive(actor: Actor) -> bool:
	if actor == null or actor.is_dead:
		return false
	var tags := actor.get_all_tags()
	if tags.has(&"insulating"):
		return false
	if tags.has(&"conductive") or tags.has(&"wet"):
		return true
	for sid in actor.status_effects.keys():
		if actor.has_status(String(sid)):
			var sdata := ContentRegistry.get_status(StringName(sid))
			if sdata != null and sdata.conductive_link:
				return true
	return false
