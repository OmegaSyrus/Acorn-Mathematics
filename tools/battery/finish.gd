## Simulated taps can quit on the same frame that music, a prompt and
## effects start. Stop playback and give the audio thread time to release
## its streams before shutting the test process down.
extends RefCounted


static func quit(tree: SceneTree, code: int) -> void:
	tree.paused = true
	for player in tree.root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await tree.create_timer(0.5, true, false, true).timeout
	tree.quit(code)
