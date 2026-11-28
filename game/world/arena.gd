class_name FoundryArena extends Node3D

const SAND := Color("#99856b")
const STEEL := Color("#354e50")
const RUST := Color("#bc6446")
const LIGHT := Color("#cbbc9c")
const DARK := Color("#283e40")
const GOLD := Color("#ffb847")
var spawns: Array[Vector3] = []
var arena_title := "ЛИТЕЙНЫЙ ДВОР"
var fingerprint := "foundry-v1"
var nav := NavigationRegion3D.new()

func build(source: SourceMap = null):
	add_child(nav)
	if source:
		arena_title = source.title
		fingerprint = source.fingerprint
		spawns = source.spawns
		source.build(nav)
	else:
		yard()
	var bake := NavigationMesh.new()
	bake.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	bake.geometry_collision_mask = 1
	bake.cell_size = 0.25
	bake.cell_height = 0.125
	bake.agent_radius = 0.5
	bake.agent_height = 1.875
	bake.agent_max_climb = 0.375
	nav.navigation_mesh = bake
	nav.bake_navigation_mesh(false)

func wall(pos: Vector3, size: Vector3, color: Color):
	return Forms.solid(nav, pos, size, color)

func stamp(parent: Node3D, value: String, pos: Vector3, size: float, angle := 0.0):
	var label := Label3D.new()
	label.text = value
	label.font_size = 96
	label.pixel_size = size / 96.0
	label.modulate = LIGHT
	label.outline_size = 0
	label.double_sided = false
	parent.add_child(label)
	label.position = pos
	label.rotation.y = angle

func container(pos: Vector3, length: float, angle: float, color: Color, mark: String):
	var shell: StaticBody3D = wall(pos+Vector3.UP*1.45, Vector3(length,2.9,3.2), color)
	shell.rotation.y = angle
	for side in [-1,1]:
		for i in int(length*1.7):
			Forms.box(shell, Vector3(-length/2+0.25+i*0.58,0,side*1.61),Vector3(0.09,2.65,0.08),color.darkened(0.12))
		Forms.box(shell,Vector3(0,1.38,side*1.64),Vector3(length,0.13,0.12),DARK)
	stamp(shell,mark,Vector3(-length*0.22,0.15,1.68),0.85)
	for x in [-1,1]:
		Forms.box(shell,Vector3(x*(length/2-0.16),0,1.65),Vector3(0.22,2.8,0.11),DARK)

func yard():
	wall(Vector3(0,-0.5,0),Vector3(50,1,42),SAND)
	for side in [-1,1]:
		wall(Vector3(side*25,2.8,0),Vector3(1,5.6,43),STEEL)
		wall(Vector3(0,2.8,side*21),Vector3(51,5.6,1),STEEL)
		for x in range(-24,25,6):
			Forms.box(self,Vector3(x,2.8,side*20.45),Vector3(0.45,5.6,0.22),DARK)
		for z in range(-18,20,6):
			Forms.box(self,Vector3(side*24.45,2.8,z),Vector3(0.22,5.6,0.45),DARK)
	container(Vector3(-10,0,-6),9,0.0,RUST,"A1")
	container(Vector3(10,0,6),9,PI,RUST,"B2")
	container(Vector3(-11,0,8),6,PI/2,STEEL,"C3")
	container(Vector3(12,0,-8),7,-PI/2,STEEL,"D4")
	wall(Vector3(0,0.8,0),Vector3(6,1.6,3),LIGHT)
	for side in [-1,1]:
		wall(Vector3(side*4,3.2,0),Vector3(0.7,6.4,1),DARK)
		Forms.box(self,Vector3(side*4,1.3,0.52),Vector3(0.72,1.45,0.1),GOLD)
	wall(Vector3(0,6.3,0),Vector3(9.5,0.9,1.3),RUST)
	stamp(self,"SLAG  /  YARD",Vector3(0,6.3,0.67),0.52)
	for x in [-17,0,17]:
		for z in [-13,13]:
			var crate: StaticBody3D = wall(Vector3(x,0.79,z),Vector3(2.8,1.58,2.25),LIGHT)
			for offset in [-0.9,0.9]:
				Forms.box(crate,Vector3(offset,0,0),Vector3(0.13,1.61,2.28),DARK)
	for x in [-18,-11,17]:
		var high := 12.0 if x < 0 else 15.0
		Forms.drum(self,Vector3(x,high/2,-25),3,3,high,RUST if x==-11 else STEEL,12)
		Forms.drum(self,Vector3(x,high+0.8,-25),3.15,0.5,1.6,LIGHT,12)
		for y in [3.5,7.5,10.0]:
			Forms.drum(self,Vector3(x,y,-25),3.06,3.06,0.18,DARK,12)
	for x in [6,9]:
		Forms.drum(self,Vector3(x,10,-33),1,0.7,20,STEEL)
		for y in [16.5,18.5]:
			Forms.drum(self,Vector3(x,y,-33),0.81,0.77,0.85,LIGHT)
	for x in range(-23,23,4):
		Forms.box(self,Vector3(x,0.008,4.2),Vector3(2.3,0.014,0.10),LIGHT)
	detailing()
	stamp(self,"FOUNDRY   04",Vector3(4,3,-20.46),1.3)
	for p in [Vector2(-19,16),Vector2(19,-16),Vector2(18,16),Vector2(-18,-16),Vector2(0,17),Vector2(0,-17),Vector2(21,1),Vector2(-21,-1)]:
		spawns.append(Vector3(p.x,0.15,p.y))

