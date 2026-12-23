## Background music (Terrence's songs). Autoloaded as Music.
##
## Each playlist is a folder (Phase 3): audio/music/menu/ for the main menu,
## and audio/music/<world id>/ for each world (ids from content/worlds.json).
## Every song file in the folder plays (any name; .mp3, .ogg or .wav), in a
## random order, never the same song twice in a row. A world whose folder
## has no songs plays the Lava Caves songs. The menu loops. Keeps playing
## while the in-game menu has the game paused. audio/music/README.md.
##
## Boss fights play audio/music/<world id>/boss/ when it has songs, else the
## shared audio/music/boss/, else the world's own songs.
extends Node

const DIR := "res://audio/music/"
const MENU_LIST := "menu"
const BOSS := "boss"
const FALLBACK_WORLD := "lava_caves"
const WORLDS := ["lava_caves", "crystal_mines", "bog", "mushroom_forest", "space"]
const AUDIO_EXT := ["mp3", "ogg", "wav"]
## Under the sound effects and Ellwynn's voice.
const VOLUME_DB := -8.0
const DUCK_ATTACK_S := 0.12
const DUCK_RELEASE_S := 0.55
const AMBIENCE_DB := -17.0

var ambience: AudioStreamPlayer
var _ambient_world := ""

var player: AudioStreamPlayer
var _duck_fade: Tween
var _duck_db := 0.0
var _body_low: AudioEffectLowShelfFilter
var _body_high: AudioEffectLowShelfFilter
var _presence_low: AudioEffectLowShelfFilter
var _presence_high: AudioEffectLowShelfFilter
var playlist := ""     # "menu", a world id, or "" when quiet
var current := ""      # the path of the song playing now
var _tracks: Array = []
var _rng := RandomNumberGenerator.new()
var _loading := {}  # one background request per song, even on a quick return
var _paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	player = AudioStreamPlayer.new()
	player.volume_db = VOLUME_DB
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Music")
	AudioServer.set_bus_send(bus, "Master")
	player.bus = AudioServer.get_bus_name(bus)
	_body_high = _shelf(bus, 830.0)
	_body_low = _shelf(bus, 410.0)
	_presence_high = _shelf(bus, 3900.0)
	_presence_low = _shelf(bus, 1500.0)
	add_child(player)
	player.finished.connect(_next)
	ambience = AudioStreamPlayer.new()
	ambience.volume_db = AMBIENCE_DB
	ambience.bus = player.bus
	add_child(ambience)


# World sounds loop independently of the shuffled tracks. Keep the position
# on the crossing, but leave the boss theme and main menu clear.
func _environment(world: String) -> void:
	if world == _ambient_world:
		return
	_ambient_world = ""
	ambience.stop()
	ambience.stream = null
	if world not in WORLDS:
		return
	var path := "res://audio/ambient/" + world + ".ogg"
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStreamOggVorbis
	if stream != null:
		_ambient_world = world
		stream.loop = true
		ambience.stream = stream
		ambience.play()
		ambience.stream_paused = _paused


func _shelf(bus: int, hz: float) -> AudioEffectLowShelfFilter:
	var shelf := AudioEffectLowShelfFilter.new()
	shelf.cutoff_hz = hz
	shelf.resonance = 0.707
	AudioServer.add_bus_effect(bus, shelf)
	return shelf


## Each pair cuts below its upper edge, then restores the bass below its
## lower edge. Gains calibrated with test tones through Godot's shelves.
func _apply_voice_duck(db: float) -> void:
	_duck_db = db
	var body := db_to_linear(db * 0.22)
	var presence := db_to_linear(db * 0.56)
	_body_high.gain = 1.0 / body
	_body_low.gain = body
	_presence_high.gain = 1.0 / presence
	_presence_low.gain = presence


## Start each fade at the current level, even if another line interrupts it.
func set_voice_duck(db: float) -> void:
	if _duck_fade != null and _duck_fade.is_valid():
		_duck_fade.kill()
	if is_equal_approx(_duck_db, db):
		return
	var duration := DUCK_ATTACK_S if db > _duck_db else DUCK_RELEASE_S
	_duck_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_duck_fade.tween_method(_apply_voice_duck, _duck_db, db, duration)


func play_menu() -> void:
	_environment("")
	_start(MENU_LIST, songs_in(DIR, MENU_LIST))


