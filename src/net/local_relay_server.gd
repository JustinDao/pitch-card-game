class_name LocalRelayServer
extends Node

var tcp_server: TCPServer = TCPServer.new()
var listening_port: int = -1
var pending_peers: Array[WebSocketPeer] = []
var closing_peers: Array[Dictionary] = [] # {peer: WebSocketPeer, frames: int}
var rooms: Dictionary = {} # room_code: String -> Array[Dictionary] ({peer, seat})


func ensure_listening(port: int) -> bool:
	if tcp_server.is_listening() and listening_port == port:
		return true
	if tcp_server.is_listening():
		tcp_server.stop()
		listening_port = -1
	var err: Error = tcp_server.listen(port, "0.0.0.0")
	if err == OK:
		listening_port = port
		return true
	if err == ERR_ALREADY_IN_USE:
		# Another game window or external relay is already listening on this port.
		return true
	return false


func stop_relay() -> void:
	for ws: WebSocketPeer in pending_peers:
		ws.close(1001, "Relay shutting down")
	pending_peers.clear()
	for c_entry: Dictionary in closing_peers:
		var cws: WebSocketPeer = c_entry.get("peer", null) as WebSocketPeer
		if cws != null:
			cws.close(1001, "Relay shutting down")
	closing_peers.clear()
	for code: Variant in rooms.keys():
		var entries: Array = rooms[code] as Array
		for entry: Variant in entries:
			var ws: WebSocketPeer = (entry as Dictionary).get("peer", null) as WebSocketPeer
			if ws != null:
				ws.close(1001, "Relay shutting down")
	rooms.clear()
	if tcp_server.is_listening():
		tcp_server.stop()
	listening_port = -1


func _exit_tree() -> void:
	stop_relay()


func _process(_delta: float) -> void:
	if not tcp_server.is_listening():
		return

	while tcp_server.is_connection_available():
		var tcp: StreamPeerTCP = tcp_server.take_connection()
		if tcp != null:
			var ws := WebSocketPeer.new()
			if ws.accept_stream(tcp) == OK:
				pending_peers.append(ws)

	# 1. Poll pending peers waiting for their initial {"type": "join", "room": "XXXX"} packet
	var i: int = pending_peers.size() - 1
	while i >= 0:
		var ws: WebSocketPeer = pending_peers[i]
		ws.poll()
		var st: int = ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			var moved: bool = false
			while ws.get_available_packet_count() > 0:
				var raw: String = ws.get_packet().get_string_from_utf8()
				var parsed: Variant = JSON.parse_string(raw)
				if parsed is Dictionary:
					var msg: Dictionary = parsed as Dictionary
					if String(msg.get("type", "")) == "join":
						var code: String = String(msg.get("room", "")).strip_edges().to_upper()
						pending_peers.remove_at(i)
						_handle_join(ws, code)
						moved = true
						break
			if moved:
				i -= 1
				continue
		elif st == WebSocketPeer.STATE_CLOSED:
			pending_peers.remove_at(i)
		i -= 1

	# 2. Poll peers that are being gracefully closed after an error frame
	var c_idx: int = closing_peers.size() - 1
	while c_idx >= 0:
		var c_entry: Dictionary = closing_peers[c_idx]
		var cws: WebSocketPeer = c_entry["peer"] as WebSocketPeer
		cws.poll()
		var rem_f: int = int(c_entry["frames"]) - 1
		c_entry["frames"] = rem_f
		if rem_f == 0 and cws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			cws.close(1008, "Rejected")
		if cws.get_ready_state() == WebSocketPeer.STATE_CLOSED or rem_f < -30:
			closing_peers.remove_at(c_idx)
		c_idx -= 1

	# 3. Poll active room peers and relay messages
	var empty_rooms: Array[String] = []
	for code_v: Variant in rooms.keys():
		var code: String = String(code_v)
		var entries: Array = rooms[code] as Array
		var departed_indices: Array[int] = []
		for idx: int in range(entries.size()):
			var entry: Dictionary = entries[idx] as Dictionary
			var ws: WebSocketPeer = entry["peer"] as WebSocketPeer
			ws.poll()
			var st: int = ws.get_ready_state()
			if st == WebSocketPeer.STATE_OPEN:
				while ws.get_available_packet_count() > 0:
					var raw: String = ws.get_packet().get_string_from_utf8()
					for o_idx: int in range(entries.size()):
						if o_idx == idx:
							continue
						var other_ws: WebSocketPeer = (entries[o_idx] as Dictionary)["peer"] as WebSocketPeer
						if other_ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
							other_ws.send_text(raw)
			elif st == WebSocketPeer.STATE_CLOSED:
				departed_indices.append(idx)

		if not departed_indices.is_empty():
			departed_indices.reverse()
			for d_idx: int in departed_indices:
				entries.remove_at(d_idx)
			for rem: Variant in entries:
				var rem_ws: WebSocketPeer = (rem as Dictionary)["peer"] as WebSocketPeer
				if rem_ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
					rem_ws.send_text(JSON.stringify({"type": "peer_left", "room": code}))
			if entries.is_empty():
				empty_rooms.append(code)

	for ec: String in empty_rooms:
		rooms.erase(ec)


func _handle_join(ws: WebSocketPeer, code: String) -> void:
	if code.length() != 4:
		ws.send_text(JSON.stringify({"type": "error", "code": "bad_room", "message": "Room code must be 4 characters."}))
		closing_peers.append({"peer": ws, "frames": 6})
		return

	if not rooms.has(code):
		rooms[code] = []
	var entries: Array = rooms[code] as Array
	if entries.size() >= 2:
		ws.send_text(JSON.stringify({"type": "error", "code": "room_full", "message": "Room is full."}))
		closing_peers.append({"peer": ws, "frames": 6})
		return

	var seat_0_used: bool = false
	for e: Variant in entries:
		if int((e as Dictionary).get("seat", -1)) == 0:
			seat_0_used = true
			break
	var seat: int = 1 if seat_0_used else 0
	entries.append({"peer": ws, "seat": seat})

	ws.send_text(JSON.stringify({
		"type": "joined",
		"room": code,
		"seat": seat,
		"peers": entries.size(),
	}))
	for e: Variant in entries:
		var other_ws: WebSocketPeer = (e as Dictionary)["peer"] as WebSocketPeer
		if other_ws != ws and other_ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			other_ws.send_text(JSON.stringify({
				"type": "peer_joined",
				"room": code,
				"peers": entries.size(),
			}))
