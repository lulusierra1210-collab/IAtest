extends Node
## Effets sonores : quelques voix partagées, avec un écart minimal entre deux sons
## identiques pour que les fusillades restent lisibles.

const DIRECTORY := "res://assets/sounds/"
const VOICES := 12
const MIN_GAP := {"shot_republic": 0.07, "shot_droid": 0.07, "down": 0.15, "order": 0.08, "revive": 0.2}

var muted := false
var players: Array[AudioStreamPlayer] = []
var streams := {}
var last_played := {}
var random := RandomNumberGenerator.new()


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)


func play(sound: String, volume_db: float = 0.0, pitch_spread: float = 0.0) -> bool:
	if muted:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(last_played.get(sound, -10.0)) < float(MIN_GAP.get(sound, 0.0)):
		return false
	var stream := _stream(sound)
	if stream == null:
		return false
	for player in players:
		if player.playing:
			continue
		player.stream = stream
		player.volume_db = volume_db
		player.pitch_scale = 1.0 + random.randf_range(-pitch_spread, pitch_spread)
		player.play()
		last_played[sound] = now
		return true
	return false


func stop_all() -> void:
	for player in players:
		player.stop()


func _stream(sound: String) -> AudioStream:
	if not streams.has(sound):
		var path := DIRECTORY + sound + ".wav"
		streams[sound] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return streams[sound]