func play_lava() -> void:
	play_world(FALLBACK_WORLD)


## A world's songs. Two worlds that both fall back to the Lava songs share
## one list, so walking from one to the other doesn't restart the song.
func play_world(world_id: String) -> void:
	_environment(world_id)
	_start(list_name_for(DIR, world_id), songs_for(world_id))


## A world's boss fight: its boss songs, or the world's songs when it has none.
func play_boss(world_id: String) -> void:
	var list := boss_list_for(DIR, world_id)
	if list == "":
		play_world(world_id)
	else:
		_environment("")
		_start(list, songs_in(DIR, list))


## The list a world's boss plays: "<world>/boss", the shared "boss", or ""
## when neither has songs (the boss then plays the world's songs).
static func boss_list_for(root: String, world_id: String) -> String:
	for list in [world_id.path_join(BOSS), BOSS]:
		if not songs_in(root, list).is_empty():
			return list
	return ""


## The song paths a world plays: its own folder, or the Lava songs.
static func songs_for(world_id: String) -> Array:
	return world_songs(DIR, world_id)


static func world_songs(root: String, world_id: String) -> Array:
	var songs := songs_in(root, world_id)
	return songs if not songs.is_empty() else songs_in(root, FALLBACK_WORLD)


## Which list a world plays under: its own id, or the Lava list when its
## folder is empty (so fallback worlds share one list).
static func list_name_for(root: String, world_id: String) -> String:
	return world_id if not songs_in(root, world_id).is_empty() else FALLBACK_WORLD


## The song files in root/<list>/, sorted. Lists imported resources, so it
## works in an exported build too.
static func songs_in(root: String, list: String) -> Array:
	var dir := root.path_join(list)
	var out := []
	for n in ResourceLoader.list_directory(dir):
		if not n.ends_with("/") and n.get_extension().to_lower() in AUDIO_EXT:
			out.append(dir.path_join(n))
	out.sort()
	return out


## The next song: the same one again for a one-song list, else a random
## pick that is not the song that just ended.
static func pick_next(tracks: Array, last: String, rng: RandomNumberGenerator) -> String:
	if tracks.is_empty():
		return ""
	if tracks.size() == 1:
		return tracks[0]
	var others := tracks.filter(func(t): return t != last)
	return others[rng.randi_range(0, others.size() - 1)]


func stop() -> void:
	_environment("")
	playlist = ""
	current = ""
	player.stop()


## The app went to the background (game/app_life.gd): hold the song.
func pause() -> void:
	_paused = true
	player.stream_paused = true
	ambience.stream_paused = true


## Back from the background: the held song plays on, or the list starts
## again if the song was lost while away.
func resume() -> void:
	_paused = false
	player.stream_paused = false
	ambience.stream_paused = false
	if ambience.stream != null and not ambience.playing:
		ambience.play()
	if playlist != "" and not player.playing and not _loading.has(current):
		_next()


## Already playing this list: carry on with the song that is on.
func _start(list_name: String, tracks: Array) -> void:
	if playlist == list_name and (player.playing or _loading.has(current)):
		return
	playlist = list_name
	_tracks = tracks
	current = ""
	_next()


func _next() -> void:
	if playlist == "" or _tracks.is_empty():
		return
	current = pick_next(_tracks, current, _rng)
	# MP3s take several frames to load on Android. A later screen can pick
	# a different song (or stop music) while this request is in flight.
	player.stop()
	var path := current
	if _loading.has(path):
		return
	var stream: AudioStream
	if ResourceLoader.load_threaded_request(path, "AudioStream") == OK:
		_loading[path] = true
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		stream = ResourceLoader.load_threaded_get(path) as AudioStream
		_loading.erase(path)
	else:
		stream = load(path) as AudioStream
	if current != path or stream == null:
		return
	# A one-song menu loops seamlessly in the stream itself; every other
	# list plays each song once and picks the next when it ends. Set every
	# time: the imported default is no loop, and a song may sit in two lists.
	set_loop(stream, playlist == MENU_LIST and _tracks.size() == 1)
	player.stream = stream
	player.play()
	player.stream_paused = _paused


static func set_loop(stream: AudioStream, on: bool) -> void:
	# .mp3 and .ogg have a loop switch; a .wav song keeps its own loop
	# points and the finished signal starts it again instead
	if "loop" in stream:
		stream.set("loop", on)
