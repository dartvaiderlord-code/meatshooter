extends SceneTree

var failures := 0
var checks := 0

func _initialize():
	run.call_deferred()

func verify(condition: bool, label: String):
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ",label)

func frames(count: int):
	for _i in count:
		await physics_frame

func run():
	var game = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-map="):
			path = arg.trim_prefix("--test-map=")
	game.start("solo","",0,1,0,path)
	await frames(5)
	verify(game.ui.live,"main scene enters a match")
	verify(game.arena.nav.navigation_mesh.get_polygon_count()>0,"navigable arena")
	var world: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for p: Vector3 in game.arena.spawns:
		var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.2,p+Vector3.DOWN*4,1)
		verify(not world.intersect_ray(ray).is_empty(),"spawn has ground at "+str(p))
	var inv := Loadout.new()
	inv.reset(0,0)
	inv.restrict(1)
	verify(inv.active == -1 and not inv.fire(),"two long guns are unusable with one hand")
	inv.reset(2,1)
	verify(inv.fire() and not inv.fire(),"cadence enforced")
	inv.reload()
	inv.tick(2)
	verify(inv.rounds[0]==inv.weapon().magazine,"reload fills only current magazine")
	game.back_to_menu()
	game.start("solo","",0,1,0,"")
	var a: Fighter = game.fighters[1]
	var b: Fighter = game.add_fighter(42,"Target",0,1)
	a.revive(Vector3(5,0.04,17),0)
	b.revive(Vector3(5,0.04,12),0)
	await frames(90)
	var original_hp := b.wounds.hp
	for i in 2:
		aim(a,b,"arm_r")
		var shot := Ballistics.fire(a,game.fighters)
		verify(not shot.is_empty() and shot[5]==42,"ray hits arm")
		if not shot.is_empty():
			game.publish_effect(shot)
		if i==0:
			verify(b.wounds.integrity.arm_r==20 and b.wounds.hp<original_hp,"independent HP / integrity")
		await frames(26)
	verify(b.wounds.integrity.arm_r==0 and b.wounds.hp>0,"second Eagle shot detaches arm")
	verify(b.kit.active==1 and b.rig.zones.arm_r.collision_layer==0,"switch to sidearm and remove hitbox")
	verify(game.effects.remnants.any(func(node):return node is RigidBody3D),"detached body has physics")
	b.wounds.strike("leg_l",Loadout.CATALOG[1])
	b.wounds.strike("leg_l",Loadout.CATALOG[1])
	verify(is_equal_approx(b.wounds.speed(true),b.wounds.speed(false)),"leg loss prevents sprint")
	b.revive(Vector3(5,0.04,12),0)
	await frames(90)
	aim(a,b,"head")
	var fatal := Ballistics.fire(a,game.fighters)
	verify(not fatal.is_empty() and fatal[7] and a.kills==1 and b.deaths==1,"head hit awards a frag")
	await frames(185)
	verify(b.wounds.hp==100 and b.wounds.hands()==2,"timed respawn resets injuries")
	a.kills = Deathmatch.FRAGS
	await frames(2)
	verify(game.match_rules.winner==a.callsign,"frag limit ends round")
	await frames(485)
	verify(game.match_rules.winner=="" and a.kills==0,"new round clears scores")
	game.back_to_menu()
	seed(5150)
	game.start("solo","",4,0,1,path)
	await frames(1800)
	var frags := 0
	for fighter: Fighter in game.fighters.values():
		frags += fighter.kills
	verify(frags>0,"bots navigate, aim and score unassisted")
	print("PROTOTYPE_TEST checks=",checks," failures=",failures," bot_frags=",frags)
	game.queue_free()
	await frames(3)
	quit(int(failures>0))

func aim(shooter: Fighter, victim: Fighter, part: String):
	var dir := shooter.eyes().direction_to(victim.rig.zones[part].global_position)
	shooter.yaw = atan2(-dir.x,-dir.z)
	shooter.pitch = asin(dir.y)
