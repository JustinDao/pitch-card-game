class_name DuelNetwork
extends Node

signal room_joined(room_code: String, seat: int, peer_count: int)
signal peer_joined
signal peer_left
signal match_start_received(config: Dictionary)
signal remote_action_received(op: String, payload: Dictionary)
signal network_error(message: String)

const NET_SETTINGS_PATH: String = "user://net_settings.json"
const DEFAULT_RELAY_URL: String = "ws://127.0.0.1:8787"
const CODE_ALPHABET: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

static var relay_base_url: String = DEFAULT_RELAY_URL
static var _settings_loaded: bool = false

var peer: WebSocketPeer = null
var local_relay: LocalRelayServer = null
var active_room_code: String = ""
var local_seat: int = -1 # 0 = Host, 1 = Guest
var connected_to_room: bool = false
var _local_hero_id: StringName = &"sera"
var _local_deck_ids: Array[StringName] = []
var _was_open: bool = false
var _sent_join: bool = false
var _sent_deck_ready: bool = false


func _ready() -> void:
	ensure_settings_loaded()


static func ensure_settings_loaded() -> void:
	if _settings_loaded:
		return
	_settings_loaded = true
	var abs_p: String = ProjectSettings.globalize_path(NET_SETTINGS_PATH)
	if not FileAccess.file_exists(abs_p):
		return
	var raw: String = FileAccess.get_file_as_string(abs_p)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var u: String = String((parsed as Dictionary).get("relay_url", DEFAULT_RELAY_URL)).strip_edges()
		if not u.is_empty():
			relay_base_url = u


static func set_relay_url(url: String) -> void:
	var clean: String = url.strip_edges().trim_suffix("/")
	if clean.is_empty():
		clean = DEFAULT_RELAY_URL
	relay_base_url = clean
	_settings_loaded = true
	if DisplayServer.get_name() == "headless":
		return
	var abs_p: String = ProjectSettings.globalize_path(NET_SETTINGS_PATH)
	var f: FileAccess = FileAccess.open(abs_p, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"relay_url": relay_base_url}, "\t"))
		f.close()


static func generate_room_code() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var code: String = ""
	for _i: int in range(4):
		code += CODE_ALPHABET[rng.randi_range(0, CODE_ALPHABET.length() - 1)]
	return code


func connect_to_room(room_code: String, hero_id: StringName, card_ids: Array[StringName]) -> Error:
	disconnect_room()
	ensure_settings_loaded()
	var clean_code: String = room_code.strip_edges().to_upper()
	if clean_code.length() != 4:
		network_error.emit("Room code must be 4 characters.")
		return ERR_INVALID_PARAMETER

	active_room_code = clean_code
	_local_hero_id = hero_id
	_local_deck_ids = card_ids.duplicate()
	local_seat = -1
	connected_to_room = false
	_was_open = false
	_sent_join = false
	_sent_deck_ready = false

	_maybe_start_embedded_relay(relay_base_url)

	peer = WebSocketPeer.new()
	var url: String = "%s/room/%s" % [relay_base_url.trim_suffix("/"), clean_code]
	var err: Error = peer.connect_to_url(url)
	if err != OK:
		peer = null
		network_error.emit("Could not connect to relay (%s)." % url)
	return err


func _maybe_start_embedded_relay(base_url: String) -> void:
	var low: String = base_url.strip_edges().to_lower()
	if not (low.begins_with("ws://127.0.0.1") or low.begins_with("ws://localhost")):
		return
	var port: int = 8787
	var after_scheme: String = low.substr(5)
	var slash_idx: int = after_scheme.find("/")
	var host_port: String = after_scheme if slash_idx < 0 else after_scheme.substr(0, slash_idx)
	var colon_idx: int = host_port.find(":")
	if colon_idx >= 0:
		var p_str: String = host_port.substr(colon_idx + 1)
		if p_str.is_valid_int():
			port = clampi(int(p_str), 1024, 65535)
	if local_relay == null:
		local_relay = LocalRelayServer.new()
		add_child(local_relay)
	local_relay.ensure_listening(port)


