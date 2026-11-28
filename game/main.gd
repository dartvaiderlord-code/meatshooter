extends Node3D

const BOT_NAMES = ["Клин","Оксид","Заклёпка","Шлак","Латунь","Сплав"]
var match_rules := Deathmatch.new()
var session := LanSession.new()
var camera := FirstPersonView.new()
var ui := GameInterface.new()
var arena: FoundryArena
var effects := ImpactEffects.new()
var fighters := {}
var brains := {}
var inputs := {}
var local_id := 1
var mode := "menu"
var clock := 0.0
var net_accum := 0.0
var input_accum := 0.0
var selected := [0,1]
var map_path := ""
var connecting_for := 0.0
var headless := DisplayServer.get_name()=="headless"

func _ready():
	setup_lights()
	new_world(null)
	add_child(camera)
	camera.current = true
	camera.preview(0)
	session.name = "LAN"
	add_child(session)
	session.linked.connect(on_linked)
	session.failure.connect(func(reason): call_deferred("back_to_menu",reason))
	session.peer_left.connect(remove_fighter)
	session.hello_received.connect(admit)
	session.command_received.connect(receive_input)
	session.action_received.connect(action)
	session.state_received.connect(receive_state)
	session.effect_received.connect(show_effect)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(ui)
	ui.play.connect(start)
	ui.leave.connect(back_to_menu)
	ui.resume_game.connect(toggle_menu)
	ui.rules = match_rules
	ui.roster = fighters
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var pieces := arg.trim_prefix("--").split("=",true,1)
		args[pieces[0]] = pieces[1] if pieces.size()>1 else ""
	if args.has("host") or args.has("join") or args.has("solo"):
		var m := "host" if args.has("host") else ("join" if args.has("join") else "solo")
		start.call_deferred(m,args.get("join","127.0.0.1"),int(args.get("bots","4")),0,1,args.get("map",""))

func setup_lights():
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#58959d")
	sky_mat.sky_horizon_color = Color("#e2d3af")
	sky_mat.ground_horizon_color = Color("#d3c6a6")
	sky_mat.ground_bottom_color = Color("#8c816c")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e1e6df")
	env.ambient_light_energy = 0.66
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = env
	add_child(atmosphere)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-32,0)
	sun.light_color = Color("#fff0ce")
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 85
	add_child(sun)

func new_world(source: SourceMap):
	if arena:
		remove_child(arena)
		arena.queue_free()
	if effects.is_inside_tree():
		remove_child(effects)
		effects.queue_free()
		effects = ImpactEffects.new()
	add_child(effects)
	arena = FoundryArena.new()
	add_child(arena)
	arena.build(source)

func start(kind: String, address: String, bot_count: int, first: int, second: int, path: String):
	if mode != "menu":
		return
	ui.message.text = ""
	if path != map_path:
		var src: SourceMap
		if not path.is_empty():
			src = SourceMap.new()
			if not src.load_file(path):
				ui.message.text = "Ошибка карты. "+src.error
				return
		new_world(src)
		map_path = path
	selected = [first,second]
	mode = kind
	match_rules.reset()
	if kind == "join":
		if not address.is_valid_ip_address() or session.join(address) != OK:
			back_to_menu("Введите доступный IP-адрес хоста.")
			return
		ui.connecting = true
		ui.message.text = "Подключение к "+address+"…    Esc — отмена"
		connecting_for = 0
		return
	if kind == "host" and session.open_host() != OK:
		back_to_menu("Не удалось открыть UDP 27940. Возможно, порт уже занят.")
		return
	local_id = 1
	add_fighter(1,"Игрок 1",first,second)
	for i in clampi(bot_count,0,6):
		brains[-i-1] = BotBrain.new()
		add_fighter(-i-1,BOT_NAMES[i],i%2,1)
	begin_play()
	print("MATCH_STARTED ",mode," fighters=",fighters.size()," arena=",arena.arena_title)

