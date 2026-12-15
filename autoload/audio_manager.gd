extends Node

const PATH := "res://assets/audio/"
const SOUNDS := {
	"jump": "salto.wav",
	"slide": "agachar.wav",
	"sushi": "recolectar.wav",
	"hit": "grito.wav",
	"defeat": "defeat.wav",
	"powerup_magnet": "power_up.wav",
	"powerup_chili": "power_up.wav",
	"powerup_fly": "power_up.wav",
	"motor": "motor.mp3",
}

# Volumen general de todos los efectos (en dB: 0 = original, -6 = la mitad aprox.)
const MASTER_SFX_DB := -8.0

# Ajuste extra por sonido (suma al general). Negativo = más bajo
const SOUND_DB := {
	"sushi": -7.0,   # suena muchas veces, mejor más bajito
	"jump": -2.0,
	"slide": -2.0,
	"powerup_magnet": -2.0,
	"powerup_chili": -2.0,
	"powerup_fly": -2.0,
	"motor": -8.0,
}

const POOL_SIZE := 8

var streams := {}
var players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)

	for key in SOUNDS:
		var path: String = PATH + SOUNDS[key]
		if ResourceLoader.exists(path):
			streams[key] = load(path)
		else:
			push_warning("Falta el sonido: " + path)


func play(sound: String, pitch_variation := 0.0, pitch_offset := 0.0) -> void:
	if not streams.has(sound):
		return
	var chosen := players[0]
	for p in players:
		if not p.playing:
			chosen = p
			break
	chosen.stream = streams[sound]
	chosen.volume_db = MASTER_SFX_DB + SOUND_DB.get(sound, 0.0)
	chosen.pitch_scale = 1.0 + pitch_offset + randf_range(-pitch_variation, pitch_variation)
	chosen.play()
