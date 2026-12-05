extends SceneTree

var passed: int = 0
var failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: %s" % msg)
		printerr("FAIL: %s" % msg)


func _initialize() -> void:
	call_deferred("_run")


func _pump_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _wait_until(pred: Callable, max_frames: int = 300) -> bool:
	for _i: int in range(max_frames):
		if bool(pred.call()):
			return true
		await process_frame
	return false


func _run() -> void:
	CardCatalog.ensure_initialized()
	DuelNetwork.set_relay_url("ws://127.0.0.1:18787")

	var host := DuelScreen.new()
	host.fast_ai = true
	var guest := DuelScreen.new()
	guest.fast_ai = true
	root.add_child(host)
	root.add_child(guest)
	await _pump_frames(4)

	var code: String = DuelNetwork.generate_room_code()
	_assert(code.length() == 4, "Generated room code should be 4 characters")

	var sera_deck: Array[StringName] = []
	for cid: Variant in (DeckStore.get_deck_by_id("preset_sera").get("card_ids", []) as Array):
		sera_deck.append(StringName(String(cid)))
	var kade_deck: Array[StringName] = []
	for cid: Variant in (DeckStore.get_deck_by_id("preset_kade").get("card_ids", []) as Array):
		kade_deck.append(StringName(String(cid)))

	# Host creates room, Guest joins room
	host._on_create_online_room_requested(code, &"sera", sera_deck)
	var host_joined: bool = await _wait_until(func() -> bool: return host.net_mgr.connected_to_room)
	_assert(host_joined, "Host connected to local WebSocket relay")
	_assert(host.net_mgr.local_seat == 0, "Host assigned Seat 0")

	guest._on_join_online_room_requested(code, &"kade", kade_deck)
	var both_started: bool = await _wait_until(func() -> bool:
		return host.is_online_match and guest.is_online_match and host.engine.players.size() == 2 and guest.engine.players.size() == 2
	)
	_assert(both_started, "Both Host and Guest received start_match and initialized engines")
	_assert(host.HUMAN_IDX == 0 and host.AI_IDX == 1, "Host perspective is Seat 0")
	_assert(guest.HUMAN_IDX == 1 and guest.AI_IDX == 0, "Guest perspective is Seat 1")
	_assert(host.engine.active_player == guest.engine.active_player, "Both clients agree on starting player")
	_assert(host.engine.players[0].hand.size() == guest.engine.players[0].hand.size(), "P0 hand size synced")
	_assert(host.engine.players[1].hand.size() == guest.engine.players[1].hand.size(), "P1 hand size synced")

	# Verify 3rd client is rejected cleanly with room full error
	var third := DuelNetwork.new()
	root.add_child(third)
	var third_err: Array[String] = []
	third.network_error.connect(func(m: String) -> void: third_err.append(m))
	third.connect_to_room(code, &"lyra", sera_deck)
	var got_full: bool = await _wait_until(func() -> bool: return not third_err.is_empty())
	_assert(got_full and third_err[0].to_lower().contains("full"), "3rd peer rejected with Room is full error")
	third.queue_free()

	# Drive 4 synced half-turns over live WebSocket between Host & Guest!
	var steps_done: int = 0
	var max_steps: int = 40
	while host.engine.winner == -1 and host.engine.turn_number < 5 and steps_done < max_steps:
		steps_done += 1
		var prio: int = host.engine.get_priority_player()
		var actor: DuelScreen = host if prio == 0 else guest
		var other: DuelScreen = guest if prio == 0 else host
		var p_idx: int = actor.HUMAN_IDX
		var prev_turn: int = other.engine.turn_number
		var prev_phase: DuelTypes.TurnPhase = other.engine.phase
		var prev_log_n: int = other.engine.event_log.size()

		match actor.engine.phase:
			DuelTypes.TurnPhase.MAIN:
				var p: PlayerState = actor.engine.players[p_idx]
				var acted: bool = false
				# Try to play a playable card first
				for c: CardInstance in p.hand:
					if actor.engine.can_play_card(p_idx, c.uid):
						actor._on_hand_card_primary_clicked(c.uid)
						acted = true
						break
				if not acted and p.hand.size() >= 2 and p.total_charge() < 2:
					var ch_c: CardInstance = p.hand[0]
					if actor.engine.can_channel_card(p_idx, ch_c.uid):
						actor._on_hand_card_channel_clicked(ch_c.uid)
						acted = true
				if not acted:
					actor._on_end_turn_pressed()
			DuelTypes.TurnPhase.COMBAT_GUARD:
				var p: PlayerState = actor.engine.players[p_idx]
				actor.selected_guard_hand_uids.clear()
				actor.selected_guard_chamber = false
				if not p.hand.is_empty():
					actor.selected_guard_hand_uids.append(p.hand[0].uid)
				actor._on_confirm_guard_pressed()
			DuelTypes.TurnPhase.FLICKER_PEEK:
				if actor.engine.resolve_flicker_peek(p_idx, true):
					actor.net_mgr.send_action("flicker_peek", {"to_bottom": true})
			DuelTypes.TurnPhase.END_CHANNEL_STACK:
				var uids: Array[int] = actor.pending_channel_order_uids.duplicate()
				if actor.engine.submit_channel_order(p_idx, uids):
					actor.net_mgr.send_action("channel_order", {"uids": uids})
			DuelTypes.TurnPhase.END_CHAMBER:
				if actor.engine.submit_chamber_step(p_idx, false, -1):
					actor.net_mgr.send_action("chamber_step", {"flush": false, "uid": -1})

		var synced: bool = await _wait_until(func() -> bool:
			return other.engine.event_log.size() > prev_log_n or other.engine.turn_number != prev_turn or other.engine.phase != prev_phase
		)
		_assert(synced, "Remote peer synced step %d (turn %d, phase %d)" % [steps_done, actor.engine.turn_number, int(actor.engine.phase)])
		_assert(host.engine.players[0].hp == guest.engine.players[0].hp, "P0 HP identical after step %d" % steps_done)
		_assert(host.engine.players[1].hp == guest.engine.players[1].hp, "P1 HP identical after step %d" % steps_done)
		_assert(host.engine.players[0].deck.size() == guest.engine.players[0].deck.size(), "P0 deck size identical after step %d" % steps_done)
		_assert(host.engine.players[1].deck.size() == guest.engine.players[1].deck.size(), "P1 deck size identical after step %d" % steps_done)
		_assert(host.engine.players[0].hand.size() == guest.engine.players[0].hand.size(), "P0 hand size identical after step %d" % steps_done)
		_assert(host.engine.players[1].hand.size() == guest.engine.players[1].hand.size(), "P1 hand size identical after step %d" % steps_done)
		_assert(host.engine.players[0].scrap.size() == guest.engine.players[0].scrap.size(), "P0 scrap size identical after step %d" % steps_done)
		_assert(host.engine.players[1].scrap.size() == guest.engine.players[1].scrap.size(), "P1 scrap size identical after step %d" % steps_done)

	_assert(host.engine.turn_number >= 5 or host.engine.winner != -1, "Completed 4+ synced online turns (reached turn %d)" % host.engine.turn_number)

	# Test Concede sync
	if host.engine.winner == -1:
		guest.net_mgr.send_action("concede")
		guest.engine.concede(guest.HUMAN_IDX)
		var concede_synced: bool = await _wait_until(func() -> bool: return host.engine.winner == 0)
		_assert(concede_synced, "Guest concede synced to Host (Host wins)")

	host.net_mgr.disconnect_room()
	guest.net_mgr.disconnect_room()
	await _pump_frames(2)

	print("============================================================")
	print("ONLINE RELAY E2E TEST SUMMARY: %d passed, %d failed (steps=%d, turn=%d)" % [passed, failed, steps_done, host.engine.turn_number])
	print("============================================================")
	quit(0 if failed == 0 else 1)
