class_name FighterRig extends Node3D

const PARTS = {
	"torso":[Vector3(0,1.19,0),Vector3(0.53,0.64,0.35)],
	"head":[Vector3(0,1.72,-0.01),Vector3(0.35,0.40,0.35)],
	"arm_l":[Vector3(-0.37,1.18,-0.04),Vector3(0.21,0.62,0.25)],
	"arm_r":[Vector3(0.37,1.18,-0.04),Vector3(0.21,0.62,0.25)],
	"leg_l":[Vector3(-0.15,0.46,0),Vector3(0.25,0.90,0.30)],
	"leg_r":[Vector3(0.15,0.46,0),Vector3(0.25,0.90,0.30)]}
const BONE := Color("#ddd8bc")
const CLOTH := Color("#435251")
const JOINT := Color("#29383d")
const WOUND := Color("#9a2c34")
var zones := {}
var skins := {}
var caps := {}
var excluded: Array[RID] = []
var actor_id: int
var local_view := false
var held_model: Node3D
var held_id := -2

func build(id: int):
	actor_id = id
	var accent := Color.from_hsv(fposmod(absf(id)*0.139+0.01,1),0.56,0.94)
	for part in PARTS:
		var area := Area3D.new()
		add_child(area)
		area.position = PARTS[part][0]
		area.collision_layer = 4
		area.collision_mask = 0
		area.monitoring = false
		area.set_meta("part",part)
		area.set_meta("fighter",id)
		zones[part] = area
		excluded.append(area.get_rid())
		var bounds := BoxShape3D.new()
		bounds.size = PARTS[part][1]
		var collider := CollisionShape3D.new()
		collider.shape = bounds
		area.add_child(collider)
		var skin := Node3D.new()
		area.add_child(skin)
		skins[part] = skin
		dress(skin, part, accent)
		if part != "torso":
			var cap_pos: Vector3 = PARTS[part][0]
			if part == "head": cap_pos.y = 1.52
			elif part.begins_with("leg"): cap_pos.y = 0.88
			else: cap_pos = Vector3(signf(cap_pos.x)*0.265,1.37,0)
			caps[part] = Forms.drum(self,cap_pos,0.09,0.10,0.11,WOUND)

func dress(n: Node3D, part: String, accent: Color):
	match part:
		"head":
			Forms.drum(n,Vector3.ZERO,0.155,0.186,0.30,BONE)
			Forms.drum(n,Vector3(0,0.14,0),0.205,0.147,0.11,accent)
			Forms.box(n,Vector3(0,0.03,-0.154),Vector3(0.26,0.1,0.08),JOINT)
			Forms.box(n,Vector3(0,0.04,-0.199),Vector3(0.19,0.026,0.015),Color("#f6bf61"))
		"torso":
			var shell := Forms.drum(n,Vector3(0,0.02,0),0.24,0.32,0.54,CLOTH)
			shell.scale.z = 0.68
			Forms.box(n,Vector3(0,0.08,-0.14),Vector3(0.41,0.29,0.115),BONE)
			Forms.box(n,Vector3(-0.11,0.13,-0.203),Vector3(0.12,0.055,0.02),accent)
			Forms.box(n,Vector3(0,-0.22,0),Vector3(0.47,0.10,0.34),JOINT)
		_:
			if part.begins_with("arm"):
				Forms.drum(n,Vector3(0,0.16,0),0.10,0.15,0.28,accent)
				Forms.drum(n,Vector3(0,-0.075,0),0.10,0.113,0.20,BONE)
				Forms.box(n,Vector3(0,-0.24,-0.035),Vector3(0.17,0.16,0.22),JOINT)
			else:
				Forms.drum(n,Vector3(0,0.21,0),0.12,0.15,0.38,CLOTH)
				Forms.drum(n,Vector3(0,-0.13,0),0.105,0.135,0.35,BONE)
				Forms.box(n,Vector3(0,-0.36,-0.045),Vector3(0.235,0.17,0.34),JOINT)

func sync(wounds: Injury, weapon_id: int):
	for part in zones:
		var intact: bool = wounds.integrity[part] > 0
		zones[part].collision_layer = 4 if intact and wounds.hp > 0 else 0
		skins[part].visible = intact and wounds.hp > 0 and not local_view
		if caps.has(part):
			caps[part].visible = not intact and wounds.hp > 0 and not local_view
	if held_id != weapon_id:
		held_id = weapon_id
		if is_instance_valid(held_model):
			held_model.queue_free()
			held_model = null
		if weapon_id >= 0:
			held_model = Loadout.CATALOG[weapon_id].model.instantiate()
			add_child(held_model)
			held_model.scale = Vector3.ONE * 0.32
			held_model.rotation.y = PI
	if held_model:
		held_model.visible = not local_view and wounds.hp > 0
		held_model.position = Vector3(0.34 if wounds.integrity.arm_r > 0 else -0.34,1.02,-0.29)

func animate(speed: float, phase: float):
	for part in ["leg_l","leg_r","arm_l","arm_r"]:
		var angle := minf(0.38,speed*0.065)*sin(phase)
		zones[part].rotation.x = angle if part in ["leg_l","arm_r"] else -angle
