extends SceneTree

# Launched once per process by lan.py. Exercise the same ENet RPCs as the game.
func _initialize():
	run.call_deferred()

func run():
	var game = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var host := OS.get_cmdline_user_args().has("--server-test")
	game.start("host" if host else "join","127.0.0.1",0,1,0,"")
	if host:
		var target: Fighter = game.fighters[1]
		target.revive(Vector3(5,0.02,12),0)
		game.session.hello_received.connect(func(id,_a,_b,_hash):
			game.fighters[id].revive(Vector3(5,0.02,18),0))
		print("TEST_HOST_LISTENING")
		for i in 900:
			await physics_frame
			if target.deaths>0:
				print("TEST_HOST_FRAG")
				await create_timer(1.0).timeout
				quit(0)
				return
	else:
		for i in 600:
			await physics_frame
			if game.ui.live:
				break
		if game.ui.live:
			var shooter: Fighter = game.fighters[game.local_id]
			var target: Fighter = game.fighters[1]
			# Walk through the normal input pipeline before shooting.
			var key := InputEventKey.new()
			key.physical_keycode = KEY_W
			key.pressed = true
			Input.parse_input_event(key)
			var original := shooter.position
			await create_timer(0.45).timeout
			key.pressed = false
			Input.parse_input_event(key)
			if original.distance_to(shooter.position)<0.3:
				printerr("No host-authoritative movement")
				quit(1)
				return
			# Host puts the joining peer on a clear sightline after admission.
			var button := InputEventMouseButton.new()
			button.button_index = MOUSE_BUTTON_LEFT
			button.pressed = true
			Input.parse_input_event(button)
			for i in 360:
				await physics_frame
				var dir := shooter.eyes().direction_to(target.eyes())
				shooter.yaw = atan2(-dir.x,-dir.z)
				shooter.pitch = asin(dir.y)
				if shooter.kills == 1 and target.deaths == 1:
					print("TEST_CLIENT_MOVEMENT_FRAG_SYNC")
					quit(0)
					return
	printerr("LAN integration timed out")
	quit(1)
