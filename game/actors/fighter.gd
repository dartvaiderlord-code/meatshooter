class_name Fighter extends CharacterBody3D

var id: int
var callsign: String
var rig := FighterRig.new()
var wounds := Injury.new()
var kit := Loadout.new()
var pitch := 0.0
var yaw := 0.0
var spawn_delay := 0.0
var shield := 0.0
var kills := 0
var deaths := 0
var generation := 0
var phase := 0.0
var goal_pos := Vector3.ZERO
var remote_yaw := 0.0
var remote_speed := 0.0
var has_snapshot := false

func setup(key: int, title: String, first: int, second: int):
	id = key
	callsign = title
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.42
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.78
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)
	add_child(rig)
	rig.build(key)
	kit.reset(first,second)
	refresh()

func refresh():
	rig.sync(wounds,kit.slots[kit.active] if kit.active >= 0 else -1)

func revive(p: Vector3, angle: float):
	global_position = p
	yaw = angle
	rotation.y = yaw
	pitch = 0.0
	velocity = Vector3.ZERO
	wounds.reset()
	kit.reset(kit.slots[0],kit.slots[1])
	spawn_delay = 0.0
	shield = 1.3
	generation += 1
	refresh()

func eyes() -> Vector3:
	return global_position + Vector3.UP*1.70

func facing() -> Vector3:
	return Basis.from_euler(Vector3(pitch,yaw,0)) * Vector3.FORWARD

func walk(axis: Vector2, sprint: bool, jump: bool, dt: float):
	rotation.y = yaw
	var wish := transform.basis * Vector3(axis.x,0,axis.y).limit_length(1)
	var pace := wounds.speed(sprint)
	velocity.x = move_toward(velocity.x, wish.x*pace, dt*34)
	velocity.z = move_toward(velocity.z, wish.z*pace, dt*34)
	if is_on_floor() and jump and wounds.integrity.leg_l > 0 and wounds.integrity.leg_r > 0:
		velocity.y = 6
	else:
		velocity.y -= 19.5*dt
	# Walk over ordinary Source steps while keeping full-height walls solid.
	var horizontal := Vector3(velocity.x,0,velocity.z)*dt
	if is_on_floor() and horizontal.length_squared() > 0.00001 and test_move(global_transform,horizontal):
		var up := Vector3.UP*0.40
		var raised := global_transform.translated(up)
		if not test_move(global_transform,up) and not test_move(raised,horizontal) and test_move(raised.translated(horizontal),-up):
			global_position += up
	move_and_slide()
	var speed := Vector2(velocity.x,velocity.z).length()
	phase += speed*dt*2.6
	rig.animate(speed,phase)

func snapshot() -> Array:
	return [id,callsign,position,yaw,pitch,velocity,wounds.hp,wounds.integrity.duplicate(),kit.slots.duplicate(),kit.rounds.duplicate(),kit.active,kit.reloading,kills,deaths,spawn_delay,generation,shield]

func receive(s: Array, local: bool):
	var teleport: bool = not has_snapshot or generation != s[15]
	has_snapshot = true
	goal_pos = s[2]
	remote_yaw = s[3]
	remote_speed = Vector2(s[5].x,s[5].z).length()
	if teleport:
		position = goal_pos
		yaw = remote_yaw
		rotation.y = yaw
	if not local or teleport:
		pitch = s[4]
	wounds.hp = s[6]
	wounds.integrity = s[7]
	kit.slots = s[8]
	kit.rounds = s[9]
	kit.active = s[10]
	kit.reloading = s[11]
	kills = s[12]
	deaths = s[13]
	spawn_delay = s[14]
	generation = s[15]
	shield = s[16]
	refresh()

func smooth(dt: float, local: bool):
	position = position.lerp(goal_pos,1-exp(-24*dt))
	if not local:
		yaw = lerp_angle(yaw,remote_yaw,1-exp(-20*dt))
		phase += remote_speed*dt*2.6
		rig.animate(remote_speed,phase)
	rotation.y = yaw