func disconnect_room() -> void:
	if peer != null:
		peer.close(1000, "Client left")
		peer = null
	active_room_code = ""
	local_seat = -1
	connected_to_room = false
	_was_open = false
	_sent_join = false
	_sent_deck_ready = false


func is_online() -> bool:
	return peer != null and connected_to_room and local_seat >= 0


func send_action(op: String, payload: Dictionary = {}) -> void:
	if not is_online():
		return
	_send_json({"type": "action", "op": op, "payload": payload})


func _process(_delta: float) -> void:
	if peer == null:
		return
	peer.poll()
	var st: int = peer.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN or st == WebSocketPeer.STATE_CLOSING:
		_was_open = true
		if st == WebSocketPeer.STATE_OPEN and not _sent_join and not active_room_code.is_empty():
			_sent_join = true
			_send_json({"type": "join", "room": active_room_code})
		while peer != null and peer.get_available_packet_count() > 0:
			var raw: String = peer.get_packet().get_string_from_utf8()
			_handle_packet(raw)
	elif st == WebSocketPeer.STATE_CLOSED:
		var was_connected: bool = connected_to_room
		var opened: bool = _was_open
		peer = null
		connected_to_room = false
		_was_open = false
		if was_connected:
			peer_left.emit()
		elif not opened:
			network_error.emit("Relay unreachable (%s). Start relay/local_relay.py or set Relay URL." % relay_base_url)


func _send_json(obj: Dictionary) -> void:
	if peer == null or peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	peer.send_text(JSON.stringify(obj))


func _send_deck_ready() -> void:
	if _sent_deck_ready:
		return
	_sent_deck_ready = true
	var str_ids: Array[String] = []
	for cid: StringName in _local_deck_ids:
		str_ids.append(String(cid))
	_send_json({
		"type": "deck_ready",
		"hero_id": String(_local_hero_id),
		"card_ids": str_ids,
	})


func _handle_packet(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed as Dictionary
	var mtype: String = String(msg.get("type", ""))
	match mtype:
		"error":
			network_error.emit(String(msg.get("message", "Relay error.")))
			disconnect_room()
		"joined":
			connected_to_room = true
			local_seat = int(msg.get("seat", 0))
			var peer_cnt: int = int(msg.get("peers", 1))
			room_joined.emit(String(msg.get("room", active_room_code)), local_seat, peer_cnt)
			if local_seat == 1 and peer_cnt >= 2:
				_send_deck_ready()
		"peer_joined":
			peer_joined.emit()
			if local_seat == 1:
				_send_deck_ready()
		"peer_left":
			peer_left.emit()
		"deck_ready":
			if local_seat == 0:
				var rng := RandomNumberGenerator.new()
				rng.randomize()
				var seed_val: int = rng.randi_range(1000, 999999)
				var start_idx: int = rng.randi_range(0, 1)
				var p0_str: Array[String] = []
				for cid: StringName in _local_deck_ids:
					p0_str.append(String(cid))
				var cfg: Dictionary = {
					"seed": seed_val,
					"starting_player": start_idx,
					"p0_hero": String(_local_hero_id),
					"p0_deck": p0_str,
					"p1_hero": String(msg.get("hero_id", "kade")),
					"p1_deck": msg.get("card_ids", []),
				}
				_send_json({"type": "start_match", "config": cfg})
				match_start_received.emit(cfg)
		"start_match":
			var cfg: Dictionary = msg.get("config", {}) as Dictionary
			if not cfg.is_empty():
				match_start_received.emit(cfg)
		"action":
			var op: String = String(msg.get("op", ""))
			var payload: Dictionary = msg.get("payload", {}) as Dictionary
			if not op.is_empty():
				remote_action_received.emit(op, payload)
