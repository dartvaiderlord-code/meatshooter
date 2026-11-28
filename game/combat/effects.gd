class_name ImpactEffects extends Node3D

const BLOOD := Color("#9c3440")
var sound_players: Array[AudioStreamPlayer3D] = []
var next_sound := 0
var remnants: Array[Node3D] = []

func remember(node: Node3D):
	remnants.append(node)
	if remnants.size() > 130:
		remnants.pop_front().queue_free()

func transient(node: Node, seconds: float):
	var timer := Timer.new()
	node.add_child(timer)
	timer.one_shot = true
	timer.timeout.connect(node.queue_free)
	timer.start(seconds)

func audio(pos: Vector3, sound: AudioStream):
	if AudioServer.get_driver_name() == "Dummy":
		return
	var player: AudioStreamPlayer3D
	if sound_players.size() < 20:
		player = AudioStreamPlayer3D.new()
		player.unit_size = 8
		player.max_distance = 55
		player.volume_db = -9
		add_child(player)
		sound_players.append(player)
	else:
		player = sound_players[next_sound]
		next_sound = (next_sound+1) % sound_players.size()
		player.stop()
	player.position = pos
	player.stream = sound
	player.play()

func _exit_tree():
	for player in sound_players:
		player.stop()
		player.stream = null

func shot(start: Vector3, end: Vector3, normal: Vector3, spec: WeaponSpec, hit: bool):
	audio(start,spec.sound)
	var delta_pos := end-start
	if delta_pos.length() > 0.1:
		var trace := Forms.box(self,(start+end)/2,Vector3(0.025,0.025,delta_pos.length()),Color("#ffe49c"))
		trace.look_at(end,Vector3.RIGHT if absf(delta_pos.normalized().y)>0.99 else Vector3.UP)
		transient(trace,0.045)
	if normal.length() > 0.5:
		if not hit:
			mark(end,normal,Color("#534c41"),0.06)
		else:
			var world := get_world_3d().direct_space_state
			var ground := world.intersect_ray(PhysicsRayQueryParameters3D.create(end+Vector3.UP*0.05,end+Vector3.DOWN*4,1))
			if ground:
				mark(ground.position,ground.normal,BLOOD,randf_range(0.16,0.30))
			for i in 4:
				var drop := Forms.drum(self,end,0.035,0.05,0.09,BLOOD,5)
				var tween := drop.create_tween()
				tween.tween_property(drop,"position",end+Vector3(randf_range(-0.6,0.6),randf_range(-0.25,0.4),randf_range(-0.6,0.6)),0.2)
				tween.tween_callback(drop.queue_free)

func mark(pos: Vector3, n: Vector3, color: Color, radius: float):
	var tile := Forms.drum(self,pos+n*0.012,radius,radius,0.016,color,7)
	tile.quaternion = Quaternion(Vector3.UP,n.normalized())
	remember(tile)

func detach(actor: Fighter, part: String, pose: Transform3D, impulse: Vector3):
	var debris := RigidBody3D.new()
	debris.collision_layer = 0
	debris.collision_mask = 1
	debris.continuous_cd = true
	add_child(debris)
	debris.global_transform = pose
	var skin := actor.rig.skins[part].duplicate() as Node3D
	debris.add_child(skin)
	skin.visible = true
	var size: Vector3 = FighterRig.PARTS[part][1]
	Forms.drum(debris,Vector3.UP*size.y*0.47, size.x*0.35,size.x*0.31,0.04,BLOOD,7)
	var collider := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	collider.shape = bounds
	debris.add_child(collider)
	debris.linear_velocity = impulse
	debris.angular_velocity = Vector3(3.2,1.8,-2.5)
	remember(debris)