func begin_play():
	ui.actor = fighters[local_id]
	ui.arena_name = arena.arena_title
	ui.actor.rig.local_view = true
	ui.actor.refresh()
	ui.set_live(true)
	ui.match_info.text = arena.arena_title
	if mode == "host":
		var addresses := Array(IP.get_local_addresses()).filter(func(ip): return ip.contains(".") and not ip.begins_with("127."))
		ui.match_info.text += "\nLAN  ·  "+", ".join(addresses)+"  /  UDP 27940"
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func on_linked():
	if mode == "join":
		local_id = multiplayer.get_unique_id()
		session.hello.rpc_id(1,selected[0],selected[1],arena.fingerprint)

func admit(id: int, first: int, second: int, fingerprint: String):
	if fighters.has(id):
		return
	if fingerprint != arena.fingerprint:
		session.reject.rpc_id(id,"Карта отличается от карты хоста. Выберите ту же арену.")
		return
	add_fighter(id,"Игрок "+str(id).right(4),first,second)
	print("LAN_ADMITTED ",id)

func add_fighter(id: int, title: String, first: int, second: int) -> Fighter:
	var f := Fighter.new()
	add_child(f)
	f.setup(id,title,first,second)
	fighters[id] = f
	respawn(f)
	return f

func respawn(f: Fighter):
	var occupied := []
	for other: Fighter in fighters.values():
		if other != f and other.wounds.hp>0:
			occupied.append(other.position)
	var p := arena.spawn_point(occupied)
	var center := Vector3.ZERO
	for spot in arena.spawns:
		center += spot
	center /= arena.spawns.size()
	var dir := p.direction_to(center)
	f.revive(p,atan2(-dir.x,-dir.z))
	inputs.erase(f.id)

func remove_fighter(id: int):
	if fighters.has(id):
		var f: Fighter = fighters[id]
		fighters.erase(id)
		f.queue_free()
	inputs.erase(id)
	brains.erase(id)

func back_to_menu(reason := ""):
	mode = "menu"
	session.close()
	for id in fighters.keys():
		remove_fighter(id)
	local_id = 1
	camera.reset_item()
	if map_path != "":
		map_path = ""
	new_world(null)
	ui.actor = null
	ui.set_live(false)
	ui.message.text = reason
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func toggle_menu():
	ui.overlay.visible = not ui.overlay.visible
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if ui.overlay.visible else Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if ui.connecting:
			back_to_menu()
		elif ui.live:
			toggle_menu()
		return
	if not ui.live or ui.overlay.visible or not fighters.has(local_id):
		return
	var f: Fighter = fighters[local_id]
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		f.yaw = wrapf(f.yaw-event.relative.x*0.0022,-PI,PI)
		f.pitch = clampf(f.pitch-event.relative.y*0.0022,-1.48,1.48)
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = {KEY_1:0,KEY_2:1,KEY_R:2,KEY_SPACE:3}.get(event.physical_keycode,-1)
		if code >= 0:
			if mode == "join":
				session.action_event.rpc_id(1,code)
			else:
				action(local_id,code)

func action(id: int, value: int):
	var f: Fighter = fighters.get(id)
	if not f or f.wounds.hp <= 0 or match_rules.winner != "":
		return
	match value:
		0,1:
			f.kit.select(value,f.wounds.hands())
			f.refresh()
		2: f.kit.reload()
		3:
			if not inputs.has(id):
				inputs[id] = {}
			inputs[id]["jump"] = true

func controls() -> Dictionary:
	if ui.overlay.visible or not ui.live:
		return {"axis":Vector2.ZERO,"fire":false,"sprint":false}
	return {"axis":Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).limit_length(1),
		"fire":Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),"sprint":Input.is_key_pressed(KEY_SHIFT)}

func receive_input(id: int, axis: Vector2, aim: Vector2, flags: int):
	var f: Fighter = fighters.get(id)
	if not f:
		return
	f.yaw = wrapf(aim.x,-PI,PI)
	f.pitch = clampf(aim.y,-1.48,1.48)
	inputs[id] = {"axis":axis,"fire":bool(flags&1),"sprint":bool(flags&2),"at":clock,"jump":inputs.get(id,{}).get("jump",false)}

