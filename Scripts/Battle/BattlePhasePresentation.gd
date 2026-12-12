extends RefCounted
var phase_shown := ""

func present(
	view: Dictionary, music: AudioStreamPlayer, effect_sound: AudioStreamPlayer, announce: Callable
) -> void:
	var key := "%s-%s-%s" % [view.tick, view.phase, view.winner]

	if key != phase_shown:
		phase_shown = key

		if view.winner != null:
			music.stop()
			var track: String = (
				"res://Assets/Battle/victory.mp3"
				if view.winner == 0
				else "res://Assets/Battle/defeat.mp3"
			)

			if ResourceLoader.exists(track):
				effect_sound.stream = load(track)
				effect_sound.play()

			announce.call(
				"Victory" if view.winner == 0 else "Defeat" if view.winner == 1 else "Draw", true
			)
		elif view.phase in ["pre", "combat", "post"]:
			announce.call(
				(
					(
						("Your Turn\n" if view.active == 0 else "Enemy’s Turn\n")
						if view.phase == "pre"
						else ""
					)
					+ (
						{
							"pre": "Pre-Combat Phase",
							"combat": "Combat Phase",
							"post": "Post-Combat Phase"
						}
						. get(view.phase, "Pre-Combat Phase")
					)
				)
			)