func spawn_point(occupied: Array) -> Vector3:
	var best := spawns.pick_random() as Vector3
	var best_distance := -1.0
	for p in spawns:
		var nearest := 9999.0
		for other in occupied:
			nearest = minf(nearest,p.distance_squared_to(other))
		nearest += randf()*5
		if nearest > best_distance:
			best_distance = nearest
			best = p
	return best

func beam(a: Vector3, b: Vector3, width: float, color: Color):
	var bar := Forms.box(self,(a+b)/2,Vector3(width,width,a.distance_to(b)),color)
	bar.look_at(b,Vector3.RIGHT if absf(a.direction_to(b).y)>0.99 else Vector3.UP)

func detailing():
	# Expansion joints, drain grilles and inset warning paint.
	for z in range(-20,21,5):
		Forms.box(self,Vector3(0,0.002,z),Vector3(49,0.005,0.023),SAND.darkened(0.28))
	for x in range(-24,25,8):
		Forms.box(self,Vector3(x,0.002,0),Vector3(0.025,0.005,41),SAND.darkened(0.25))
	for x in [-19,19]:
		for z in [-7,7]:
			Forms.box(self,Vector3(x,0.013,z),Vector3(1.05,0.02,2.4),DARK)
			for i in 10:
				Forms.box(self,Vector3(x,0.026,z-1.09+i*0.24),Vector3(0.92,0.02,0.105),STEEL)
	for side in [-1,1]:
		for i in 8:
			var stripe := Forms.box(self,Vector3(side*(5+i*0.74),0.018,0),Vector3(0.29,0.01,1.3),GOLD)
			stripe.rotation.y = -0.52
	# Structural trusses and transfer pipes above the playable walls.
	for i in range(-3,4):
		var x := i*4.0
		beam(Vector3(x-2,7.1,-21),Vector3(x+2,9.3,-21),0.17,STEEL)
		beam(Vector3(x-2,9.3,-21),Vector3(x+2,7.1,-21),0.14,STEEL)
	for y in [7.05,9.35]:
		Forms.box(self,Vector3(0,y,-21),Vector3(28.5,0.20,0.62),DARK)
	for x in [-13,0,13]:
		Forms.box(self,Vector3(x,4.45,-21),Vector3(0.48,8.9,0.66),STEEL)
	for j in 2:
		var pipe := Forms.drum(self,Vector3(-25.4,5.9+j*0.73,0),0.31,0.31,39,RUST)
		pipe.rotation.x = PI/2
	for i in range(34):
		var angle := i*TAU/34
		var pos := Vector3(cos(angle)*85,-2.0,sin(angle)*85)
		var height := 9.0+5.6*sin(i*4.14)+3.2*cos(i*0.85)
		var hill := Forms.drum(self,pos,17,4,height,Color("#82968a").darkened(0.03*posmod(i,4)),5)
		hill.rotation.y = i*0.83
