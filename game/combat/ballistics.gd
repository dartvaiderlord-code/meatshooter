class_name Ballistics extends RefCounted

static func fire(shooter: Fighter, fighters: Dictionary) -> Array:
	if not shooter.kit.fire():
		return []
	shooter.shield = 0.0
	var spec := shooter.kit.weapon()
	var start := shooter.eyes()
	var direction := shooter.facing()
	var end := start+direction*135
	var ray := PhysicsRayQueryParameters3D.create(start,end,5,shooter.rig.excluded)
	ray.collide_with_areas = true
	var hit := shooter.get_world_3d().direct_space_state.intersect_ray(ray)
	var normal := Vector3.ZERO
	var victim := 0
	var severed := []
	var fatal := false
	if hit:
		end = hit.position
		normal = hit.normal
		if hit.collider.has_meta("fighter"):
			var target: Fighter = fighters.get(hit.collider.get_meta("fighter"))
			if target and target.wounds.hp > 0 and target.shield <= 0:
				victim = target.id
				var part: String = hit.collider.get_meta("part")
				var lost := target.wounds.strike(part,spec)
				if lost:
					severed.append([part,target.rig.zones[part].global_transform,direction*4.2+Vector3.UP*2.1])
				target.kit.restrict(target.wounds.hands())
				fatal = target.wounds.hp <= 0
				if fatal:
					for k in target.wounds.integrity:
						if target.wounds.integrity[k]>0:
							severed.append([k,target.rig.zones[k].global_transform,direction*randf_range(1,3)+Vector3.UP*randf_range(0.4,1.4)])
					shooter.kills += 1
					target.deaths += 1
					target.spawn_delay = 3.0
				target.refresh()
	return [shooter.id,shooter.kit.slots[shooter.kit.active],start+direction*0.42-Vector3.UP*0.13,end,normal,victim,severed,fatal]
