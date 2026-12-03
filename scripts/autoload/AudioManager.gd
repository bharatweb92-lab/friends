extends Node
## AudioManager (autoload)
##
## Fully offline, asset-free audio. Sound effects are synthesized live with
## AudioSynthPlayer so the game ships without binary audio and never downloads
## anything. Each world has a distinct procedural ambient drone looped behind
## gameplay. Playback is pooled and limited to keep CPU/memory low on 2 GB
## devices. Separate volume controls for music, SFX and ambient.

const SFX_TYPES := [
	"footstep", "jump", "land", "chain_tension", "chain_move", "button",
	"checkpoint", "coin", "puzzle", "victory", "countdown", "connect",
	"disconnect", "pull", "respawn",
]

## Each SFX: [osc_type, base_freq, amp, attack, decay, decay_level, release].
const SFX_PRESETS: Dictionary = {
	"footstep": [AudioSynth.OSC_TYPE_SQUARE, 180.0, 0.18, 0.005, 0.06, 0.0, 0.02],
	"jump": [AudioSynth.OSC_TYPE_SAWTOOTH, 420.0, 0.22, 0.005, 0.12, 0.15, 0.08],
	"land": [AudioSynth.OSC_TYPE_SQUARE, 120.0, 0.25, 0.005, 0.10, 0.0, 0.05],
	"chain_tension": [AudioSynth.OSC_TYPE_TRIANGLE, 320.0, 0.16, 0.05, 0.25, 0.2, 0.1],
	"chain_move": [AudioSynth.OSC_TYPE_SAWTOOTH, 260.0, 0.10, 0.01, 0.18, 0.05, 0.1],
	"button": [AudioSynth.OSC_TYPE_SQUARE, 660.0, 0.18, 0.005, 0.08, 0.0, 0.04],
	"checkpoint": [AudioSynth.OSC_TYPE_TRIANGLE, 523.0, 0.2, 0.01, 0.3, 0.25, 0.15],
	"coin": [AudioSynth.OSC_TYPE_SQUARE, 980.0, 0.2, 0.005, 0.12, 0.0, 0.06],
	"puzzle": [AudioSynth.OSC_TYPE_SAWTOOTH, 392.0, 0.2, 0.02, 0.28, 0.3, 0.12],
	"victory": [AudioSynth.OSC_TYPE_TRIANGLE, 587.0, 0.25, 0.02, 0.6, 0.5, 0.3],
	"countdown": [AudioSynth.OSC_TYPE_SQUARE, 440.0, 0.22, 0.01, 0.15, 0.0, 0.05],
	"connect": [AudioSynth.OSC_TYPE_SINE, 660.0, 0.2, 0.01, 0.25, 0.4, 0.1],
	"disconnect": [AudioSynth.OSC_TYPE_SINE, 330.0, 0.2, 0.02, 0.4, 0.2, 0.2],
	"pull": [AudioSynth.OSC_TYPE_SAWTOOTH, 300.0, 0.18, 0.01, 0.18, 0.1, 0.1],
	"respawn": [AudioSynth.OSC_TYPE_TRIANGLE, 440.0, 0.2, 0.01, 0.25, 0.3, 0.12],
}

## World ambient configs: [root_freq, fifth_freq, waveform, amp].
const WORLD_AMBIENT: Dictionary = {
	0: [110.0, 165.0, AudioSynth.OSC_TYPE_SINE, 0.10],   # Sky Islands
	1: [82.0, 123.0, AudioSynth.OSC_TYPE_SAWTOOTH, 0.09],  # Lava Kingdom
	2: [98.0, 147.0, AudioSynth.OSC_TYPE_TRIANGLE, 0.10],  # Frozen Kingdom
	3: [130.0, 196.0, AudioSynth.OSC_TYPE_SQUARE, 0.08],   # Crazy Factory
	4: [146.0, 220.0, AudioSynth.OSC_TYPE_SINE, 0.10],     # Cosmic Kingdom
}

var _music_volume: float = 0.6
var _sfx_volume: float = 0.8
var _ambient_volume: float = 0.7

