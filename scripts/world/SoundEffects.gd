class_name SoundEffects
extends Node

var _streams: Dictionary = {}
var _player_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _enabled: bool = true


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		_enabled = false
		return
	for i in range(6):
		var ap := AudioStreamPlayer.new()
		ap.volume_db = -10.0
		add_child(ap)
		_player_pool.append(ap)
	_build_default_cues()


func play(cue_id: StringName) -> void:
	if not _enabled or _player_pool.is_empty():
		return
	if bool(CampaignState.settings.get("mute_audio", false)):
		return
	var stream: AudioStreamWAV = _streams.get(cue_id, null)
	if stream == null:
		return
	var ap := _player_pool[_pool_idx % _player_pool.size()]
	_pool_idx += 1
	ap.stream = stream
	ap.play()


func _build_default_cues() -> void:
	_streams[&"pistol_fire"] = _make_sweep(680.0, 180.0, 0.08, true)
	_streams[&"shotgun_fire"] = _make_sweep(340.0, 70.0, 0.14, true)
	_streams[&"melee_hit"] = _make_sweep(300.0, 120.0, 0.07, true)
	_streams[&"heavy_hit"] = _make_sweep(190.0, 55.0, 0.13, true)
	_streams[&"ability_pulse"] = _make_sweep(420.0, 880.0, 0.12, false)
	_streams[&"interrupt"] = _make_sweep(560.0, 290.0, 0.10, false)
	_streams[&"shock"] = _make_sweep(920.0, 320.0, 0.09, true)
	_streams[&"seal"] = _make_sweep(520.0, 740.0, 0.08, false)


func _make_sweep(f0: float, f1: float, dur: float, noise_mix: bool) -> AudioStreamWAV:
	var rate := 22050
	var count := int(dur * float(rate))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var seed_val: int = 1337
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(rate)
		var env := (1.0 - t) * (1.0 - t)
		var sample := sin(phase)
		if noise_mix:
			seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
			var n := (float(seed_val % 2000) / 1000.0) - 1.0
			sample = sample * 0.55 + n * 0.45
		var s16 := clampi(int(sample * env * 14000.0), -32767, 32767)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav
