class_name LanSession extends Node

signal hello_received(id: int, first: int, second: int, fingerprint: String)
signal state_received(packet: Array)
signal command_received(id: int, axis: Vector2, aim: Vector2, flags: int)
signal action_received(id: int, action: int)
signal effect_received(event: Array)
signal peer_left(id: int)
signal linked
signal failure(message: String)

const PORT := 27940
var peer: ENetMultiplayerPeer
var hosting := false

func _ready():
	multiplayer.connected_to_server.connect(func(): linked.emit())
	multiplayer.connection_failed.connect(func(): failure.emit("Хост не ответил. Проверьте IP и порт UDP 27940."))
	multiplayer.server_disconnected.connect(func(): failure.emit("Хост завершил матч."))
	multiplayer.peer_disconnected.connect(func(id): peer_left.emit(id))

func open_host() -> Error:
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT,8,3)
	if err == OK:
		hosting = true
		multiplayer.multiplayer_peer = peer
	return err

func join(address: String) -> Error:
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(address,PORT,3)
	if err == OK:
		multiplayer.multiplayer_peer = peer
	return err

func close():
	if peer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		peer.close()
		peer = null
	hosting = false

@rpc("any_peer","call_remote","reliable")
func hello(first: int, second: int, fingerprint: String):
	if hosting:
		hello_received.emit(multiplayer.get_remote_sender_id(),first,second,fingerprint)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func input_frame(axis: Vector2, aim: Vector2, flags: int):
	if hosting and axis.is_finite() and aim.is_finite():
		command_received.emit(multiplayer.get_remote_sender_id(),axis.limit_length(1),aim,flags)

@rpc("any_peer","call_remote","reliable")
func action_event(action: int):
	if hosting:
		action_received.emit(multiplayer.get_remote_sender_id(),action)

@rpc("authority","call_remote","unreliable_ordered",2)
func state_frame(packet: Array):
	state_received.emit(packet)

@rpc("authority","call_remote","reliable")
func effect(event: Array):
	effect_received.emit(event)

@rpc("authority","call_remote","reliable")
func reject(reason: String):
	failure.emit(reason)
