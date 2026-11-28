class_name BotBrain extends RefCounted

var think := 0.0
var enemy: Fighter
var waypoint := Vector3.ZERO
var target_part := "torso"
var visible_enemy := false
var aim_error := Vector2.ZERO

func update(actor: Fighter, roster: Dictionary, arena: FoundryArena, dt: float) -> Dictionary:
	think -= dt
	if think <= 0:
		think = randf_range(0.18,0.34)
		choose(actor,roster)
		if enemy:
			var map := arena.nav.get_navigation_map()
			waypoint = enemy.position
			if not visible_enemy and NavigationServer3D.map_get_iteration_id(map) > 0:
				var path := NavigationServer3D.map_get_path(map,actor.position,enemy.position,true)
				for corner in path:
					if actor.position.distance_to(corner) > 0.9:
						waypoint = corner
						break
			var parts := enemy.wounds.integrity.keys().filter(func(k): return enemy.wounds.integrity[k] > 0)
			target_part = "torso" if randf() < 0.35 else parts.pick_random()
			aim_error = Vector2(randf_range(-0.025,0.025),randf_range(-0.02,0.02))
	var cmd := {"axis":Vector2.ZERO,"fire":false,"sprint":false,"jump":false}
	if not is_instance_valid(enemy) or enemy.wounds.hp <= 0:
		return cmd
	var aim: Vector3 = enemy.rig.zones[target_part].global_position if visible_enemy else waypoint+Vector3.UP*1.4
	var dir := actor.eyes().direction_to(aim)
	var angle := atan2(-dir.x,-dir.z) + aim_error.x
	actor.yaw = rotate_toward(actor.yaw,angle,dt*4.6)
	actor.pitch = move_toward(actor.pitch,asin(clampf(dir.y,-1,1))+aim_error.y,dt*3.5)
	if visible_enemy:
		cmd.fire = absf(angle_difference(actor.yaw,angle)) < 0.09
		cmd.axis = Vector2(sin(actor.phase*0.10+actor.id)*0.7,-0.5 if actor.position.distance_to(enemy.position)>10 else 0.0)
	else:
		cmd.axis = Vector2(0,-1)
		cmd.sprint = true
	return cmd

func choose(actor: Fighter, roster: Dictionary):
	enemy = null
	visible_enemy = false
	var best := INF
	var world := actor.get_world_3d().direct_space_state
	for candidate: Fighter in roster.values():
		if candidate == actor or candidate.wounds.hp <= 0:
			continue
		var ray := PhysicsRayQueryParameters3D.create(actor.eyes(),candidate.eyes(),1)
		var seen := world.intersect_ray(ray).is_empty()
		var score := actor.position.distance_to(candidate.position) + (0.0 if seen else 120.0)
		if score < best:
			best = score
			enemy = candidate
			visible_enemy = seen
