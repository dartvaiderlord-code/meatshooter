class_name FirstPersonView extends Camera3D

var mount := Node3D.new()
var item: Node3D
var shown := -2
var kick := 0.0

func _ready():
	near = 0.035
	fov = 76
	add_child(mount)

func reset_item():
	shown = -2
	if item:
		item.hide()
	kick = 0

func follow(f: Fighter, dt: float, clock: float):
	position = f.eyes()
	rotation = Vector3(f.pitch,f.yaw,0)
	var index: int = f.kit.slots[f.kit.active] if f.kit.active >= 0 and f.wounds.hp>0 else -1
	if index != shown:
		shown = index
		if item:
			item.queue_free()
			item = null
		if shown >= 0:
			item = Loadout.CATALOG[shown].model.instantiate()
			mount.add_child(item)
			item.rotation.y = PI
			item.scale = Vector3.ONE*0.22
			Forms.box(item,Vector3(0,-0.15,-0.13),Vector3(0.42,0.45,0.52),FighterRig.JOINT)
	kick = move_toward(kick,0,dt*6)
	var walk_speed := f.remote_speed if f.has_snapshot else Vector2(f.velocity.x,f.velocity.z).length()
	var bob := minf(walk_speed,7)*0.0017
	var lowering := 0.0
	if f.kit.reloading > 0 and f.kit.weapon():
		lowering = sin(PI*clampf(f.kit.reloading/f.kit.weapon().reload_time,0,1))
	var side := 1.0 if f.wounds.integrity.arm_r > 0 else -1.0
	mount.position = Vector3(side*0.235+sin(clock*9)*bob,-0.245+cos(clock*18)*bob-lowering*0.18,-0.5+kick*0.09)
	mount.rotation = Vector3(kick*0.15,-side*0.08,side*lowering*0.45)

func preview(clock: float):
	position = Vector3(18+sin(clock*0.055)*2,8.2,18)
	look_at(Vector3(-3,2.8,-6))
