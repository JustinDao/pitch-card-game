class_name DuelAudio
extends Node

const POOL_SIZE: int = 8
const SFX_DIR: String = "res://assets/audio/sfx/"
const SETTINGS_PATH: String = "user://audio_settings.json"

# RMS-calibrated per-SFX gain trims (dB) compensating for raw loudness differences
# across Kenney packs (RPG sounds raw -12..-17 dBFS vs Casino/UI raw -23..-26 dBFS).
const SFX_TRIM_DB: Dictionary = {
	&"card_hover": -10.0,   # raw -24.2 -> target -34 dBFS (whisper-soft)
	&"ui_click": 0.5,       # raw -26.3 -> target -26 dBFS
	&"card_shuffle": -4.0,  # raw -22.2 -> target -26 dBFS
	&"card_deal": 0.5,      # raw -25.4 -> target -25 dBFS
	&"turn_start": 5.5,     # raw -31.6 -> target -26 dBFS
	&"channel": -1.5,       # raw -21.4 -> target -23 dBFS
	&"attack_swing": -3.5,  # raw -22.4 -> target -26 dBFS
	&"shield_block": 2.0,   # raw -24.9 -> target -23 dBFS
	&"shield_break": 3.0,   # raw -25.2 -> target -22 dBFS
	&"hit_impact": -6.5,    # raw -14.4 -> target -21 dBFS (punchy hero tier)
	&"victory": -8.5,       # raw -14.7 -> target -23 dBFS
	&"defeat": -7.0,        # raw -16.1 -> target -23 dBFS
}

# Multi-variation Foley mappings (round-robin / random variation avoids robotic repeats)
const SFX_FILES: Dictionary = {
	&"card_hover": ["card_hover.ogg"],
	&"ui_click": ["ui_click.ogg"],
	&"card_deal": ["card_deal.ogg"],
	&"card_shuffle": ["card_shuffle_1.ogg", "card_shuffle_2.ogg", "card_shuffle_3.ogg"],
	&"channel": ["channel.ogg"],
	&"turn_start": ["turn_start.ogg"],
	&"attack_swing": ["attack_swing_1.wav", "attack_swing_2.wav"],
	&"shield_block": ["shield_block.ogg"],
	&"shield_break": ["shield_break.ogg"],
	&"hit_impact": ["hit_impact.ogg"],
	&"victory": ["victory.ogg"],
	&"defeat": ["defeat.ogg"],
}

static var _instance: DuelAudio = null
static var muted: bool = false
static var master_volume: float = 0.75 # 0.0 .. 1.0
static var music_enabled: bool = true
static var music_volume: float = 0.65 # 0.0 .. 1.0
static var _ambient_tension: float = 0.0 # 0.0 = calm, 1.0 = low-HP clutch

var _players: Array[AudioStreamPlayer] = []
var _ambient_player: AudioStreamPlayer = null
var _streams: Dictionary = {} # StringName -> Array[AudioStream]
var _next_idx: int = 0
var _last_variant: Dictionary = {}


func _ready() -> void:
	_instance = self
	_load_settings()
	for _i: int in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_preload_all()
	if DisplayServer.get_name() != "headless":
		_init_ambient_bed()


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func _init_ambient_bed() -> void:
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.stream = _build_ambient_pad_stream()
	add_child(_ambient_player)
	_update_ambient_mix()
	if music_enabled and not muted and master_volume > 0.001 and music_volume > 0.001:
		_ambient_player.play()


func _build_ambient_pad_stream() -> AudioStreamWAV:
	# Warm, seamless 6-second loopable arcane-punk pad (C minor 9th sub-harmonics, zero harshness)
	var sample_rate: int = 22050
	var duration_sec: float = 6.0
	var total_samples: int = int(sample_rate * duration_sec)
	var data := PackedByteArray()
	data.resize(total_samples * 2)
	var f1: float = 65.0   # ~C2 (exact integer cycles over 6s for clickless loop: 390 cycles)
	var f2: float = 97.5   # ~G2 (585 cycles)
	var f3: float = 130.0  # ~C3 (780 cycles)
	var f4: float = 155.5  # ~Eb3 (933 cycles)
	var lfo_f: float = 1.0 / duration_sec # 1 full slow breath per loop
	for i: int in range(total_samples):
		var t: float = float(i) / float(sample_rate)
		var breath: float = 0.78 + 0.22 * sin(TAU * lfo_f * t)
		var shimmer: float = 0.65 + 0.35 * sin(TAU * (2.0 / duration_sec) * t + 1.1)
		var s: float = (
			0.44 * sin(TAU * f1 * t)
			+ 0.26 * sin(TAU * f2 * t + 0.4)
			+ 0.18 * sin(TAU * f3 * t + 0.9) * shimmer
			+ 0.12 * sin(TAU * f4 * t + 1.7) * breath
		) * breath * 0.20
		var pcm: int = clampi(int(roundf(s * 32767.0)), -32767, 32767)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total_samples
	wav.data = data
	return wav