func _physics_process(dt: float):
	clock += dt
	if mode == "menu":
		camera.preview(clock)
		return
	if mode == "join":
		if not ui.live:
			connecting_for += dt
			if connecting_for > 10:
				back_to_menu("Истекло время подключения.")
			return
		client_tick(dt)
	else:
		host_tick(dt)
	if fighters.has(local_id):
		camera.follow(fighters[local_id],dt,clock)

func client_tick(dt: float):
	for f: Fighter in fighters.values():
		f.smooth(dt,f.id==local_id)
	input_accum += dt
	if input_accum >= 1.0/40:
		input_accum = 0
		var ctl := controls()
		var f: Fighter = fighters[local_id]
		session.input_frame.rpc_id(1,ctl.axis,Vector2(f.yaw,f.pitch),int(ctl.fire)+2*int(ctl.sprint))

func host_tick(dt: float):
	if match_rules.tick(dt,fighters):
		match_rules.reset()
		for f: Fighter in fighters.values():
			f.kills = 0
			f.deaths = 0
			respawn(f)
	if match_rules.winner == "":
		for f: Fighter in fighters.values():
			step_actor(f,dt)
	if mode == "host":
		net_accum += dt
		if net_accum >= 0.05:
			net_accum = 0
			var states := []
			for f: Fighter in fighters.values():
				states.append(f.snapshot())
			var packet := [match_rules.remaining,match_rules.winner,states]
			for id in fighters:
				if id > 1:
					session.state_frame.rpc_id(id,packet)

func step_actor(f: Fighter, dt: float):
	if f.wounds.hp <= 0:
		f.spawn_delay -= dt
		if f.spawn_delay <= 0:
			respawn(f)
		return
	var cmd: Dictionary
	if f.id < 0:
		cmd = brains[f.id].update(f,fighters,arena,dt)
	elif f.id == local_id:
		cmd = controls()
	else:
		cmd = inputs.get(f.id,{})
		if clock-float(cmd.get("at",-10.0)) > 0.4:
			cmd = {}
	var jump: bool = inputs.get(f.id,{}).get("jump",false)
	if inputs.has(f.id):
		inputs[f.id].erase("jump")
	f.shield = maxf(0,f.shield-dt)
	f.kit.tick(dt)
	f.walk(cmd.get("axis",Vector2.ZERO),cmd.get("sprint",false),jump,dt)
	if f.position.y < -80:
		f.deaths += 1
		respawn(f)
	if cmd.get("fire",false):
		var event := Ballistics.fire(f,fighters)
		if not event.is_empty():
			publish_effect(event)

func publish_effect(event: Array):
	show_effect(event)
	if mode == "host":
		for id in fighters:
			if id > 1:
				session.effect.rpc_id(id,event)

func show_effect(event: Array):
	if not ui.live:
		return
	effects.shot(event[2],event[3],event[4],Loadout.CATALOG[event[1]],event[5]!=0)
	if event[0] == local_id:
		camera.kick = 1
		if event[5]!=0:
			ui.hit_time = 0.20
	if event[5]==local_id:
		ui.hurt_time = 0.40
	var target: Fighter = fighters.get(event[5])
	if target:
		for piece in event[6]:
			effects.detach(target,piece[0],piece[1],piece[2])
		if event[7] and fighters.has(event[0]):
			ui.notice(fighters[event[0]].callsign+"  →  "+target.callsign)

func receive_state(packet: Array):
	if mode != "join":
		return
	match_rules.remaining = packet[0]
	match_rules.winner = packet[1]
	var seen := {}
	for s in packet[2]:
		var id: int = s[0]
		seen[id] = true
		var f: Fighter = fighters.get(id)
		if not f:
			f = add_fighter(id,s[1],s[8][0],s[8][1])
		f.receive(s,id==local_id)
	for id in fighters.keys():
		if not seen.has(id):
			remove_fighter(id)
	if not ui.live and fighters.has(local_id):
		begin_play()
		print("LAN_SYNCHRONIZED fighters=",fighters.size())