var _sfx_pool: Dictionary = {}   # name -> AudioSynthPlayer
var _ambient_player: AudioSynthPlayer
var _music_player: AudioSynthPlayer
var _current_world: int = -1
var _max_concurrent: int = 6
var _active_count: int = 0

func _ready() -> void:
	for name in SFX_TYPES:
		var player := AudioSynthPlayer.new()
		_sfx_pool[name] = player
		add_child(player)
		player.set_volume_db(_sfx_db(_sfx_volume))
		player.connect("stopped", _on_sfx_stopped)
		var synth := _make_sfx_synth(name)
		if synth:
			player.set_synth(synth)
		player.playback_rate = 1.0
	# Ambient + music loops.
	_ambient_player = AudioSynthPlayer.new()
	add_child(_ambient_player)
	_ambient_player.set_volume_db(_ambient_db(_ambient_volume))
	_music_player = AudioSynthPlayer.new()
	add_child(_music_player)
	_music_player.set_volume_db(_music_db(_music_volume))
	_music_player.playback_rate = 1.0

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
	var player: AudioSynthPlayer = _sfx_pool[name]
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
	var cfg: Array = WORLD_AMBIENT[world_index]
	var synth := AudioSynth.new()
	# Two detuned oscillators for a warm, evolving drone.
	for i in 2:
		synth.create_osc()
		synth.osc_set_type(i, cfg[2])
		synth.osc_set_freq_ratio(i, cfg[i])
		synth.osc_set_amplitude(i, cfg[3])
		synth.osc_set_detune(i, 0.0)
	synth.create_envelope()
	synth.envelope_set_attack(0, 0.5)
	synth.envelope_set_decay(0, 1.0)
	synth.envelope_set_peak(0, cfg[3])
	synth.envelope_set_decay_level(0, 0.7)
	synth.envelope_set_release(0, 1.0)
	synth.set_active(true)
	_ambient_player.set_synth(synth)
	if _ambient_player.is_playing():
		_ambient_player.stop()
	_ambient_player.play()

func stop_ambient() -> void:
	if _ambient_player:
		_ambient_player.stop()

func play_music() -> void:
	if _music_player.is_playing():
		return
	# A gentle, looping arpeggio-style pad. Re-created each start to reset phase.
	var synth := AudioSynth.new()
	var notes: Array = [220.0, 277.0, 330.0, 277.0]
	for i in notes.size():
		synth.create_osc()
		synth.osc_set_type(i, AudioSynth.OSC_TYPE_TRIANGLE)
		synth.osc_set_freq_ratio(i, notes[i] / 220.0)
		synth.osc_set_amplitude(i, 0.12)
		synth.create_envelope()
		synth.envelope_set_attack(i, 0.4)
		synth.envelope_set_decay(i, 2.0)
		synth.envelope_set_peak(i, 0.12)
		synth.envelope_set_decay_level(i, 0.2)
		synth.envelope_set_release(i, 1.0)
	synth.set_active(true)
	_music_player.set_synth(synth)
	_music_player.play()

func stop_music() -> void:
	if _music_player:
		_music_player.stop()

## ---- Synth builders ----

func _make_sfx_synth(name: String) -> AudioSynth:
	var cfg: Array = SFX_PRESETS.get(name)
	if cfg == null:
		return null
	var synth := AudioSynth.new()
	synth.create_osc()
	synth.osc_set_type(0, cfg[0])
	synth.osc_set_freq_ratio(0, cfg[1] / 220.0)
	synth.osc_set_amplitude(0, cfg[2])
	synth.osc_set_detune(0, 0.0)
	synth.create_envelope()
	synth.envelope_set_attack(0, cfg[3])
	synth.envelope_set_decay(0, cfg[4])
	synth.envelope_set_peak(0, cfg[2])
	synth.envelope_set_decay_level(0, cfg[5])
	synth.envelope_set_release(0, cfg[6])
	synth.set_active(true)
	return synth

## Called from AudioSynthPlayer stopped signal to release concurrency slot.
func _on_sfx_stopped() -> void:
	if _active_count > 0:
		_active_count -= 1
