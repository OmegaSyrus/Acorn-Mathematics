## Simulated taps can quit on the same frame that music, a prompt and
## effects start. Stop playback and give the audio thread time to release
## its streams before shutting the test process down.
extends RefCounted


static func quit(tree: SceneTree, code: int) -> void:
	# Stop the map before silencing the voice. Otherwise its wait_quiet
	# coroutine immediately starts the next prompt or reward sound.
	tree.paused = true
	for child in tree.current_scene.get_children():
		child.queue_free()
	await tree.process_frame
	Ellwynn.stop_voice()
	Music.stop()
	# Chimes already queued on the scene tree can outlive their screen.
	await tree.create_timer(0.7, true, false, true).timeout
	for player in tree.root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await tree.create_timer(0.5, true, false, true).timeout
	tree.quit(code)
