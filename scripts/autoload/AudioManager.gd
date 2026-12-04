extends Node
## AudioManager (autoload)
##
## Fully offline, asset-free audio. Sound effects and ambient/music are
## synthesized live into PCM buffers and played through Godot's built-in
## AudioStreamPlayer + AudioStreamWAV, so the game ships without binary audio
## and never downloads anything. Each world has a distinct procedural ambient
## drone looped behind gameplay. Playback is pooled and limited to keep
## CPU/memory low on 2 GB devices. Separate volume controls for music, SFX
## and ambient.

const SFX_TYPES := [
	"footstep", "jump", "land", "chain_tension", "chain_move", "button",
	"checkpoint", "coin", "puzzle", "victory", "countdown", "connect",
	"disconnect", "pull", "respawn",
]

## Oscillator waveform ids (must match _wave).
enum Wave { SINE, SQUARE, SAWTOOTH, TRIANGLE }

## Each SFX: [wave, base_freq, amp, attack, decay, decay_level, release].
const SFX_PRESETS: Dictionary = {
	"footstep": [Wave.SQUARE, 180.0, 0.18, 0.005, 0.06, 0.0, 0.02],
	"jump": [Wave.SAWTOOTH, 420.0, 0.22, 0.005, 0.12, 0.15, 0.08],
	"land": [Wave.SQUARE, 120.0, 0.25, 0.005, 0.10, 0.0, 0.05],
	"chain_tension": [Wave.TRIANGLE, 320.0, 0.16, 0.05, 0.25, 0.2, 0.1],
	"chain_move": [Wave.SAWTOOTH, 260.0, 0.10, 0.01, 0.18, 0.05, 0.1],
	"button": [Wave.SQUARE, 660.0, 0.18, 0.005, 0.08, 0.0, 0.04],
	"checkpoint": [Wave.TRIANGLE, 523.0, 0.2, 0.01, 0.3, 0.25, 0.15],
	"coin": [Wave.SQUARE, 980.0, 0.2, 0.005, 0.12, 0.0, 0.06],
	"puzzle": [Wave.SAWTOOTH, 392.0, 0.2, 0.02, 0.28, 0.3, 0.12],
	"victory": [Wave.TRIANGLE, 587.0, 0.25, 0.02, 0.6, 0.5, 0.3],
	"countdown": [Wave.SQUARE, 440.0, 0.22, 0.01, 0.15, 0.0, 0.05],
	"connect": [Wave.SINE, 660.0, 0.2, 0.01, 0.25, 0.4, 0.1],
	"disconnect": [Wave.SINE, 330.0, 0.2, 0.02, 0.4, 0.2, 0.2],
	"pull": [Wave.SAWTOOTH, 300.0, 0.18, 0.01, 0.18, 0.1, 0.1],
	"respawn": [Wave.TRIANGLE, 440.0, 0.2, 0.01, 0.25, 0.3, 0.12],
}

## Map SFX type names to pre-baked WAV asset paths. If the file exists it is
## loaded directly (real audio asset); otherwise the procedural synth is used.
const SFX_WAV_MAP: Dictionary = {
	"footstep": "res://assets/audio/sfx_step.wav",
	"jump": "res://assets/audio/sfx_jump.wav",
	"land": "res://assets/audio/sfx_land.wav",
	"button": "res://assets/audio/sfx_click.wav",
	"checkpoint": "res://assets/audio/sfx_checkpoint.wav",
	"coin": "res://assets/audio/sfx_coin.wav",
	"puzzle": "res://assets/audio/sfx_switch.wav",
	"victory": "res://assets/audio/sfx_win.wav",
	"pull": "res://assets/audio/sfx_pull.wav",
	"respawn": "res://assets/audio/sfx_death.wav",
}

## Pre-baked ambient/music asset paths (loaded if available, else synthesized).
const AMBIENT_WAV: String = "res://assets/audio/ambient_loop.wav"
const MUSIC_WAV: String = "res://assets/audio/music_loop.wav"

## World ambient configs: [root_freq, fifth_freq, wave, amp].
const WORLD_AMBIENT: Dictionary = {
	0: [110.0, 165.0, Wave.SINE, 0.10],   # Sky Islands
	1: [82.0, 123.0, Wave.SAWTOOTH, 0.09],  # Lava Kingdom
	2: [98.0, 147.0, Wave.TRIANGLE, 0.10],  # Frozen Kingdom
	3: [130.0, 196.0, Wave.SQUARE, 0.08],   # Crazy Factory
	4: [146.0, 220.0, Wave.SINE, 0.10],     # Cosmic Kingdom
}