func _update_ambient_mix() -> void:
	if _ambient_player == null:
		return
	var should_play: bool = (music_enabled and not muted and master_volume > 0.001 and music_volume > 0.001)
	if not should_play:
		if _ambient_player.playing:
			_ambient_player.stop()
		return
	var combined_lin: float = maxf(0.001, master_volume * music_volume)
	# Base -16 dB on top of the quiet 0.20-amplitude pad seats it softly around -34..-32 dBFS
	_ambient_player.volume_db = -16.0 + linear_to_db(combined_lin) + (_ambient_tension * 2.5)
	_ambient_player.pitch_scale = 1.0 + (_ambient_tension * 0.035)
	if not _ambient_player.playing:
		_ambient_player.play()


func _preload_all() -> void:
	for sfx_id: StringName in SFX_FILES.keys():
		var loaded: Array[AudioStream] = []
		for fname: String in SFX_FILES[sfx_id]:
			var path: String = SFX_DIR + fname
			if ResourceLoader.exists(path):
				var st: AudioStream = load(path) as AudioStream
				if st != null:
					loaded.append(st)
		if not loaded.is_empty():
			_streams[sfx_id] = loaded


static func play(sfx_id: StringName, extra_db: float = 0.0, pitch_jitter: float = 0.04) -> void:
	if muted or master_volume <= 0.001 or _instance == null or DisplayServer.get_name() == "headless":
		return
	_instance._play_internal(sfx_id, extra_db, pitch_jitter)


static func set_master_volume(val: float) -> void:
	master_volume = clampf(val, 0.0, 1.0)
	if master_volume > 0.001 and muted:
		muted = false
	if _instance != null:
		_instance._update_ambient_mix()
	_save_settings()


static func set_music_volume(val: float) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	if music_volume > 0.001 and not music_enabled:
		music_enabled = true
	if _instance != null:
		_instance._update_ambient_mix()
	_save_settings()


static func toggle_music() -> bool:
	music_enabled = not music_enabled
	if _instance != null:
		_instance._update_ambient_mix()
	_save_settings()
	return music_enabled


static func set_ambient_tension(tension: float) -> void:
	var clamped: float = clampf(tension, 0.0, 1.0)
	if is_equal_approx(_ambient_tension, clamped):
		return
	_ambient_tension = clamped
	if _instance != null:
		_instance._update_ambient_mix()


static func toggle_mute() -> bool:
	muted = not muted
	if _instance != null:
		_instance._update_ambient_mix()
	_save_settings()
	return muted


func _play_internal(sfx_id: StringName, extra_db: float, pitch_jitter: float) -> void:
	if not _streams.has(sfx_id) or _players.is_empty():
		return
	var variants: Array[AudioStream] = _streams[sfx_id]
	if variants.is_empty():
		return
	var v_idx: int = 0
	if variants.size() > 1:
		var prev: int = int(_last_variant.get(sfx_id, -1))
		v_idx = (prev + 1 + (randi() % (variants.size() - 1))) % variants.size()
		_last_variant[sfx_id] = v_idx

	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	var base_trim: float = float(SFX_TRIM_DB.get(sfx_id, -10.0))
	var master_db: float = linear_to_db(maxf(0.001, master_volume))
	p.stream = variants[v_idx]
	p.volume_db = base_trim + master_db + extra_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()


static func _load_settings() -> void:
	var abs_p: String = ProjectSettings.globalize_path(SETTINGS_PATH)
	if not FileAccess.file_exists(abs_p):
		return
	var raw: String = FileAccess.get_file_as_string(abs_p)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		master_volume = clampf(float(d.get("master_volume", 0.75)), 0.0, 1.0)
		muted = bool(d.get("muted", false))
		music_enabled = bool(d.get("music_enabled", true))
		music_volume = clampf(float(d.get("music_volume", 0.65)), 0.0, 1.0)


static func _save_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var abs_p: String = ProjectSettings.globalize_path(SETTINGS_PATH)
	var f: FileAccess = FileAccess.open(abs_p, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"master_volume": master_volume,
		"muted": muted,
		"music_enabled": music_enabled,
		"music_volume": music_volume
	}, "\t"))
	f.close()