const SAMPLE_RATE := 44100

var _music_volume: float = 0.6
var _sfx_volume: float = 0.8
var _ambient_volume: float = 0.7

var _sfx_pool: Dictionary = {}   # name -> AudioStreamPlayer
var _ambient_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _current_world: int = -1
var _max_concurrent: int = 6
var _active_count: int = 0

func _ready() -> void:
	for name in SFX_TYPES:
		var player := AudioStreamPlayer.new()
		player.set_volume_db(_sfx_db(_sfx_volume))
		player.connect("finished", _on_sfx_finished)
		add_child(player)
		_sfx_pool[name] = player
		var stream := _make_sfx_stream(name)
		if stream:
			player.stream = stream

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.set_volume_db(_ambient_db(_ambient_volume))
	add_child(_ambient_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.set_volume_db(_music_db(_music_volume))
	_music_player.connect("finished", _on_music_finished)
	add_child(_music_player)

## ---- Volume control ----

func set_music_volume(v: float) -> void:
	_music_volume = clampf(v, 0.0, 1.0)
	if _music_player:
		_music_player.set_volume_db(_music_db(_music_volume))

func set_sfx_volume(v: float) -> void:
	_sfx_volume = clampf(v, 0.0, 1.0)
	for player in _sfx_pool.values():
		player.set_volume_db(_sfx_db(_sfx_volume))

func set_ambient_volume(v: float) -> void:
	_ambient_volume = clampf(v, 0.0, 1.0)
	if _ambient_player:
		_ambient_player.set_volume_db(_ambient_db(_ambient_volume))

func _sfx_db(v: float) -> float:
	return linear_to_db(clampf(v, 0.0001, 1.0))
func _music_db(v: float) -> float:
	return linear_to_db(clampf(v, 0.0001, 1.0))
func _ambient_db(v: float) -> float:
	return linear_to_db(clampf(v, 0.0001, 1.0))

## ---- SFX ----

func play_sfx(name: String, pitch: float = 1.0) -> void:
	if not _sfx_pool.has(name):
		return
	if _active_count >= _max_concurrent:
		return
	var player: AudioStreamPlayer = _sfx_pool[name]
	_active_count += 1
	player.playback_rate = clampf(pitch, 0.5, 2.0)
	player.play()

## Stop all SFX (used on pause).
func stop_all_sfx() -> void:
	for player in _sfx_pool.values():
		player.stop()

## ---- World ambient ----

func set_world_ambient(world_index: int) -> void:
	if _current_world == world_index:
		return
	_current_world = world_index
	if not WORLD_AMBIENT.has(world_index):
		_ambient_player.stop()
		return
	# Prefer the pre-baked ambient WAV asset.
	if ResourceLoader.exists(AMBIENT_WAV):
		_ambient_player.stream = load(AMBIENT_WAV) as AudioStreamWAV
		_ambient_player.play()
		return
	var cfg: Array = WORLD_AMBIENT[world_index]
	var stream := _make_ambient_stream(cfg[0], cfg[1], cfg[2], cfg[3])
	_ambient_player.stream = stream
	_ambient_player.play()

func stop_ambient() -> void:
	if _ambient_player:
		_ambient_player.stop()

func play_music() -> void:
	if _music_player.is_playing():
		return
	# Prefer the pre-baked music WAV asset.
	if ResourceLoader.exists(MUSIC_WAV):
		_music_player.stream = load(MUSIC_WAV) as AudioStreamWAV
		_music_player.play()
		return
	var stream := _make_music_stream()
	_music_player.stream = stream
	_music_player.play()

func stop_music() -> void:
	if _music_player:
		_music_player.stop()

## ---- Synth builders (procedural PCM -> AudioStreamWAV) ----

## Build a one-shot SFX stream. Prefers the pre-baked WAV asset; falls back
## to procedural synthesis from the preset if the asset is missing.
func _make_sfx_stream(name: String) -> AudioStreamWAV:
	# Try the real WAV asset first.
	if SFX_WAV_MAP.has(name):
		var wav_path: String = SFX_WAV_MAP[name]
		if ResourceLoader.exists(wav_path):
			return load(wav_path) as AudioStreamWAV
	var cfg: Array = SFX_PRESETS.get(name)
	if cfg == null:
		return null
	var dur: float = cfg[3] + cfg[4] + cfg[6]
	var samples := _synth_samples(cfg[1], dur, cfg[2], cfg[0], cfg[3], cfg[4], cfg[5], cfg[6])
	return _wav_from_samples(samples, SAMPLE_RATE, false)

## Build a looping ambient drone from two detuned oscillators.
func _make_ambient_stream(root: float, fifth: float, wave: int, amp: float) -> AudioStreamWAV:
	var dur := 6.0
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var s := _wave(wave, root, t) * 0.6 + _wave(wave, fifth, t) * 0.4
		samples[i] = s * amp
	return _wav_from_samples(samples, SAMPLE_RATE, true)

## Build a looping music arpeggio pad.
func _make_music_stream() -> AudioStreamWAV:
	var notes: Array = [220.0, 277.0, 330.0, 277.0]
	var note_dur := 0.5
	var dur := notes.size() * note_dur
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var idx := int(t / note_dur) % notes.size()
		var lt := t - idx * note_dur
		var env := clampf(lt / 0.05, 0.0, 1.0) * clampf((note_dur - lt) / 0.1, 0.0, 1.0)
		samples[i] = _wave(Wave.TRIANGLE, notes[idx], t) * 0.12 * env
	return _wav_from_samples(samples, SAMPLE_RATE, true)

## Generate one sample for a waveform at frequency `freq` at time `t`.
func _wave(wave: int, freq: float, t: float) -> float:
	var phase := 2.0 * PI * freq * t
	match wave:
		Wave.SINE:
			return sin(phase)
		Wave.SQUARE:
			return 1.0 if sin(phase) >= 0.0 else -1.0
		Wave.SAWTOOTH:
			return 2.0 * (phase / (2.0 * PI) - floor(phase / (2.0 * PI) + 0.5))
		Wave.TRIANGLE:
			return 2.0 * abs(2.0 * (phase / (2.0 * PI) - floor(phase / (2.0 * PI) + 0.5))) - 1.0
	return 0.0

## Generate samples for a tone with attack/decay/release envelope.
func _synth_samples(freq: float, dur: float, amp: float, wave: int, attack: float, decay: float, decay_level: float, release: float) -> PackedFloat32Array:
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var env := _env(t, attack, decay, decay_level, release, amp)
		samples[i] = _wave(wave, freq, t) * env
	return samples

## Simple ADSR-ish envelope amplitude.
func _env(t: float, attack: float, decay: float, decay_level: float, release: float, amp: float) -> float:
	if t < attack:
		return amp * (t / attack)
	if t < attack + decay:
		var dt := (t - attack) / decay
		return amp * (1.0 - dt * (1.0 - decay_level))
	if t < attack + decay + release:
		var dt := (t - attack - decay) / release
		return amp * decay_level * (1.0 - dt)
	return 0.0

## Pack Float32 samples into a 16-bit PCM WAV stream.
func _wav_from_samples(samples: PackedFloat32Array, sample_rate: int, loop: bool) -> AudioStreamWAV:
	var data_size := samples.size() * 2
	var ba := PackedByteArray()
	# RIFF header.
	ba.append_array("RIFF".to_ascii_buffer())
	ba.append_array(_le32(36 + data_size))
	ba.append_array("WAVE".to_ascii_buffer())
	# fmt chunk.
	ba.append_array("fmt ".to_ascii_buffer())
	ba.append_array(_le32(16))
	ba.append_array(_le16(1))          # PCM
	ba.append_array(_le16(1))          # mono
	ba.append_array(_le32(sample_rate))
	ba.append_array(_le32(sample_rate * 2))
	ba.append_array(_le16(2))          # block align
	ba.append_array(_le16(16))         # bits per sample
	# data chunk.
	ba.append_array("data".to_ascii_buffer())
	ba.append_array(_le32(data_size))
	# PCM samples (16-bit little-endian).
	for s in samples:
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		ba.append(v & 0xFF)
		ba.append((v >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.set_data(ba)
	wav.mix_rate = sample_rate
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.loop_offset = 0 if not loop else 0
	return wav

func _le16(v: int) -> PackedByteArray:
	return PackedByteArray([v & 0xFF, (v >> 8) & 0xFF])

func _le32(v: int) -> PackedByteArray:
	return PackedByteArray([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF])

## ---- Playback callbacks ----

## Called from AudioStreamPlayer finished signal to release a concurrency slot.
func _on_sfx_finished() -> void:
	if _active_count > 0:
		_active_count -= 1

## Keep the music looping across its buffer boundary.
func _on_music_finished() -> void:
	if _music_player and _music_player.is_playing() == false:
		_music_player.play()
